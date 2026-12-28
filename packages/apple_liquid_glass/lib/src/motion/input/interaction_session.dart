import 'dart:math' as math;

import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_event.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_input.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_values.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/painting.dart';
import 'package:meta/meta.dart';

/// What a session made of an input: whether the region holds or gives up
/// the touch, and the interactions' events.
///
/// See also:
///
///  * [InteractionSession], which makes it.
///  * [InteractionUpdate], the answer of one interaction.
@immutable
final class const SessionOutput({
  /// What the region does with the touch in the gesture arena:
  /// [GestureDisposition.accepted] holds it against other gestures,
  /// [GestureDisposition.rejected] gives it up, null leaves it be.
  final GestureDisposition? disposition,

  /// What the region does with the touches beside the input's own, by their
  /// pointers: a pinch that starts as one finger moves takes the other
  /// fingers too.
  final Map<int, GestureDisposition> others = const {},

  /// What the interactions did, for haptics.
  final List<InteractionEvent> events = const [],
}) {
  /// Describes a session's answer.
  this;

  /// Nothing to do.
  static const SessionOutput none = SessionOutput();
}

/// One region's input policy without widgets: who hears which input when,
/// the scroll delay, claims and loss.
///
/// UIKit: `UIScrollView.delaysContentTouches` with a control's tracking.
/// SwiftUI: a gesture's priority in a scroll view. Flutter: the gesture
/// arena, without its timers.
///
/// A control or content hears a touch at once outside a scroll view and
/// [scrollDelay] after contact inside one, or sooner once the finger drags
/// along one of its [Interaction.dragAxes] that no scroll view around
/// scrolls; a gesture hears it at contact, and so does one that does not wait
/// for scrolls ([Interaction.waitsForScrolls]). A touch released while held
/// back is delivered with its release, so a quick tap still activates. A touch
/// that a scroll takes while held back never reaches content; one already
/// delivered is cancelled. When an interaction recognizes its gesture, the
/// others are cancelled for the rest of the touch. Claims of content are
/// ignored, and those of a control wait while an interaction around the region
/// contends with it ([PointerDownInput.contestedAxes]). A second pointer during
/// a touch is rejected, unless an interaction takes several
/// ([InputKind.fingers], [InputKind.pinch]), which alone hears it. Timed
/// deliveries come due at [nextDue] and run in [advance], so scroll timing
/// replays from recorded input.
/// Observers ([InteractionRole.observer]) hear every pointer they accept
/// at once, beside all of this, and are not cancelled when another gesture
/// takes the touch.
///
/// A trackpad's pan ([PointerDownInput.isTrackpadPan]) is a touch for the
/// interactions that take it ([InputKind.trackpadPan]), less what scrolls
/// under the pointer ([PointerDownInput.innerScrollAxes]). It keeps to the
/// axis it begins along, decided in its first 4 points: those that
/// do not follow that axis ([Interaction.dragAxes]) give it up there, so a
/// list scrolls almost at once under a drag across it, as the trackpad, unlike
/// a finger, has no tap to tell from a scroll. Until an interaction claims it,
/// it gives way to a pointer that presses: fingers that rest on a trackpad to
/// click it have begun a pan.
///
/// See also:
///
///  * [Interaction], what a session runs.
///  * [InteractionInput], what it takes.
///  * [SessionOutput], what it answers.
final class InteractionSession(List<Interaction> interactions) {
  /// Creates a session over [interactions].
  this : interactions = List.unmodifiable(interactions) {
    _observers = [
      for (final i in this.interactions)
        if (i.role == InteractionRole.observer) i,
    ];
  }

