import 'dart:ui' as ui;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis/input.dart';
import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/kinesis/widgets.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:apple_liquid_glass/src/motions/island_motion.dart'
    show GlassContainerVariantInternal, GlassUnionMotion;
import 'package:apple_liquid_glass/src/motions/island_pulse_blur.dart';
import 'package:apple_liquid_glass/src/surfaces/group.dart';
import 'package:apple_liquid_glass/src/surfaces/surface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/painting.dart';

/// Glass islands that belong together: they read what lies behind them
/// once, fuse where they come within [spacing] of each other, and morph
/// into each other by id.
///
/// UIKit: `UIGlassContainerEffect`. SwiftUI: `GlassEffectContainer`.
///
/// Put [GlassIsland]s anywhere below it. An island's id is the
/// container's own unless the island names a namespace: an island never
/// morphs into one of another container under the same id, as on iOS.
/// The islands a container shows in its first frame stand in place; later
/// ones come and go by their transition, each on its own, as
/// [GlassIslandLaw] decides, however many come or go at once. Under the
/// container's own animation, an island that others grew out of or shrank
/// into in a change swells once, toward a single one and about its center
/// for more, and is pushed toward those that came in.
///
/// A change made inside [withGlassContainerAnimation] runs the container's
/// own animation: the [variant]'s spring (iOS 27's default container
/// animation, response 0.5 and damping 0.7, for
/// [GlassContainerVariant.standard]), with the swell, the push and the
/// stagger. So does a change with no animation of its own, a bare
/// `setState`: this package's reading, where SwiftUI cuts. A change made
/// inside `withSpring` moves the islands on that spring alone, with no
/// swell and no stagger, and one inside `withoutAnimation` cuts. Under
/// Reduce Motion the container's spring is critically damped, nothing
/// swells, an island slides from its neighbour at full size and
/// materializes by its opacity alone.
///
/// ```dart
/// GlassContainer(
///   spacing: 12,
///   child: Row(
///     children: [
///       GlassIsland(id: #edit, child: editButton),
///       if (selecting) GlassIsland(id: #share, child: shareButton),
///     ],
///   ),
/// )
///
/// // Elsewhere, as the selection starts:
/// withGlassContainerAnimation(() => setState(() => selecting = true));
/// ```
///
/// A leaving island's content leaves with its glass, faded and clipped
/// with it, as an image of how it last drew: it no longer changes. An
/// island that joins or leaves a union, or leaves the container from one,
/// moves the union's body to its new bounds and swells it; one split off
/// grows out of the union, one merged in shrinks its glass into it, and a
/// member that leaves the container leaves no glass of its own.
///
/// A materializing island draws as a group of its own, fused with none of
/// its neighbours, until it is fully there, and blurs with its content by
/// iOS's 10 (1 - p) points, none under Reduce Motion. Under the container's
/// own animation, the island another grows out of or shrinks into blurs its
/// content for about half a second as it pulses, its glass fused in its
/// group, none under Reduce Motion.
///
/// Fidelity. On liquid glass the blur is drawn where the glass reads a copy
/// of what lies under it, as the composer this package installs has it do
/// wherever full glass draws; glass that reads its backdrop, over a platform
/// view or under `flutter test` by default, materializes sharp. An island
/// materializing out draws apart, and blurs, from its second frame, a frame
/// later than on iOS. The pulse blurs the partner's content; whether iOS
/// also blurs its glass is not separated in the captures. A union member's
/// content comes and goes without the
/// materialize.
class GlassContainer extends StatefulWidget {
  /// Groups the islands in [child].
  const GlassContainer({
    required this.child,
    this.spacing,
    this.variant = GlassContainerVariant.standard,
    super.key,
  });

  /// How close islands come before they fuse and how far an island looks
  /// for a neighbour to grow out of, in points; null fuses none and grows
  /// an island only out of one it touches.
  final double? spacing;

  /// The animation the islands run where a change asks for the container's
  /// own: a bare `setState`, or [withGlassContainerAnimation] with a change
  /// that names no variant.
  ///
  /// UIKit: [GlassContainerVariant.toolbar] and
  /// [GlassContainerVariant.search] are what its bars and search field
  /// run; an app's container runs [GlassContainerVariant.standard].
  final GlassContainerVariant variant;

  /// The subtree holding the islands.
  final Widget child;

  @override
  State<GlassContainer> createState() => _GlassContainerState();
}

/// What one change asks of the glass containers it reaches: which variant's
/// animation runs, whether islands that come and go grow out of neighbours,
/// and when it starts.
///
/// SwiftUI: the transaction of a change to a `GlassEffectContainer` that
/// asks for the default animation; UIKit sets the toolbar and search
/// variants on it for its bars and search field.
///
/// ```dart
/// // A page that cross-fades: every island that comes or goes materializes.
/// withGlassContainerAnimation(
///   () => setState(() => page = next),
///   change: const GlassContainerChange(matches: false),
/// );
/// ```
///
/// See also:
///
///  * [withGlassContainerAnimation], which runs changes with one.
///  * [GlassContainerVariant], the animations a change can ask for.
@immutable
final class GlassContainerChange {
  /// Creates a change; by default each container runs its own variant,
  /// islands match their neighbours, and the change starts at once.
  const GlassContainerChange({
    this.variant,
    this.matches = true,
    this.cutsUnmatchedInserts = false,
    this.delay = 0,
  }) : assert(delay >= 0, 'A change starts now or later.');

  /// The variant whose animation runs, or null for each container's own
  /// ([GlassContainer.variant]).
  ///
  /// Its spring is also the one layout follows, a `MotionLayout`'s
  /// children included; with none named that is the standard variant's, so
  /// a host whose content must move with the glass of a container of
  /// another variant, as a bar's does, names that variant here.
  final GlassContainerVariant? variant;

  /// Whether an island that comes or goes with no island handing it its
  /// identity grows out of a neighbour or shrinks into one; false
  /// materializes every one, as a page that cross-fades does. An identity
  /// that one island hands another flies either way.
  final bool matches;

