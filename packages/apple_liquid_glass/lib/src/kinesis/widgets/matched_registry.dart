import 'package:apple_liquid_glass/src/kinesis/motion/match.dart';
import 'package:apple_liquid_glass/src/kinesis/motion/motion.dart';
import 'package:apple_liquid_glass/src/kinesis/motion/source_geometry.dart';
import 'package:apple_liquid_glass/src/kinesis/motion/transaction.dart';
import 'package:apple_liquid_glass/src/kinesis/widgets/matched.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// One identity of one view: its participants in the order they joined,
/// its owner and its flight.
@internal
final class MatchEntry {
  MatchEntry(this.registry, this.identity);

  final MatchRegistry registry;
  final (MotionNamespace, Object) identity;

  // In the order they joined; one that left stays in its place, away, until
  // the frame ends, so one that joins again in the same build, as one moved
  // with a global key does, keeps it.
  final List<MatchParticipant> _members = [];
  final Set<MatchParticipant> _away = {};

  // The participants that joined since the last decision: a flight starts
  // only for a participant that arrives or an owner that leaves, never for a
  // change of stage.
  final Set<MatchParticipant> _arrivals = {};

  Iterable<MatchParticipant> get participants =>
      _members.where((participant) => !_away.contains(participant));

  /// The participant that owns the identity, as last decided.
  MatchParticipant? owner;

  /// Where the owner was presented when it left, until the frame ends.
  SourceGeometry? departed;

  MatchFlight? _flight;

  // The flight of an owner that left with no participant behind it, off the
  // clock until the frame ends: an owner arriving in the same build takes
  // it on with its velocity.
  MatchFlight? _parked;

  // Under Prefer Cross-Fade Transitions: the fade into the owner, and the
  // participant the identity was refused from, which still draws it at its
  // own place, fading out with the fade or carried by its route's transition.
  MatchFade? _fade;
  MatchParticipant? _outgoing;

  bool get isEmpty => _members.isEmpty && _flight == null && _fade == null;

  // Participants under different clocks read a flight on its own one.
  double _timeFor(MatchParticipant participant) =>
      _flight?.clock.now ?? participant.clock.now;

  // A flight that the change starts waits as long as the frame's layout
  // changes do.
  double _waitFor(MatchFlight flight) =>
      MotionTransaction.layoutWait(flight.clock);

  /// Joins [participant], and says whether it comes back from leaving in
  /// this frame.
  bool join(MatchParticipant participant) {
    if (_away.remove(participant)) return true;
    _members.add(participant);
    _arrivals.add(participant);
    return false;
  }

  MatchParticipant? _ownerNow() {
    final shown = participants.where((participant) => participant.shows);
    return _ownerAmong(shown) ?? _ownerAmong(participants);
  }

  MatchParticipant? _ownerAmong(Iterable<MatchParticipant> candidates) {
    MatchParticipant? source;
    MatchParticipant? latest;
    for (final participant in candidates) {
      switch (participant.role) {
        case MatchRole.source:
          assert(
            source == null,
            'Two sources of ${identity.$2} in ${identity.$1} are attached.',
          );
          source = participant;
        case MatchRole.automatic:
          latest = participant;
        case MatchRole.follower:
          break;
      }
    }
    return source ?? latest;
  }

  /// Whether [participant] paints nothing, takes no touch and is not read:
  /// an owner displaced by another.
  bool hides(MatchParticipant participant) =>
      participant.role != MatchRole.follower && !identical(participant, owner);

  /// Whether the identity flies to [participant] now.
  bool fliesTo(MatchParticipant participant) =>
      _flight != null && identical(participant, owner);

  /// Whether the identity cross-fades into or out of [participant] now.
  bool crossFades(MatchParticipant participant) =>
      _fade != null &&
      (identical(participant, owner) || identical(participant, _outgoing));

  /// How much of the identity [participant] draws, 0 to 1.
  double opacityOf(MatchParticipant participant) {
    if (participant.role == MatchRole.follower) return 1;
    final fade = _fade;
    final p = fade?.progressAt(fade.clock.now);
    if (identical(participant, owner)) return p ?? 1;
    if (identical(participant, _outgoing)) return 1 - (p ?? 0);
    return 0;
  }

  /// Where the participant that would own the identity now is laid out, in
  /// global coordinates, or null when none is: read at any time, not only
  /// in the resolve phase.
  SourceGeometry? holderGeometry() {
    final holder = _ownerNow();
    return holder != null && holder.isLaidOut ? holder.restGeometry() : null;
  }