  /// UIScrollView's delay before its content hears a touch, in seconds, in
  /// which a touch that moves becomes a scroll.
  ///
  /// It holds back what presses, a row or a control
  /// ([InteractionRole.content], [InteractionRole.control]). What recognizes a
  /// touch by itself hears it at contact, as [InteractionRole.gesture] does:
  /// the glass of a button lifts as soon in a scroll view as outside one while
  /// its press waits, and a control that times the finger itself counts from
  /// [PointerDownInput.contactTime].
  ///
  /// Measured: a list row held on the iOS 27 simulator highlights 0.155 to
  /// 0.166 s after the touch, this delay and the frame that shows it (lists
  /// passport, "Highlight timing"); a glass button in a scroll view lifts 0.041
  /// to 0.045 s after it, on an iPhone (glass button passport, "Spec").
  static const double scrollDelay = 0.15;

  /// UIKit's pan hysteresis, in points: how far a pan's finger travels
  /// before it begins, which the pan then takes out of its translation (a
  /// pan that begins at 15 points of travel reads 5).
  ///
  /// A drag starts past it by default (`DragInteraction.slop`), and a
  /// control held back for a scroll view hears a touch that drags this far
  /// along one of its [Interaction.dragAxes].
  ///
  /// Measured (sheets passport, "Spec - release").
  static const double panHysteresis = 10;

  /// [platform]'s gesture settings with a slop no longer than
  /// [panHysteresis].
  ///
  /// Under them (`MediaQueryData.gestureSettings`) a scroll view starts to drag
  /// as soon as a pan does. Give them to a container that both a drag and the
  /// scroll views in it move, as a sheet, so that it follows a finger alike
  /// wherever the finger is.
  static DeviceGestureSettings panSettings(DeviceGestureSettings platform) =>
      DeviceGestureSettings(
        touchSlop: math.min(platform.touchSlop ?? kTouchSlop, panHysteresis),
      );

  /// The interactions; when two recognize on one input, the first wins.
  final List<Interaction> interactions;

  late final List<Interaction> _observers;
  final Map<int, List<Interaction>> _observing = {};
  final List<Interaction> _accepting = [];
  final Set<Interaction> _failed = {};
  final Set<Interaction> _cancelled = {};
  // Those that have heard the end of [_down], while the others are told.
  final Set<Interaction> _ended = {};
  double _time = 0;
  final Map<Interaction, double> _held = {};
  PointerDownInput? _down;
  PointerMoveInput? _latest;
  bool _claimed = false;
  // The controls whose claims wait for the interactions around to give up.
  final Set<Interaction> _waiting = {};
  bool _panLocked = false;
  // Whether the page goes with the touch of [_down] on it.
  bool _leaves = false;

  // The fingers beside the touch of [_down], each with the interactions that
  // hear it. While one is down no new touch begins: a finger joins them.
  final Map<int, List<Interaction>> _others = {};
  // The axes scroll views under a trackpad's pan take it along.
  Set<Axis> _scrolledInside = const {};

  /// Whether nothing the interactions started is under way: no touch, no
  /// pointer an observer hears, and no held delivery or timed reaction due,
  /// a second tap's wait included.
  bool get isIdle =>
      _down == null && _others.isEmpty && _observing.isEmpty && nextDue == null;

  /// The time the next held delivery or timed reaction comes due, a
  /// reaction to hover between touches included.
  double? get nextDue {
    if (_leaves) return null;
    double? due;
    for (final at in _held.values) {
      due = earliestDue(due, at);
    }
    for (final interaction in interactions) {
      if (!_held.containsKey(interaction) &&
          !_cancelled.contains(interaction)) {
        due = earliestDue(due, interaction.nextDue);
      }
    }
    return due;
  }

  double _deliveryTime(Interaction interaction, PointerDownInput down) =>
      switch (interaction.role) {
        InteractionRole.gesture => down.contactTime,
        _ when down.scrollAxes.isEmpty || !interaction.waitsForScrolls =>
          down.time,
        _ => down.contactTime + scrollDelay,
      };

  /// Answers a stamped pointer, keyboard, hover or accessibility input,
  /// first for the observers and then for the others.
  ///
  /// Every input that is not of a touch ([TouchInput]) reaches every
  /// interaction.
  SessionOutput handle(InteractionInput input) {
    final observed = observe(input);
    final output = track(input);
    if (observed.events.isEmpty) return output;
    return SessionOutput(
      disposition: output.disposition,
      others: output.others,
      events: [...observed.events, ...output.events],
    );
  }