  /// Whether an island that comes in with no neighbour to grow out of
  /// appears at once instead of materializing, as a toolbar's items do
  /// when a pop brings them back; one that grows out of a neighbour still
  /// does, and an island that leaves is not affected. With [matches] false
  /// no island grows out of a neighbour, so every one that comes in
  /// appears at once.
  final bool cutsUnmatchedInserts;

  /// Seconds from the call until the change starts: the islands, the
  /// values the changes set and the layout they cause all keep their
  /// course until then.
  final double delay;

  @override
  bool operator ==(Object other) =>
      other is GlassContainerChange &&
      other.variant == variant &&
      other.matches == matches &&
      other.cutsUnmatchedInserts == cutsUnmatchedInserts &&
      other.delay == delay;

  @override
  int get hashCode =>
      Object.hash(variant, matches, cutsUnmatchedInserts, delay);

  @override
  String toString() =>
      'GlassContainerChange(variant: $variant, matches: $matches, '
      'cutsUnmatchedInserts: $cutsUnmatchedInserts, delay: $delay)';
}

final _changeKey = MotionTransactionKey<GlassContainerChange?>(
  null,
  debugLabel: 'GlassContainerChange',
);

/// Runs [changes] on the glass containers' own animation, as [change] asks:
/// the islands of every container they change move on its variant's
/// spring, an island that grows out of a neighbour holds its appearance for
/// the stagger, and the neighbour swells and is pushed.
///
/// SwiftUI: `withAnimation(.default)` around changes to a
/// `GlassEffectContainer`.
///
/// It is also a `withSpring` on the variant's spring, after the change's
/// [GlassContainerChange.delay]: the values the changes set, and the
/// children a `MotionLayout` lays out, move with the glass. A container of
/// a variant the change does not name moves its glass on its own
/// variant's spring while layout follows the standard one, so name the
/// variant where content must keep to the glass of such a container.
///
/// Inside an enclosing `withoutAnimation` everything cuts. Inside an
/// enclosing `withSpring` the containers still run their own animation,
/// while layout follows the enclosing spring and starts when it does: the
/// change's delay then holds back only the values set inside it.
///
/// ```dart
/// withGlassContainerAnimation(() => setState(() => open = !open));
/// ```
///
/// See also:
///
///  * [GlassContainer], whose islands it animates.
///  * [GlassContainerChange], what one change can ask.
///  * `withSpring`, which moves the islands on an app's spring instead.
void withGlassContainerAnimation(
  VoidCallback changes, {
  GlassContainerChange change = const GlassContainerChange(),
}) => withSpring(
  (change.variant ?? GlassContainerVariant.standard).spring,
  () => withTransaction(_changeKey, change, changes),
  delay: change.delay,
);

/// What the frame's change asks of one container, read from the
/// transaction it was made in.
final class _FrameChange {
  const _FrameChange({
    required this.springs,
    required this.variant,
    this.byContainer = false,
    this.matches = true,
    this.cutsUnmatchedInserts = false,
    this.wait = 0,
  });

  // The springs the glass moves on, or null for a cut.
  final RectSprings? springs;

  // The variant whose law runs: its stagger and its partner's swell.
  final GlassContainerVariant variant;

  // Whether the change runs the container's own animation, with its swell,
  // push and stagger.
  final bool byContainer;

  final bool matches;
  final bool cutsUnmatchedInserts;

  // Seconds from now until the change starts.
  final double wait;

  // The transition an island takes in this change.
  GlassIslandTransition transitionOf(GlassIslandTransition transition) =>
      matches || transition != GlassIslandTransition.matched
      ? transition
      : GlassIslandTransition.materialize;
}

/// Where one island's glass is drawn as it leaves: a body the container
/// builds hidden for each island, in the island's glass, so any number of
/// islands leave in the frame they go.
final class _LeaveSlot {
  _LeaveSlot(MotionClock clock, this.glass)
    : motion = GlassIslandLeaveMotion(clock: clock);

  final GlassIslandLeaveMotion motion;
  late final MotionSelection<GlassFrame> frame = motion.select(
    (motion) => motion.frame,
  );
  Glass glass;

  // The island's content as it last drew, where it drew it, while it
  // leaves.
  final content = ValueNotifier<_LeavingContent?>(null);

  void showContent(_LeavingContent? next) {
    content.value?.image.dispose();
    content.value = next;
  }

  // The identity it draws leaving and the time it started, so an identity
  // taken in that frame stops it.
  (MotionNamespace, Object)? identity;
  double startedAt = double.nan;

  // Its island has gone: it goes once it rests.
  bool retired = false;
}

/// A leaving island's content: an image of it as it last drew, and the
/// rect it drew in, in the container's coordinates.
final class _LeavingContent {
  const _LeavingContent(this.image, this.rect);

  final ui.Image image;
  final Rect rect;
}

/// A union in a container: its namespace, its id and whether its glass is
/// clear.
typedef _UnionKey = (MotionNamespace, Object, bool);

/// The one glass body of the islands of a union: drawn by the container
/// under their content, over their bounding box, in its first member's
/// shape and glass.
final class _UnionSlot {
  _UnionSlot(MotionClock clock, this.glass)
    : motion = GlassUnionMotion(clock: clock);

  final members = <_GlassIslandState>[];
  final GlassUnionMotion motion;

  // The members it was drawn over in the last resolve, where they stood in
  // the container: a member that joins or leaves since moves the body.
  Map<_GlassIslandState, Rect> shown = const {};
  final frame = ValueNotifier<GlassFrame>(
    const GlassFrame(rect: Rect.zero, opacity: 0),
  );
  Glass glass;

  // Whether the container builds the body: until it does, the members draw
  // their own glass.
  final built = ValueNotifier<bool>(false);
}

/// An island leaving while it owned its identity, as its container sees it
/// until the frame's resolve phase decides what to draw.
final class _Departure {
  const _Departure({
    required this.slot,
    required this.identity,
    required this.presented,
    required this.springs,
    required this.transition,
    required this.shape,
    required this.hasId,
    required this.content,
    required this.tint,
    required this.union,
    required this.rest,
    required this.momentum,
  });