  /// The geometry the identity shows at in [participant], or null for its
  /// own place: the flight for its owner, the owner's geometry for a
  /// follower.
  SourceGeometry? presented(MatchParticipant participant) {
    final t = _timeFor(participant);
    if (participant.role == MatchRole.follower) {
      final owner = this.owner;
      if (owner == null || !owner.isLaidOut) return null;
      return _flight?.geometryAt(t) ?? owner.restGeometry();
    }
    if (!identical(participant, owner)) return null;
    return _flight?.geometryAt(t);
  }

  /// Something about the participants changed: each resolves this frame.
  void stir() {
    for (final participant in participants) {
      participant.scheduleDecision();
    }
  }

  /// Decides the owner from the participants laid out this frame and, on a
  /// change, flies from where the identity was presented; keeps a flight
  /// headed for where its owner is now.
  void decide() {
    final next = _ownerNow();
    if (next != null && !next.isLaidOut) return;
    final previous = owner;
    final arrived = next != null && _arrivals.contains(next);
    _arrivals.clear();
    if (!identical(next, previous)) {
      // An owner that went off stage hands the identity over in place; one
      // that left, popped with its route or took another id flies from
      // where it was. Participants of one hand-over group never fly
      // between themselves.
      final group = previous?.handOverGroup;
      final handedOver =
          previous != null &&
          ((group != null && identical(group, next?.handOverGroup)) ||
              (!_away.contains(previous) &&
                  !previous.leavesWithRoute &&
                  !arrived));
      final t = _timeFor(next ?? previous!);
      final from = handedOver ? null : _presentedOf(previous, t) ?? departed;
      departed = null;
      _endRefusal();
      owner = next;
      for (final changed in [?previous, ?next]) {
        changed.ownerChanged();
      }
      // SwiftUI's matching refuses a match under Prefer Cross-Fade
      // Transitions.
      final refuses =
          next != null &&
          previous != null &&
          !handedOver &&
          next.traits.prefersCrossFade;
      if (next != null &&
          previous != null &&
          _away.contains(previous) &&
          !refuses) {
        previous.taken();
      }
      if (next == null) {
        _land();
        return;
      }
      if (refuses) {
        _land();
        _crossFade(previous, next, t);
        return;
      }
      final springs = next.flightSprings();
      final start = handedOver ? null : from ?? _appearing(previous, next);
      if (start == null || springs == null) {
        _land();
        return;
      }
      final flight = _flight ??= _resume() ?? _start(start, next);
      flight
        ..traits = next.traits
        ..fly(t, next.restGeometry(), springs, delay: _waitFor(flight));
      return;
    }
    departed = null;
    final fade = _fade;
    if (fade != null && fade.restsAt(fade.clock.now)) _endRefusal();
    final flight = _flight ??= _resume();
    if (flight == null || next == null) return;
    final t = _timeFor(next);
    final to = next.restGeometry();
    if (flight.target != to.rect) {
      flight.fly(
        t,
        to,
        next.flightSprings() ?? next.policy.springs,
        delay: _waitFor(flight),
      );
    }
    if (flight.settledAt(t)) _land();
  }

  void _crossFade(
    MatchParticipant previous,
    MatchParticipant next,
    double t,
  ) {
    final rest = next.restGeometry();
    final springs = next.flightSprings();
    final start = next.appearFrom(rest, springs);
    if (start != null && springs != null) {
      final flight = _flight = _start(start, next);
      flight.fly(t, rest, springs, delay: _waitFor(flight));
      return;
    }
    final stays =
        !_away.contains(previous) && previous.isLaidOut && previous.fades;
    // A page that comes or goes carries both views on its own transition.
    if (next.changesWithRoute ||
        previous.changesWithRoute ||
        previous.leavesWithRoute) {
      _outgoing = stays ? previous : null;
      return;
    }
    final spring = next.fadeSpring();
    if (!next.fades || spring == null) return;
    _outgoing = stays && previous.shows ? previous : null;
    _fade = MatchFade(clock: next.clock)
      ..traits = next.traits
      ..retain()
      ..start(t, spring);
    _outgoing?.scheduleDecision();
    next.scheduleDecision();
  }

  void _endRefusal() {
    final fade = _fade;
    final out = _outgoing;
    if (fade == null && out == null) return;
    _fade = null;
    _outgoing = null;
    fade?.unretain();
    for (final participant in [?out, ?owner]) {
      participant
        ..ownerChanged()
        ..scheduleDecision();
    }
    registry.sweepAfterFrame();
  }

  SourceGeometry? _appearing(
    MatchParticipant? previous,
    MatchParticipant next,
  ) {
    if (previous != null) return null;
    return next.appearFrom(next.restGeometry(), next.flightSprings());
  }

  SourceGeometry? _presentedOf(MatchParticipant? participant, double t) {
    if (participant == null) return null;
    final flight = _flight;
    if (flight != null) return flight.geometryAt(t);
    if (_away.contains(participant) || !participant.isLaidOut) return null;
    return participant.restGeometry();
  }