  /// Runs the held deliveries and timed reactions due by [time], each at
  /// its own time.
  SessionOutput advance(double time) {
    _time = time;
    if (_leaves) return SessionOutput.none;
    var output = SessionOutput.none;
    final down = _down;
    while (true) {
      Interaction? next;
      double? at;
      for (final MapEntry(:key, :value) in _held.entries) {
        if (value <= time && (at == null || value < at)) {
          next = key;
          at = value;
        }
      }
      if (next == null || at == null || down == null) break;
      _held.remove(next);
      output = _apply(output, next, _hear(next, down.continued(time: at)));
      final latest = _latest;
      if (latest != null) {
        output = _apply(output, next, _hear(next, latest.copyWith(time: at)));
      }
    }
    for (final interaction in interactions) {
      if (_held.containsKey(interaction) || _cancelled.contains(interaction)) {
        continue;
      }
      final due = interaction.nextDue;
      if (due != null && due <= time) {
        output = _apply(output, interaction, _react(interaction, time));
      }
    }
    return output;
  }

  // No scroll view takes a drag along an axis it does not scroll, so an
  // interaction that follows that drag has nothing left to wait for.
  SessionOutput _dragging(SessionOutput before, PointerMoveInput move) {
    final down = _down;
    if (down == null || _held.isEmpty) return before;
    var output = before;
    for (final interaction in _held.keys.toList()) {
      if (!_held.containsKey(interaction) ||
          !_drags(interaction, move, taken: down.scrollAxes)) {
        continue;
      }
      _held.remove(interaction);
      output = _apply(
        output,
        interaction,
        _hear(interaction, down.continued(time: move.time)),
      );
    }
    return output;
  }

  // Whether the finger drags along an axis that [interaction] follows and
  // nothing else takes it along.
  bool _drags(
    Interaction interaction,
    PointerMoveInput move, {
    required Set<Axis> taken,
  }) {
    final travel = move.position - _down!.position;
    return interaction.dragAxes.any((axis) {
      if (taken.contains(axis)) return false;
      final (along, across) = switch (axis) {
        Axis.horizontal => (travel.dx.abs(), travel.dy.abs()),
        Axis.vertical => (travel.dy.abs(), travel.dx.abs()),
      };
      return along >= panHysteresis && along > across;
    });
  }

  // Whether the claim of [control] holds the touch now.
  bool _claims(Interaction control) {
    final contested = _down?.contestedAxes;
    if (contested == null) return true;
    final move = _latest;
    return move != null && _drags(control, move, taken: contested);
  }

  // The claims that waited hold the touch from the move on that leaves nothing
  // around to take it.
  SessionOutput _claimWaiting(SessionOutput before) {
    var output = before;
    for (final control in _waiting.toList()) {
      if (_claimed) break;
      if (_failed.contains(control) || _cancelled.contains(control)) continue;
      output = _apply(
        output,
        control,
        const InteractionUpdate(verdict: .claimed),
      );
    }
    return output;
  }

  // Once a trackpad's pan has an axis, the interactions that do not follow
  // it there give it up; once it pinches, all but those that take a pinch do.
  SessionOutput _lockPan(SessionOutput before, PointerMoveInput move) {
    final down = _down;
    if (down == null || !down.isTrackpadPan || _claimed) return before;
    if (move.pinches) return _givePanUp(before, move, (_) => true);
    if (_panLocked) return before;
    final travel = move.position - down.position;
    final (dx, dy) = (travel.dx.abs(), travel.dy.abs());
    if (math.max(dx, dy) < _trackpadPanLock) return before;
    _panLocked = true;
    final axis = dx > dy ? Axis.horizontal : Axis.vertical;
    final scrolls = _scrolledInside.contains(axis);
    return _givePanUp(
      before,
      move,
      (interaction) => scrolls || !interaction.dragAxes.contains(axis),
    );
  }