  final _LeaveSlot slot;
  final (MotionNamespace, Object) identity;
  final SourceGeometry presented;
  final RectSprings? springs;
  final GlassIslandTransition transition;
  final LiquidShape shape;
  final bool hasId;
  final Color? tint;

  // The union whose body drew the island's glass, if any: while the union
  // keeps another member, the island leaves no glass of its own.
  final _UnionSlot? union;

  // Where the island was laid out in the container as the last frame ended,
  // which a body turned inside its hold leaves from, or null to leave from
  // where it was presented.
  final Rect? rest;

  // How the island came in as it turned to leave, if a leave picks it up.
  final GlassIslandMomentum? momentum;

  // An image of the content as it last drew, taken only for an island that
  // draws leaving: the content's layer lives until the frame ends.
  final ui.Image? Function() content;
}

/// An island that grew out of a partner or shrank into one in a change
/// under the container's own animation, as the partner reacts to it: an
/// island's state or a union's slot, [rect] the partner as the law read it,
/// [center] the island's, where it rests or was last presented.
final class _Match {
  const _Match(this.partner, this.rect, this.center, {required this.inserted});

  final Object partner;
  final Rect rect;
  final Offset center;
  final bool inserted;
}

class _GlassContainerState extends State<GlassContainer> {
  final _namespace = MotionNamespace(debugLabel: 'GlassContainer');
  final _islands = <_GlassIslandState>{};
  final _slots = <_LeaveSlot>[];
  final _unions = <_UnionKey, _UnionSlot>{};
  final _departures = <_Departure>[];
  late final MotionClock _clock = MotionClockScope.of(context);
  MotionTraits _traits = const MotionTraits();
  _RenderIslandHost? _host;
  bool _settled = false;
  bool _rebuildScheduled = false;
  // Where each island stood in the container as the last frame ended: an
  // island coming in finds its neighbours where they were before the
  // change, as iOS reads them. In the container's own coordinates, so a
  // scroll that carries the container keeps them true.
  Map<_GlassIslandState, Rect> _before = const {};
  // Where the islands that left in this frame were last drawn, by
  // identity: an island coming in grows out of one, as that one shrinks
  // into it.
  final _gone = <(MotionNamespace, Object), Rect>{};

  @override
  void initState() {
    super.initState();
    // After the frame: islands of the container's first frame stand in
    // place, a flag reset.
    SchedulerBinding.instance.addPostFrameCallback(
      (_) => _settled = true,
      debugLabel: 'GlassContainer.settled',
    );
    _recordAfterFrame();
  }