  MatchFlight _start(SourceGeometry from, MatchParticipant to) =>
      MatchFlight(from, clock: to.clock)
        ..traits = to.traits
        ..retain();

  MatchFlight? _resume() {
    final parked = _parked;
    _parked = null;
    return parked?..retain();
  }

  void _land() {
    final flight = _flight;
    if (flight == null) return;
    _flight = null;
    flight.unretain();
    owner?.ownerChanged();
    registry.sweepAfterFrame();
  }

  void leave(MatchParticipant participant) {
    if (identical(participant, owner)) {
      final presented =
          _flight?.geometryAt(_timeFor(participant)) ??
          participant.lastPresented();
      departed = presented;
      if (presented != null) {
        participant.departed(presented, participant.flightSprings());
      }
    }
    if (identical(participant, owner)) _endRefusal();
    if (identical(participant, _outgoing)) _outgoing = null;
    _arrivals.remove(participant);
    _away.add(participant);
    final flight = _flight;
    if (participants.isEmpty && flight != null) {
      _flight = null;
      _parked = flight..unretain();
    }
    stir();
    registry.sweepAfterFrame();
  }

  // At the frame's end: the participants still away have left.
  void sweep() {
    departed = null;
    _parked = null;
    _members.removeWhere(_away.contains);
    _away.clear();
    if (owner != null && !_members.contains(owner)) owner = null;
  }
}

/// The identities of one view, which every route and overlay in it shares.
@internal
final class MatchRegistry {
  factory MatchRegistry.of(PipelineOwner owner) =>
      _registries[owner] ??= MatchRegistry._();

  MatchRegistry._();

  static final Expando<MatchRegistry> _registries = Expando();

  // The entries of each identity in every view, and how many presentations
  // hold each identity: a hold is the identity's, in whatever view its
  // participants show, and outlasts them.
  static final Map<(MotionNamespace, Object), Set<MatchEntry>> _live = {};
  static final Map<(MotionNamespace, Object), int> _holds = {};

  final Map<(MotionNamespace, Object), MatchEntry> _entries = {};
  bool _sweeping = false;

  MatchEntry entryOf((MotionNamespace, Object) identity) {
    final entry = _entries[identity];
    if (entry != null) return entry;
    final made = _entries[identity] = MatchEntry(this, identity);
    (_live[identity] ??= {}).add(made);
    return made;
  }

  static void _heldChanged((MotionNamespace, Object) identity) {
    for (final entry in [...?_live[identity]]) {
      for (final participant in [...entry.participants]) {
        participant.ownerChanged();
      }
    }
  }

  void sweepAfterFrame() {
    if (_sweeping) return;
    _sweeping = true;
    // After the frame: a departed owner's place serves only the build it
    // left in, and an identity nothing holds is disposal.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _sweeping = false;
      _entries.removeWhere((identity, entry) {
        entry.sweep();
        if (!entry.isEmpty) return false;
        final live = _live[identity];
        if (live != null && live.remove(entry) && live.isEmpty) {
          _live.remove(identity);
        }
        return true;
      });
    }, debugLabel: 'Matched.sweep');
  }
}

/// Holds [identity] for a presentation until the returned callback releases it;
/// later calls of the callback do nothing.
///
/// Every participant of it, in every view, hears the change through
/// [MatchParticipant.ownerChanged], and one that joins while a hold lasts is
/// held too: a participant that hides for a presentation reads [isMatchHeld].
@internal
VoidCallback holdMatch((MotionNamespace, Object) identity) {
  final holds = MatchRegistry._holds;
  holds[identity] = (holds[identity] ?? 0) + 1;
  MatchRegistry._heldChanged(identity);
  var held = true;
  return () {
    if (!held) return;
    held = false;
    final left = holds[identity]! - 1;
    if (left == 0) {
      holds.remove(identity);
    } else {
      holds[identity] = left;
    }
    MatchRegistry._heldChanged(identity);
  };
}

/// Whether a presentation holds [identity] ([holdMatch]).
@internal
bool isMatchHeld((MotionNamespace, Object) identity) =>
    MatchRegistry._holds.containsKey(identity);

/// Where the participant of [identity] that would own it now is laid out,
/// in global coordinates, in the first view that has one; null when none
/// is.
@internal
SourceGeometry? matchGeometry((MotionNamespace, Object) identity) {
  for (final entry in MatchRegistry._live[identity] ?? const <MatchEntry>{}) {
    final geometry = entry.holderGeometry();
    if (geometry != null) return geometry;
  }
  return null;
}

/// How many identities the view of [owner] holds: a test's leak check.
@visibleForTesting
int debugMatchedIdentities(PipelineOwner owner) =>
    MatchRegistry._registries[owner]?._entries.length ?? 0;