  SessionOutput _givePanUp(
    SessionOutput before,
    PointerMoveInput move,
    bool Function(Interaction interaction) givesUp,
  ) {
    var output = before;
    for (final interaction in _accepting) {
      if (interaction.takesPinch || !givesUp(interaction)) continue;
      if (!_cancelled.add(interaction)) continue;
      final heard = _held.remove(interaction) == null;
      final update = heard
          ? _hear(
              interaction,
              PointerCancelInput(
                time: move.time,
                pointer: move.pointer,
                reason: PointerCancelReason.taken,
              ),
            )
          : InteractionUpdate.none;
      output = _apply(
        output,
        interaction,
        update.then(const InteractionUpdate(fails: true)),
      );
    }
    return output;
  }

  // One that throws leaves the input to the other interactions and to the
  // session, which otherwise would follow a touch that has lifted and take no
  // other.
  InteractionUpdate _hear(Interaction by, InteractionInput input) =>
      askApp(() => by.handle(input), otherwise: InteractionUpdate.none);

  InteractionUpdate _react(Interaction by, double time) =>
      askApp(() => by.advance(time), otherwise: InteractionUpdate.none);

  SessionOutput _deliver(SessionOutput before, InteractionInput input) {
    var output = before;
    for (final interaction in _accepting) {
      if (!_held.containsKey(interaction) &&
          !_cancelled.contains(interaction)) {
        output = _apply(output, interaction, _hear(interaction, input));
      }
    }
    return output;
  }

  // One that recognizes at the end takes nothing from those that heard it.
  SessionOutput _tellEnd(SessionOutput before, TouchInput input) {
    var output = before;
    for (final interaction in _accepting) {
      if (_held.containsKey(interaction) || _cancelled.contains(interaction)) {
        continue;
      }
      _ended.add(interaction);
      output = _apply(output, interaction, _hear(interaction, input));
    }
    return output;
  }

  SessionOutput _apply(
    SessionOutput output,
    Interaction interaction,
    InteractionUpdate update,
  ) {
    if (interaction.role == InteractionRole.observer) {
      if (update.events.isEmpty) return output;
      return SessionOutput(
        disposition: output.disposition,
        others: output.others,
        events: [...output.events, ...update.events],
      );
    }
    // One that takes several fingers takes each of them, whatever claimed the
    // first.
    final several = update.recognizes && interaction.takesSeveral;
    final asks = update.claims && (!_claimed || several);
    final claim =
        asks &&
        switch (interaction.role) {
          InteractionRole.gesture => true,
          InteractionRole.control => update.recognizes || _claims(interaction),
          InteractionRole.content || InteractionRole.observer => false,
        };
    if (asks && !claim && interaction.role == InteractionRole.control) {
      _waiting.add(interaction);
    }
    if (claim) _claimed = true;
    final others = {
      ...output.others,
      if (update.recognizes) ..._recognized(interaction),
      if (claim && several) ...{
        ?_down?.pointer: GestureDisposition.accepted,
        for (final MapEntry(:key, :value) in _others.entries)
          if (value.contains(interaction)) key: GestureDisposition.accepted,
      },
    };
    final reject =
        update.fails &&
        _failed.add(interaction) &&
        !_claimed &&
        _failed.length == _accepting.length;
    final disposition = switch ((claim, reject)) {
      (true, _) => GestureDisposition.accepted,
      (_, true) => GestureDisposition.rejected,
      _ => null,
    };
    if (disposition == null && others.isEmpty && update.events.isEmpty) {
      return output;
    }
    return SessionOutput(
      disposition: output.disposition ?? disposition,
      others: others,
      events: [...output.events, ...update.events],
    );
  }