  void _recordAfterFrame() {
    // After the frame: once nothing lays out, where the islands stand, for
    // the next frame's change to find them; nothing draws from it.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _gone.clear();
      final host = _host;
      _before = host == null || !host.attached
          ? const {}
          : {
              for (final island in _islands)
                if (island._rectIn(host) case final rect?) island: rect,
            };
      _recordAfterFrame();
    }, debugLabel: 'GlassContainer.before');
  }

  // The union whose body drew [island]'s glass in the last frame, if any:
  // that union, one element over its members' bounds, is a partner, not
  // the member (islands passport, union).
  _UnionSlot? _drawingUnion(_GlassIslandState island) {
    for (final slot in _unions.values) {
      if (slot.shown.containsKey(island)) return slot;
    }
    return null;
  }

  static Rect? _boundsOf(Iterable<Rect> rects) {
    Rect? bounds;
    for (final rect in rects) {
      bounds = bounds?.expandToInclude(rect) ?? rect;
    }
    return bounds;
  }

  // What an island coming in now may grow out of: the other islands and the
  // unions where they stood before the change, and the islands that left in
  // it with no island holding their identity, which are also [gone]; and the
  // islands that came in with it, where they are now, which it reaches a
  // partner through. [owners] names the island or union of each source.
  ({
    List<Rect> sources,
    List<Rect> joining,
    List<Rect> gone,
    Map<Rect, Object> owners,
  })
  _partnersOf(_GlassIslandState island) {
    final sources = <Rect>[];
    final owners = <Rect, Object>{};
    final joining = <Rect>[];
    final gone = <Rect>[];
    final host = _host;
    final toGlobal = host == null || !host.attached
        ? null
        : host.getTransformTo(null);
    for (final other in _islands) {
      if (identical(other, island) || _drawingUnion(other) != null) continue;
      final before = _before[other];
      if (before != null && toGlobal != null) {
        final rect = MatrixUtils.transformRect(toGlobal, before);
        sources.add(rect);
        owners[rect] = other;
      } else if (other._restRect() case final rect?) {
        joining.add(rect);
      }
    }
    if (toGlobal != null) {
      for (final slot in _unions.values) {
        final bounds = _boundsOf([
          for (final member in slot.shown.keys) ?_before[member],
        ]);
        if (bounds == null) continue;
        final rect = MatrixUtils.transformRect(toGlobal, bounds);
        sources.add(rect);
        owners[rect] = slot;
      }
    }
    for (final MapEntry(key: identity, value: rect) in _gone.entries) {
      if (_islands.any((other) => other._identity == identity)) continue;
      sources.add(rect);
      gone.add(rect);
    }
    return (sources: sources, joining: joining, gone: gone, owners: owners);
  }

  // The islands that grew out of a partner or shrank into one in this
  // frame: each partner reacts once to all of its own in the container's
  // next resolve round, when every island of the change has found its own.
  final _matches = <_Match>[];

  void _matched(_Match match) {
    _matches.add(match);
    _host?.scheduleResolve();
  }

  List<_Match> _takeMatches() {
    final matches = List.of(_matches);
    _matches.clear();
    return matches;
  }

  // Each partner swells once for the islands that grew out of it or shrank
  // into it in the change, about its center for two or more, and is pushed
  // toward the islands that came in.
  void _react(List<_Match> matches) {
    if (matches.isEmpty) return;
    final byPartner = <Object, List<_Match>>{};
    for (final match in matches) {
      (byPartner[match.partner] ??= []).add(match);
    }
    final now = _clock.now;
    final change = _change();
    final tuning = change.variant.partner;
    for (final MapEntry(key: partner, value: own) in byPartner.entries) {
      final rect = own.first.rect;
      final anchor = GlassIslandLaw.pulseAnchor(rect, [
        for (final match in own) match.center,
      ]);
      final kick = GlassIslandLaw.kickOf(rect, [
        for (final match in own)
          if (match.inserted) match.center,
      ], tuning.kickFactor);
      switch (partner) {
        case _UnionSlot(:final motion):
          motion.react(
            now,
            box: rect.size,
            anchor: anchor,
            kick: kick,
            tuning: tuning,
            delay: change.wait,
          );
        case _GlassIslandState(:final mounted) when mounted:
          final box = partner.context.findRenderObject();
          if (box is! RenderBox || !box.hasSize) continue;
          partner._motion.react(
            now,
            box: box.size,
            anchor: anchor,
            kick: kick,
            variant: change.variant,
            delay: change.wait,
          );
          if (!_traits.reduceMotion) {
            partner._pulse.pulse(now, delay: change.wait);
          }
      }
    }
  }

  _LeaveSlot _join(_GlassIslandState island) {
    _islands.add(island);
    final slot = _LeaveSlot(_clock, island.widget.glass);
    _slots.add(slot);
    _rebuildSlots();
    return slot;
  }

  // Puts [island] in the union [key], or in none, where it was in [from].
  void _unite(
    _GlassIslandState island,
    _UnionKey? key, {
    _UnionKey? from,
  }) {
    if (from == key) return;
    if (from != null) {
      final left = _unions[from];
      left?.members.remove(island);
      if (left != null && left.members.isEmpty) {
        _unions.remove(from);
        _rebuildSlots();
      }
    }
    if (key == null) return;
    final slot = _unions.putIfAbsent(key, () {
      _rebuildSlots();
      return _UnionSlot(_clock, island.widget.glass);
    });
    slot.members.add(island);
    _host?.scheduleResolve();
  }

  // What the frame's change asks of the container: a change inside
  // withGlassContainerAnimation, or with no animation of its own, runs the
  // container's own animation on its variant, the one the change names
  // first; one inside withSpring moves the glass on that spring alone; and
  // one inside withoutAnimation cuts. Under Reduce Motion the container's
  // own animation runs critically damped, with no swell and no stagger.
  _FrameChange _change() {
    final asked = MotionTransaction.layoutValue(_changeKey);
    final given = MotionTransaction.layoutSpring?.resolve(
      reduceMotion: _traits.reduceMotion,
    );
    if (given != null && given.isImmediate) {
      return _FrameChange(springs: null, variant: widget.variant);
    }
    final wait = MotionTransaction.layoutWait(_clock);
    if (asked == null && given != null) {
      return _FrameChange(
        springs: RectSprings.all(given),
        variant: widget.variant,
        wait: wait,
      );
    }
    final variant = asked?.variant ?? widget.variant;
    return _FrameChange(
      springs: RectSprings.all(
        variant.spring.resolve(reduceMotion: _traits.reduceMotion),
      ),
      variant: variant,
      byContainer: !_traits.reduceMotion,
      matches: asked?.matches ?? true,
      cutsUnmatchedInserts: asked?.cutsUnmatchedInserts ?? false,
      wait: wait,
    );
  }

  // Each union's body over its members' boxes, as they are laid out now.
  // Where islands joined or left it, a union whose body stood before moves
  // to its new bounds on the change's springs and swells as their partner
  // (islands passport, split and merge): an island split off grows out of
  // it and pushes it, an island merged into it shrinks its own glass into
  // it, and an island that left the container or came into the union
  // leaves nothing of its own. Otherwise the body follows the layout.
  void _resolveUnions(_RenderIslandHost host) {
    if (_unions.isEmpty) return;
    final inverse = Matrix4.tryInvert(host.getTransformTo(null));
    if (inverse == null) return;
    Rect local(Rect global) => MatrixUtils.transformRect(inverse, global);
    final now = _clock.now;
    final wasInUnion = {for (final slot in _unions.values) ...slot.shown.keys};
    final appearance = GlassIslandAppearance.standard.under(_traits);
    for (final slot in _unions.values) {
      final shown = <_GlassIslandState, Rect>{
        for (final member in slot.members)
          if (_islands.contains(member))
            if (member._restRect() case final rect?) member: local(rect),
      };
      final previous = slot.shown;
      slot.shown = shown;
      if (shown.isEmpty) {
        slot.frame.value = const GlassFrame(rect: Rect.zero, opacity: 0);
        continue;
      }
      final first = shown.keys.first;
      if (first.widget.glass != slot.glass) {
        slot.glass = first.widget.glass;
        _rebuildSlots();
      }
      final bounds = shown.values.reduce(
        (bounds, rect) => bounds.expandToInclude(rect),
      );
      final before = slot.motion.boundsAt(now);
      final joined = [
        for (final member in shown.keys)
          if (!previous.containsKey(member)) member,
      ];
      final left = [
        for (final member in previous.keys)
          if (!shown.containsKey(member)) member,
      ];
      final change = before == null || (joined.isEmpty && left.isEmpty)
          ? null
          : _change();
      final springs = change?.springs;
      slot.motion.follow(
        now,
        bounds,
        springs: springs,
        delay: change?.wait ?? 0,
      );
      if (change != null && springs != null && before != null) {
        final split = [
          for (final island in left)
            if (_islands.contains(island) && island._union == null) island,
        ];
        for (final island in split) {
          _splitOff(island, before, springs, change, appearance);
        }
        for (final island in joined) {
          if (!wasInUnion.contains(island)) {
            _mergeInto(island, bounds, springs, change, appearance);
          }
        }
        if (change.byContainer) {
          final tuning = change.variant.partner;
          slot.motion.react(
            now,
            box: before.size,
            anchor: GlassIslandLaw.pulseAnchor(before, [
              for (final island in joined) shown[island]!.center,
              for (final island in left) previous[island]!.center,
            ]),
            kick: GlassIslandLaw.kickOf(before, [
              for (final island in split) previous[island]!.center,
            ], tuning.kickFactor),
            tuning: tuning,
            delay: change.wait,
          );
        }
      }
      slot.frame.value = slot.motion.frameAt(now, first.widget.shape);
    }
  }

  // [island] left the union whose body stood at [union], in the container's
  // coordinates, and stays in the container: its glass grows out of the
  // union as one coming in grows out of its partner, holding its
  // appearance for the stagger under the container's own animation.
  void _splitOff(
    _GlassIslandState island,
    Rect union,
    RectSprings springs,
    _FrameChange change,
    GlassIslandAppearance appearance,
  ) {
    final host = _host;
    final box = island.context.findRenderObject();
    if (host == null || box is! RenderBox || !box.hasSize) return;
    final rest = island._rectIn(host);
    if (rest == null) return;
    final start = appearance.grownFrom(rest, union);
    final now = _clock.now;
    island._motion
      ..size = box.size
      ..growFrom(
        now,
        start.shift(-rest.topLeft),
        springs,
        delay: change.wait,
      );
    if (appearance.fadesMatches) {
      final hold = change.byContainer
          ? change.variant.stagger(
              GlassIslandLaw.matchOffset(rest, union),
              host.size,
            )
          : 0.0;
      island._motion.fadeIn(now, springs.center, delay: change.wait + hold);
    }
  }

  // [island] stood on its own in the last frame and joined a union whose
  // body now spans [union]: its own glass shrinks into the union, in its
  // leave slot, while its content stays with it.
  void _mergeInto(
    _GlassIslandState island,
    Rect union,
    RectSprings springs,
    _FrameChange change,
    GlassIslandAppearance appearance,
  ) {
    final slot = island._slot;
    final was = _before[island];
    if (slot == null || was == null) return;
    final now = _clock.now;
    slot
      ..identity = null
      ..startedAt = now
      ..showContent(null)
      ..motion.leave(
        now,
        from: was,
        plan: GlassIslandMatches(appearance.grownFrom(was, union)),
        shape: island.widget.shape,
        springs: springs,
        appearance: appearance,
        tint: island._tint,
        delay: change.wait,
      );
  }

  void _restyle(_LeaveSlot slot, Glass glass) {
    if (slot.glass == glass) return;
    slot.glass = glass;
    _rebuildSlots();
  }

  // An island has gone for good: its slot goes once nothing leaves in it.
  void _release(_LeaveSlot slot) {
    slot.retired = true;
    _dropRetired();
  }

  // A slot whose body has come to rest lets its content go, and the slot of
  // an island that has gone goes.
  void _settle() {
    final now = _clock.now;
    for (final slot in _slots) {
      slot.motion.hideAtRest(now);
      if (!slot.motion.isActive) slot.showContent(null);
    }
    _dropRetired();
  }

  void _dropRetired() {
    final before = _slots.length;
    _slots.removeWhere((slot) => slot.retired && !slot.motion.isActive);
    if (_slots.length != before) _rebuildSlots();
  }

  @override
  void dispose() {
    for (final slot in _slots) {
      slot.showContent(null);
    }
    super.dispose();
  }

  void _rebuildSlots() {
    if (_rebuildScheduled) return;
    _rebuildScheduled = true;
    // After the frame: an island joins in a build after its container's,
    // and its slot, built in the next build, draws nothing until the island
    // leaves, which a build that removes it runs after its container's.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _rebuildScheduled = false;
      if (mounted) setState(() {});
    }, debugLabel: 'GlassContainer.slots');
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  // Islands whose tint changed alone in this frame, which mix to it on the
  // change's spring in the frame's resolve phase.
  final _retints = <_GlassIslandState>{};

  void _retint(_GlassIslandState island) {
    _retints.add(island);
    _host?.scheduleResolve();
  }

  // In the frame's resolve phase: each tint that changed alone mixes on the
  // change's spring, the container's where the change has none.
  void _resolveTints() {
    if (_retints.isEmpty) return;
    final change = _change();
    final now = _clock.now;
    for (final island in _retints) {
      if (!island.mounted) continue;
      island._motion.tintTo(
        now,
        island._tint,
        spring: change.springs?.center,
        delay: change.wait,
      );
    }
    _retints.clear();
  }

  // The slot whose body still leaves as [identity] from an earlier change,
  // if any: one that left in this change leaves beside the island.
  _LeaveSlot? _leavingAs((MotionNamespace, Object) identity) {
    final now = _clock.now;
    for (final slot in _slots) {
      if (slot.identity == identity &&
          slot.startedAt < now &&
          slot.motion.isActive) {
        return slot;
      }
    }
    return null;
  }

  void _depart(_Departure departure) {
    _departures.add(departure);
    if (departure.springs != null) {
      _gone[departure.identity] = departure.presented.rect;
    }
    _host?.scheduleResolve();
  }

  // A participant elsewhere, such as a bar's capsule, took the identity of
  // an island that left in this frame: the glass flies there, so the
  // container draws none of it leaving, whichever of the two resolved first.
  // A body of the same identity from an earlier frame keeps leaving.
  void _taken((MotionNamespace, Object) identity) {
    _departures.removeWhere((departure) => departure.identity == identity);
    _gone.remove(identity);
    for (final slot in _slots) {
      if (slot.identity == identity && slot.startedAt == _clock.now) {
        slot.motion.stop();
      }
    }
  }

  // In the frame's resolve phase: an island that left with no island of
  // the container taking its identity leaves as the law says, in its slot.
  void _resolve(_RenderIslandHost host) {
    if (_departures.isEmpty) return;
    final departures = List.of(_departures);
    _departures.clear();
    final inverse = Matrix4.tryInvert(host.getTransformTo(null));
    if (!_settled || inverse == null) return;
    Rect local(Rect global) => MatrixUtils.transformRect(inverse, global);
    final now = _clock.now;
    final change = _change();
    bool reused(_Departure departure) =>
        _islands.any((island) => island._identity == departure.identity);
    bool inUnion(_Departure departure) =>
        departure.union?.members.any(_islands.contains) ?? false;
    final leaving = [
      for (final departure in departures)
        if (departure.springs != null &&
            !reused(departure) &&
            !inUnion(departure))
          departure,
    ];
    final survivors = <Rect, Object>{
      for (final island in _islands)
        if (_drawingUnion(island) == null)
          if (island._restRect() case final rect?) rect: island,
    };
    for (final slot in _unions.values) {
      if (slot.shown.isEmpty) continue;
      final bounds = _boundsOf([
        for (final member in slot.members)
          if (_islands.contains(member)) ?member._restRect(),
      ]);
      if (bounds != null) survivors[bounds] = slot;
    }
    for (final departure in departures) {
      final springs = departure.springs;
      if (springs == null) continue;
      if (inUnion(departure)) continue;
      final plan = GlassIslandLaw.removal(
        departure.presented.rect,
        transition: change.transitionOf(departure.transition),
        hasId: departure.hasId,
        others: survivors.keys,
        leaving: [
          for (final other in leaving)
            if (!identical(other, departure)) other.presented.rect,
        ],
        spacing: widget.spacing ?? 0,
        animates: true,
        traits: _traits,
        reused: reused(departure),
      );
      if (plan is GlassIslandStays || plan is GlassIslandCut) continue;
      if (plan case GlassIslandMatches(:final partner?)
          when change.byContainer) {
        if (survivors[partner] case final owner?) {
          _matched(
            _Match(
              owner,
              partner,
              departure.presented.rect.center,
              inserted: false,
            ),
          );
        }
      }
      final from = departure.rest ?? local(departure.presented.rect);
      final image = departure.content();
      departure.slot
        ..identity = departure.identity
        ..startedAt = now
        ..showContent(image == null ? null : _LeavingContent(image, from))
        ..motion.leave(
          now,
          from: from,
          plan: switch (plan) {
            GlassIslandMatches(:final partnerEnd) => GlassIslandMatches(
              local(partnerEnd),
            ),
            _ => plan,
          },
          shape: departure.shape,
          springs: springs,
          appearance: GlassIslandAppearance.standard.under(_traits),
          tint: departure.tint,
          momentum: departure.momentum,
          delay: change.wait,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    _traits = MotionTraitsOverride.of(context);
    // The members draw their content alone from this build on, the body
    // under them: both in this frame.
    for (final slot in _unions.values) {
      slot.built.value = true;
    }
    final spacing = widget.spacing;
    return GlassGroup(
      merge: spacing == null
          ? const GlassMerge.none()
          : GlassMerge.spacing(spacing),
      child: MotionNamespaceScope(
        namespace: _namespace,
        child: _ContainerScope(
          state: this,
          variant: widget.variant,
          child: _IslandHost(
            state: this,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                if (_unions.isNotEmpty)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Stack(
                        clipBehavior: Clip.none,
                        fit: StackFit.expand,
                        children: [
                          for (final slot in _unions.values)
                            MotionScope(
                              key: ObjectKey(slot),
                              motion: slot.motion,
                              child: GlassSurface.written(
                                frame: slot.frame,
                                glass: slot.glass,
                                child: const SizedBox.expand(),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                widget.child,
                Positioned.fill(
                  child: IgnorePointer(
                    child: Stack(
                      clipBehavior: Clip.none,
                      fit: StackFit.expand,
                      children: [
                        for (final slot in _slots)
                          GlassSurface.live(
                            key: ObjectKey(slot),
                            frame: slot.frame,
                            glass: slot.glass,
                            child: _LeavingContentImage(slot.content),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ContainerScope extends InheritedWidget {
  const _ContainerScope({
    required this.state,
    required this.variant,
    required super.child,
  });

  final _GlassContainerState state;

  // The islands fly their identities on its match policy.
  final GlassContainerVariant variant;

  @override
  bool updateShouldNotify(_ContainerScope oldWidget) =>
      !identical(state, oldWidget.state) || variant != oldWidget.variant;
}

class _IslandHost extends SingleChildRenderObjectWidget {
  const _IslandHost({required this.state, required super.child});

  final _GlassContainerState state;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderIslandHost(state);
}

class _RenderIslandHost extends RenderProxyBox with MotionResolveHost {
  _RenderIslandHost(this._state);

  final _GlassContainerState _state;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _state._host = this;
  }

  @override
  void detach() {
    if (identical(_state._host, this)) _state._host = null;
    super.detach();
  }

  @override
  bool get resolvesEveryFrame =>
      _state._unions.isNotEmpty ||
      _state._slots.any((slot) => slot.motion.isActive);

  @override
  void resolve() {
    final matches = _state._takeMatches();
    _state
      .._resolve(this)
      .._resolveUnions(this)
      .._resolveTints()
      .._react(matches)
      .._settle();
  }
}

/// Paints a leaving island's content where it drew.
class _LeavingContentImage extends LeafRenderObjectWidget {
  const _LeavingContentImage(this.content);

  final ValueListenable<_LeavingContent?> content;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderLeavingContent(content);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLeavingContent renderObject,
  ) {
    renderObject.content = content;
  }
}

class _RenderLeavingContent extends RenderBox {
  _RenderLeavingContent(this._content);

  ValueListenable<_LeavingContent?> _content;
  ValueListenable<_LeavingContent?> get content => _content;
  set content(ValueListenable<_LeavingContent?> value) {
    if (identical(value, _content)) return;
    if (attached) {
      _content.removeListener(markNeedsPaint);
      value.addListener(markNeedsPaint);
    }
    _content = value;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _content.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _content.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void paint(PaintingContext context, Offset offset) {
    final content = _content.value;
    if (content == null) return;
    final image = content.image;
    paintImage(
      canvas: context.canvas,
      rect: content.rect.shift(offset),
      image: image,
      fit: BoxFit.fill,
    );
  }
}

/// A glass body with an identity: in a [GlassContainer] it fuses with its
/// neighbours, and when it comes, goes or takes the identity from another
/// island its glass morphs instead of cutting.
///
/// UIKit: a `UIVisualEffectView` with a `UIGlassEffect` in a
/// `UIGlassContainerEffect`. SwiftUI: `glassEffect(_:in:)` with
/// `glassEffectID(_:in:)` and `glassEffectTransition(_:)`.
///
/// When an island with the same [id] leaves in the build this one comes
/// in, the glass flies from where that one was to here, shape and size
/// included, and the content of each stays at its own place; an island
/// that comes or goes alone follows [transition]. The content is clipped
/// to the glass, so it shows as the glass reaches it.
///
/// An [interactive] island lifts under a touch as
/// `GlassSurface.interactive` does, in place, through a flight and while it
/// materializes.
///
/// Fidelity. The glass keeps this island's [shape] through a flight, its
/// corners following the size rather than turning from the other island's.
class GlassIsland extends StatefulWidget {
  /// Draws [child] on a glass island.
  const GlassIsland({
    required this.child,
    this.id,
    this.namespace,
    this.union,
    this.shape = LiquidRoundedSuperellipse.capsule,
    this.glass = const Glass.regular(),
    this.transition = GlassIslandTransition.matched,
    this.interactive = false,
    super.key,
  });

  /// The identity the island morphs by, equal by `==`, or null for none.
  final Object? id;

  /// The space of [id], or null for the container's.
  final MotionNamespace? namespace;

  /// The union the island joins, equal by `==` in [namespace], or null for
  /// none: the islands of one union in a container draw one glass body
  /// over their bounding box ([GlassIslandLaw.unionRect]), however far
  /// apart, in the shape, corner curve and glass of the union's first
  /// island, and each draws only its content. The first island is the
  /// earliest to join; a clear and a regular island are never one union.
  ///
  /// SwiftUI: `glassEffectUnion(id:namespace:)`.
  final Object? union;

  /// The outline of the glass.
  final LiquidShape shape;

  /// The glass it is made of.
  final Glass glass;

  /// How the island comes and goes when no island hands it its identity.
  final GlassIslandTransition transition;

  /// Whether a touch lifts the glass: it grows, stretches and leans after a
  /// finger and glows under it, and the content takes the touch.
  ///
  /// SwiftUI: `.glassEffect(.regular.interactive())`.
  final bool interactive;

  /// The content drawn over the glass.
  final Widget child;

  @override
  State<GlassIsland> createState() => _GlassIslandState();
}

class _GlassIslandState extends State<GlassIsland> {
  late final MotionClock _clock = MotionClockScope.of(context);
  late final _motion = GlassIslandMotion(widget.shape, clock: _clock);
  late final MotionSelection<GlassFrame> _frame = _motion.select(
    (motion) => motion.frame,
  );
  // The blur over the content while the island pulses for a neighbour that
  // grows out of it or shrinks into it, and the frame it draws with.
  late final _pulse = GlassIslandPulseBlur(clock: _clock);
  late final MotionSelection<double> _pulseBlur = _pulse.select(
    (pulse) => pulse.blur,
  );
  late final MotionSelection<GlassFrame> _drawn = MotionSelection(() {
    final frame = _frame.value;
    final blur = _pulseBlur.value;
    return blur > 0 ? frame.copyWith(contentBlur: blur) : frame;
  }, clock: _clock);
  late final _follow = [FollowInteraction(_motion.press)];
  _GlassContainerState? _container;
  _LeaveSlot? _slot;
  late (MotionNamespace, Object) _identity;
  _UnionKey? _union;

  // Glass of one kind joins a union: a clear island and a regular one under
  // one union id are two unions.
  _UnionKey? _unionNow() => switch (widget.union) {
    final union? => (
      widget.namespace ?? MotionNamespaceScope.of(context),
      union,
      widget.glass.isClear,
    ),
    null => null,
  };
  final _content = _ContentHandle();
  double _pixelRatio = 1;
  // The glass's tint as last built, resolved, and whether a change of it
  // mixes, until the build that takes it.
  Color? _tint;
  bool _tintMixes = false;

  (MotionNamespace, Object) _identityNow() =>
      (widget.namespace ?? MotionNamespaceScope.of(context), widget.id ?? this);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final container = context
        .dependOnInheritedWidgetOfExactType<_ContainerScope>()
        ?.state;
    if (!identical(container, _container)) {
      _leaveContainer();
      _container = container;
      _slot = container?._join(this);
      _union = null;
    }
    _identity = _identityNow();
    _reunite();
  }

  void _reunite() {
    final next = _unionNow();
    _container?._unite(this, next, from: _union);
    _union = next;
    _hearUnion(next == null ? null : _container?._unions[next]);
  }

  // The union whose body this island waits for, to draw its content alone
  // once its container draws the body.
  _UnionSlot? _unionSlot;

  void _hearUnion(_UnionSlot? slot) {
    if (identical(slot, _unionSlot)) return;
    _unionSlot?.built.removeListener(_unionBuilt);
    _unionSlot = slot?..built.addListener(_unionBuilt);
  }

  void _unionBuilt() => setState(() {});

  @override
  void didUpdateWidget(GlassIsland oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A tint that changes with the glass turning clear or regular snaps;
    // alone it mixes on the change's spring, which the container reads.
    _tintMixes =
        oldWidget.glass.tint != widget.glass.tint &&
        oldWidget.glass.isClear == widget.glass.isClear;
    _motion.shape = widget.shape;
    _identity = _identityNow();
    _reunite();
    if (_slot case final slot?) _container?._restyle(slot, widget.glass);
  }

  // An island taken out of the tree leaves its container's islands in that
  // build, not when it is disposed after the frame; one moved with a global
  // key comes back in the same build.
  @override
  void deactivate() {
    _container?._islands.remove(this);
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _container?._islands.add(this);
  }

  @override
  void dispose() {
    _leaveContainer();
    super.dispose();
  }

  void _leaveContainer() {
    final container = _container;
    if (container == null) return;
    container._islands.remove(this);
    container._unite(this, null, from: _union);
    _union = null;
    _hearUnion(null);
    if (_slot case final slot?) container._release(slot);
    _slot = null;
  }

  Rect? _restRect() => _rectIn(null);

  // Where the island's box is laid out in [ancestor]'s coordinates, the
  // screen's when null.
  Rect? _rectIn(RenderObject? ancestor) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return MatrixUtils.transformRect(
      box.getTransformTo(ancestor),
      Offset.zero & box.size,
    );
  }

  SourceGeometry? _appear(SourceGeometry rest, RectSprings? springs) {
    _motion.size = (context.findRenderObject()! as RenderBox).size;
    final container = _container;
    if (container == null || !container._settled || springs == null) {
      return null;
    }
    // An island coming into a union drawn already has no glass of its own:
    // the union's body moves to take it in.
    if (_unionSlot?.shown.isNotEmpty ?? false) return null;
    final traits = container._traits;
    final appearance = GlassIslandAppearance.standard.under(traits);
    final partners = container._partnersOf(this);
    final host = container._host;
    final change = container._change();
    final plan = GlassIslandLaw.insertion(
      rest.rect,
      transition: change.transitionOf(widget.transition),
      hasId: widget.id != null,
      others: partners.sources,
      joining: partners.joining,
      changing: partners.gone,
      spacing: container.widget.spacing ?? 0,
      animates: true,
      traits: traits,
      staggers: change.byContainer,
      container: host != null && host.hasSize ? host.size : Size.zero,
      variant: change.variant,
    );
    final now = _clock.now;
    // The body of this identity still leaving: a match shrinking into a
    // neighbour turns back from where it stands, with no hold; a
    // materialize does not turn back, its body dropped as this one starts
    // over (islands passport, interruption).
    final ghost = container._leavingAs(_identity);
    final back = ghost?.motion.momentumAt(now);
    final ghostRect = ghost?.motion.rectAt(now);
    ghost?.motion.stop();
    switch (plan) {
      case GlassIslandStays() || GlassIslandCut():
        return null;
      case GlassIslandMaterializes():
        if (change.cutsUnmatchedInserts) return null;
        _motion.materialize(
          now,
          springs.center,
          appearance: appearance,
          delay: change.wait,
        );
        return null;
      case GlassIslandMatches(:final partnerEnd, :final delay, :final partner):
        if (partners.owners[partner] case final owner?
            when change.byContainer) {
          container._matched(
            _Match(owner, partner!, rest.rect.center, inserted: true),
          );
        }
        final toGlobal = host?.getTransformTo(null);
        if (back != null && ghostRect != null && toGlobal != null) {
          _motion.fadeInFrom(now, springs.center, back, delay: change.wait);
          return SourceGeometry(
            rect: MatrixUtils.transformRect(toGlobal, ghostRect),
            borderRadius: rest.borderRadius,
          );
        }
        if (appearance.fadesMatches) {
          _motion.fadeIn(now, springs.center, delay: change.wait + delay);
        }
        return SourceGeometry(
          rect: partnerEnd,
          borderRadius: rest.borderRadius,
        );
    }
  }

  // An identity flies to this island on its container's animation, as the
  // frame's change asks it.
  RectSprings? _flightSprings() => _container?._change().springs;

  void _presented(SourceGeometry? local) => _motion.place(local?.rect);

  void _departed(SourceGeometry presented, RectSprings? springs) {
    final slot = _slot;
    if (slot == null) return;
    final now = _clock.now;
    final holds = _motion.holdsAt(now);
    _container?._depart(
      _Departure(
        slot: slot,
        identity: _identity,
        presented: presented,
        springs: springs,
        transition: widget.transition,
        shape: widget.shape,
        hasId: widget.id != null,
        content: _snapshot,
        tint: _tint,
        union: _unionSlot,
        rest: holds ? _container?._before[this] : null,
        momentum: _motion.momentumAt(now),
      ),
    );
  }

  ui.Image? _snapshot() => _content.box?.snapshot(_pixelRatio);

  // Heard in the resolve phase, after the island's state may have gone.
  void _taken() => _container?._taken(_identity);

  @override
  Widget build(BuildContext context) {
    _pixelRatio = GlassTraits.of(context).viewPixelRatio;
    final tint = widget.glass.tint;
    _tint = tint is GlassDynamicColor ? tint.resolveFrom(context) : tint;
    final container = _container;
    if (_tintMixes && container != null) {
      container._retint(this);
    } else {
      _motion.tintTo(_clock.now, _tint);
    }
    _tintMixes = false;
    final content = _IslandContent(handle: _content, child: widget.child);
    // A member of a union draws its content only once its container draws
    // the union's body.
    final surface = _unionSlot?.built.value ?? false
        ? content
        : GlassSurface.live(frame: _drawn, glass: widget.glass, child: content);
    return Matched(
      id: _identity.$2,
      namespace: _identity.$1,
      policy: (container?.widget.variant ?? GlassContainerVariant.standard)
          .matchPolicy,
      flightSprings: container == null ? null : _flightSprings,
      onAppear: _appear,
      onPresented: _presented,
      onDeparted: _departed,
      onTaken: _taken,
      child: widget.interactive
          ? MotionScope(
              motion: _motion,
              child: InputRegion(interactions: _follow, child: surface),
            )
          : surface,
    );
  }
}

/// An island's content, drawn in a layer of its own so the island can keep
/// an image of it as it leaves.
class _IslandContent extends SingleChildRenderObjectWidget {
  const _IslandContent({required this.handle, required super.child});

  final _ContentHandle handle;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      handle.box = _RenderIslandContent();
}

// Holds the island's content box past the build it left the tree in.
final class _ContentHandle {
  _RenderIslandContent? box;
}

class _RenderIslandContent extends RenderProxyBox {
  @override
  bool get isRepaintBoundary => true;

  // The layer of its last paint, which outlives the island until the
  // frame it left in ends.
  ui.Image? snapshot(double pixelRatio) {
    final drawn = layer;
    if (drawn is! OffsetLayer || !hasSize || size.isEmpty) return null;
    return drawn.toImageSync(Offset.zero & size, pixelRatio: pixelRatio);
  }
}