  // Cancels the interactions beside [winner], and gives up the fingers that
  // nothing hears any more.
  Map<int, GestureDisposition> _recognized(Interaction winner) {
    void take(Interaction from, int pointer) => _hear(
      from,
      PointerCancelInput(
        time: _time,
        pointer: pointer,
        reason: PointerCancelReason.taken,
      ),
    );
    final pointer = _down?.pointer;
    for (final other in _accepting) {
      if (identical(other, winner) ||
          _ended.contains(other) ||
          !_cancelled.add(other)) {
        continue;
      }
      if (_held.remove(other) != null || pointer == null) continue;
      take(other, pointer);
    }
    final left = <int, GestureDisposition>{};
    for (final MapEntry(key: pointer, value: hearing)
        in _others.entries.toList()) {
      for (final other in hearing.toList()) {
        if (identical(other, winner)) continue;
        hearing.remove(other);
        take(other, pointer);
      }
      if (hearing.isNotEmpty) continue;
      _others.remove(pointer);
      left[pointer] = GestureDisposition.rejected;
    }
    return left;
  }

  // A finger that lands beside others, for the interactions that take several.
  SessionOutput _join(PointerDownInput down) {
    const rejected = SessionOutput(disposition: GestureDisposition.rejected);
    if (down.isTrackpadPan) return rejected;
    final hearing = _others[down.pointer] = <Interaction>[];
    var output = SessionOutput.none;
    for (final interaction in interactions) {
      if (interaction.role == InteractionRole.observer ||
          !interaction.takesSeveral ||
          _cancelled.contains(interaction) ||
          !interaction.hears(down)) {
        continue;
      }
      hearing.add(interaction);
      final update = _hear(interaction, down);
      output = _apply(output, interaction, update);
      // It takes the finger: the rest never hear of it.
      if (update.recognizes) break;
    }
    if (hearing.isNotEmpty) return output;
    _others.remove(down.pointer);
    return rejected;
  }

  SessionOutput _tellOthers(List<Interaction> hearing, TouchInput input) {
    var output = SessionOutput.none;
    for (final interaction in hearing.toList()) {
      // One hears a single end of the finger.
      if (input is PointerMoveInput
          ? !hearing.contains(interaction)
          : !hearing.remove(interaction)) {
        continue;
      }
      output = _apply(output, interaction, _hear(interaction, input));
    }
    return output;
  }

  // An interaction that lost this touch is free again: what it waits for
  // between touches, such as a resting mouse, still comes due.
  void _end() {
    _down = null;
    _latest = null;
    _held.clear();
    _ended.clear();
    _waiting.clear();
    _leaves = false;
    if (_others.isEmpty) _cancelled.clear();
  }
}

/// How far a trackpad's pan travels before it keeps to its axis, in points.
///
/// NEAR, ours: not measured. Fingers that come down on a trackpad shake by a
/// point or two.
const double _trackpadPanLock = 4;

/// The pointer of a gesture the wheel makes, which no touch has.
@internal
const int wheelPointer = -1;

/// How an input host hands a session its touches, in two halves.
///
/// The pointer line (`PointerLine`) hands each event to the observers
/// ([observe]) as it reaches the region, as a `Listener` hears it, for as
/// long as [observes] the pointer; and to the others ([track]) where the
/// gesture arena's members hear it, while the region contends for the
/// touch. When another gesture takes the touch it tells the others
/// ([lost]) and keeps handing the observers the pointer until it lifts:
///
/// ```text
///            down     lost        up
/// track      +--------+                   arena members
/// observes   +--------------------+       observers of that pointer
/// ```
@internal
extension InteractionSessionInternal on InteractionSession {
  /// Whether an observer hears [pointer]: one accepted its down and it has
  /// not lifted or been cancelled.
  bool observes(int pointer) => _observing.containsKey(pointer);

  /// Answers a stamped pointer input for the observers only: what an input
  /// host hands on as the event reaches the region, as a `Listener` hears
  /// it, before the gesture arena's members hear it ([track]).
  SessionOutput observe(InteractionInput input) {
    final List<Interaction>? observers;
    switch (input) {
      case PointerDownInput(:final pointer):
        observers = [
          for (final observer in _observers)
            if (observer.hears(input)) observer,
        ];
        if (observers.isEmpty) return SessionOutput.none;
        _observing[pointer] = observers;
      case PointerMoveInput(:final pointer):
        observers = _observing[pointer];
      case PointerUpInput(:final pointer) || PointerCancelInput(:final pointer):
        observers = _observing.remove(pointer);
      default:
        return SessionOutput.none;
    }
    if (observers == null) return SessionOutput.none;
    // A trackpad's pinch is no pan, unless something already drags with it.
    final pinches = input is PointerMoveInput && input.pinches && !_claimed;
    final events = <InteractionEvent>[
      for (final observer in observers)
        if (!pinches || observer.takesPinch) ..._hear(observer, input).events,
    ];
    return events.isEmpty ? SessionOutput.none : SessionOutput(events: events);
  }

  /// The axes along which the interactions that contend with the controls
  /// inside the region ([Interaction.contendsWithControls]) still may take the
  /// touch of [pointer] from them once it makes [move], which the session has
  /// not heard yet: none for those that only hold it, and null once each has
  /// given it up.
  Set<Axis>? contest(int pointer, PointerMoveInput? move) {
    final hearing = _down?.pointer == pointer ? _accepting : _others[pointer];
    return contestOfAll([
      for (final interaction in hearing ?? const <Interaction>[])
        _contestOf(interaction, move),
    ]);
  }

  // What [interaction] may still take the touch along once the finger makes
  // [move]. One due by then is recognized before it hears the move.
  Set<Axis>? _contestOf(Interaction interaction, PointerMoveInput? move) {
    if (_failed.contains(interaction) || _cancelled.contains(interaction)) {
      return null;
    }
    final due = interaction.nextDue;
    final first = due != null && move != null && due <= move.time;
    return interaction.contests(first ? null : move);
  }

  /// Hands [move], on which a control inside the region took the touch, to the
  /// interactions that give it up there of themselves: they fail as they would
  /// have on hearing it, before [lost] cancels the others.
  SessionOutput concede(PointerMoveInput move) {
    var output = SessionOutput.none;
    if (_down?.pointer != move.pointer) return output;
    for (final interaction in _accepting) {
      if (_held.containsKey(interaction) ||
          _contestOf(interaction, null) == null ||
          _contestOf(interaction, move) != null) {
        continue;
      }
      output = _apply(output, interaction, _hear(interaction, move));
    }
    return output;
  }

  /// Answers a stamped input for every interaction but the observers: what
  /// an input host hands on where the gesture arena's members hear the
  /// event.
  SessionOutput track(InteractionInput input) {
    _time = input.time;
    switch (input) {
      case PointerDownInput():
        var output = SessionOutput.none;
        if (_others.isNotEmpty) return _join(input);
        if (_down case final followed?) {
          if (!followed.isTrackpadPan ||
              input.isTrackpadPan ||
              _claimed ||
              !interactions.any(
                (i) => i.role != InteractionRole.observer && i.hears(input),
              )) {
            return _join(input);
          }
          // What gives the pan up says nothing about this touch.
          output = SessionOutput(
            events: lost(input.time, followed.pointer).events,
          );
        }
        _accepting.clear();
        _failed.clear();
        _cancelled.clear();
        _held.clear();
        _waiting.clear();
        _claimed = false;
        _panLocked = false;
        _scrolledInside = input.isTrackpadPan
            ? input.innerScrollAxes
            : const {};
        for (final interaction in interactions) {
          if (interaction.role != InteractionRole.observer &&
              interaction.hears(input) &&
              (!input.isTrackpadPan ||
                  interaction.takesPinch ||
                  interaction.dragAxes.any(
                    (axis) => !_scrolledInside.contains(axis),
                  ))) {
            _accepting.add(interaction);
          }
        }
        if (_accepting.isEmpty) {
          return const SessionOutput(disposition: GestureDisposition.rejected);
        }
        _down = input;
        _latest = null;
        // Held until its turn: one before it that recognizes takes the touch,
        // and the rest never hear of it.
        for (final interaction in _accepting) {
          _held[interaction] = _deliveryTime(interaction, input);
        }
        for (final interaction in _accepting) {
          final at = _held[interaction];
          if (at == null || at > input.time) continue;
          _held.remove(interaction);
          output = _apply(output, interaction, _hear(interaction, input));
        }
        return output;
      case PointerMoveInput():
        if (_others[input.pointer] case final hearing?) {
          return _tellOthers(hearing, input);
        }
        if (_down?.pointer != input.pointer || _leaves) {
          return SessionOutput.none;
        }
        _latest = input;
        return _claimWaiting(
          _deliver(
            _dragging(_lockPan(advance(input.time), input), input),
            input,
          ),
        );
      case PointerUpInput() || PointerCancelInput()
          when _others.containsKey((input as TouchInput).pointer):
        final output = _tellOthers(_others[input.pointer]!, input);
        _others.remove(input.pointer);
        if (_down == null) _end();
        return output;
      case PointerUpInput():
        final down = _down;
        if (down == null || down.pointer != input.pointer) {
          return SessionOutput.none;
        }
        var output = advance(input.time);
        for (final interaction in _held.keys.toList()) {
          if (_held.remove(interaction) == null) continue;
          output = _apply(
            output,
            interaction,
            _hear(interaction, down.continued(time: input.time)),
          );
        }
        output = _tellEnd(output, input);
        _end();
        return output;
      case PointerAcceptedInput():
        if (_down?.pointer != input.pointer) return SessionOutput.none;
        return _deliver(SessionOutput.none, input);
      case PointerCancelInput():
        final down = _down;
        if (down == null || down.pointer != input.pointer) {
          return SessionOutput.none;
        }
        final output = _tellEnd(SessionOutput.none, input);
        _end();
        return output;
      default:
        var output = SessionOutput.none;
        for (final interaction in interactions) {
          if (input is PointerScrollInput && !interaction.hearsScroll(input)) {
            continue;
          }
          output = _apply(output, interaction, _hear(interaction, input));
        }
        return output;
    }
  }

  /// The touch of [pointer] went to another gesture at [time], or the region
  /// gave it up: held deliveries are dropped and delivered interactions
  /// cancelled.
  ///
  /// Observers keep hearing it.
  SessionOutput lost(double time, int pointer) => track(
    PointerCancelInput(
      time: time,
      pointer: pointer,
      reason: PointerCancelReason.taken,
    ),
  );

  /// Whether an interaction shows the touch of [pointer] pressed.
  bool presses(int pointer) =>
      _down?.pointer == pointer && _accepting.any((i) => i.pressed) ||
      (_observing[pointer]?.any((i) => i.pressed) ?? false);

  /// The page of the region goes for good at [time] with the touch of
  /// [pointer] on it: what shows it pressed does so until the touch ends, and
  /// hears nothing else of it. The others are cancelled, and nothing comes due.
  SessionOutput leave(double time, int pointer) {
    var output = SessionOutput.none;
    if (_down?.pointer != pointer) return output;
    _time = time;
    _leaves = true;
    for (final interaction in _accepting) {
      if (interaction.pressed || !_cancelled.add(interaction)) continue;
      if (_held.remove(interaction) != null) continue;
      output = _apply(
        output,
        interaction,
        _hear(
          interaction,
          PointerCancelInput(
            time: time,
            pointer: pointer,
            reason: PointerCancelReason.platform,
          ),
        ),
      );
    }
    return output;
  }

  /// Ends at [time], for [reason], the gestures the wheel made
  /// ([PointerScaleInput]), which no touch ends: they hear a cancel of
  /// [wheelPointer].
  void endWheel(double time, PointerCancelReason reason) {
    for (final interaction in interactions) {
      if (!interaction.takesPinch) continue;
      _hear(
        interaction,
        PointerCancelInput(time: time, pointer: wheelPointer, reason: reason),
      );
    }
  }
}
