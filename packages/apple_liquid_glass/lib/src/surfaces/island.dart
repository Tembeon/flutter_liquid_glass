import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis/input.dart';
import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/kinesis/widgets.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:apple_liquid_glass/src/surfaces/group.dart';
import 'package:apple_liquid_glass/src/surfaces/surface.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/painting.dart';

/// How a [GlassIsland] comes and goes when no island hands it its
/// identity.
///
/// SwiftUI: `GlassEffectTransition`.
enum GlassIslandTransition {
  /// Grows out of the nearest island within its container's spacing, from
  /// a fifth of its size at that island's center, and shrinks back into
  /// one as it leaves, as iOS morphs glass by its id; an island with no id
  /// or no neighbour that near materializes instead.
  matched,

  /// Fades in with its glass and content while it settles from up to 16
  /// points larger on each side, and fades out growing as it leaves.
  materialize,

  /// Appears and leaves at once.
  identity,
}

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
/// ones come and go by their transition.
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
/// ```
///
/// Fidelity. A leaving island's glass is drawn as regular glass with its
/// tint, so a clear island leaves as regular glass; two islands leaving in
/// one frame shrink one into its neighbour and cut the other. The blur of
/// iOS's materialize is not drawn.
class GlassContainer extends StatefulWidget {
  /// Groups the islands in [child].
  const GlassContainer({required this.child, this.spacing, super.key});

  /// How close islands come before they fuse and how far an island looks
  /// for a neighbour to grow out of, in points; null fuses none and grows
  /// an island only out of one it touches.
  final double? spacing;

  /// The subtree holding the islands.
  final Widget child;

  @override
  State<GlassContainer> createState() => _GlassContainerState();
}

/// An island leaving while it owned its identity, as its container sees it
/// until the frame's resolve phase decides what to draw.
final class _Departure {
  const _Departure({
    required this.identity,
    required this.presented,
    required this.springs,
    required this.transition,
    required this.shape,
    required this.tint,
    required this.hasId,
  });

  final (MotionNamespace, Object) identity;
  final SourceGeometry presented;
  final RectSprings? springs;
  final GlassIslandTransition transition;
  final LiquidShape shape;
  final Color? tint;
  final bool hasId;
}

class _GlassContainerState extends State<GlassContainer> {
  final _namespace = MotionNamespace(debugLabel: 'GlassContainer');
  final _islands = <_GlassIslandState>{};
  final _departures = <_Departure>[];
  late final MotionClock _clock = MotionClockScope.of(context);
  late final _leaving = GlassIslandLeaveMotion(clock: _clock);
  late final MotionSelection<GlassFrame> _leavingFrame = _leaving.select(
    (motion) => motion.frame,
  );
  _RenderIslandHost? _host;
  bool _settled = false;

  @override
  void initState() {
    super.initState();
    // After the frame: islands of the container's first frame stand in
    // place, a flag reset.
    SchedulerBinding.instance.addPostFrameCallback(
      (_) => _settled = true,
      debugLabel: 'GlassContainer.settled',
    );
  }

  Rect? _partnerOf(_GlassIslandState? self, Rect global) {
    final reach = widget.spacing ?? 0;
    Rect? best;
    var nearest = double.infinity;
    for (final island in _islands) {
      if (identical(island, self)) continue;
      final other = island._restRect();
      if (other == null) continue;
      final dx = math.max(
        0,
        math.max(other.left - global.right, global.left - other.right),
      );
      final dy = math.max(
        0,
        math.max(other.top - global.bottom, global.top - other.bottom),
      );
      final gap = math.sqrt(dx * dx + dy * dy);
      if (gap <= reach + 1e-6 && gap < nearest) {
        nearest = gap;
        best = other;
      }
    }
    return best;
  }

  void _depart(_Departure departure) {
    _departures.add(departure);
    _host?.scheduleResolve();
  }

  // The identity whose glass the container started drawing leaving, and
  // the time of that frame.
  (MotionNamespace, Object)? _ghost;
  double _ghostAt = double.nan;

  // A participant elsewhere, such as a bar's capsule, took the identity of
  // an island that left in this frame: the glass flies there, so the
  // container draws none of it leaving, whichever of the two resolved first.
  // A ghost of the same identity from an earlier frame keeps leaving.
  void _taken((MotionNamespace, Object) identity) {
    _departures.removeWhere((departure) => departure.identity == identity);
    if (_ghost != identity || _ghostAt != _clock.now) return;
    _ghost = null;
    _leaving.stop();
  }

  // In the frame's resolve phase: an island that left with no island of
  // the container taking its identity shrinks into its neighbour, or
  // fades, drawn by the container.
  void _resolve(_RenderIslandHost host) {
    if (_departures.isEmpty) return;
    final departures = List.of(_departures);
    _departures.clear();
    for (final departure in departures) {
      if (_islands.any((island) => island._identity == departure.identity)) {
        continue;
      }
      final springs = departure.springs;
      if (!_settled ||
          springs == null ||
          departure.transition == GlassIslandTransition.identity ||
          _leaving.isActive) {
        continue;
      }
      final inverse = Matrix4.tryInvert(host.getTransformTo(null));
      if (inverse == null) continue;
      Rect local(Rect global) => MatrixUtils.transformRect(inverse, global);
      final from = local(departure.presented.rect);
      final partner =
          departure.transition == GlassIslandTransition.matched &&
              departure.hasId
          ? _partnerOf(null, departure.presented.rect)
          : null;
      _ghost = departure.identity;
      _ghostAt = _clock.now;
      _leaving.leave(
        _clock.now,
        from: from,
        into: partner == null
            ? null
            : GlassIslandMorph.grownFrom(from, local(partner)),
        shape: departure.shape,
        tint: departure.tint,
        springs: springs,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final spacing = widget.spacing;
    return GlassGroup(
      merge: spacing == null
          ? const GlassMerge.none()
          : GlassMerge.spacing(spacing),
      child: MotionNamespaceScope(
        namespace: _namespace,
        child: _ContainerScope(
          state: this,
          child: _IslandHost(
            state: this,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                widget.child,
                Positioned.fill(
                  child: IgnorePointer(
                    child: GlassSurface.live(
                      frame: _leavingFrame,
                      child: const SizedBox.expand(),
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
  const _ContainerScope({required this.state, required super.child});

  final _GlassContainerState state;

  @override
  bool updateShouldNotify(_ContainerScope oldWidget) =>
      !identical(state, oldWidget.state);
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
  bool get resolvesEveryFrame => _state._leaving.isActive;

  @override
  void resolve() {
    _state._resolve(this);
    _state._leaving.hideAtRest(_state._clock.now);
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
  late final _follow = [FollowInteraction(_motion.press)];
  _GlassContainerState? _container;
  late (MotionNamespace, Object) _identity;

  (MotionNamespace, Object) _identityNow() =>
      (widget.namespace ?? MotionNamespaceScope.of(context), widget.id ?? this);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final container = context
        .dependOnInheritedWidgetOfExactType<_ContainerScope>()
        ?.state;
    if (!identical(container, _container)) {
      _container?._islands.remove(this);
      _container = container?.._islands.add(this);
    }
    _identity = _identityNow();
  }

  @override
  void didUpdateWidget(GlassIsland oldWidget) {
    super.didUpdateWidget(oldWidget);
    _motion.shape = widget.shape;
    _identity = _identityNow();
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

  Rect? _restRect() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
  }

  SourceGeometry? _appear(SourceGeometry rest, RectSprings? springs) {
    _motion.size = (context.findRenderObject()! as RenderBox).size;
    final container = _container;
    if (container == null ||
        !container._settled ||
        springs == null ||
        widget.transition == GlassIslandTransition.identity) {
      return null;
    }
    if (widget.transition == GlassIslandTransition.matched &&
        widget.id != null) {
      final partner = container._partnerOf(this, rest.rect);
      if (partner != null) {
        return SourceGeometry(
          rect: GlassIslandMorph.grownFrom(rest.rect, partner),
          borderRadius: rest.borderRadius,
        );
      }
    }
    _motion.materialize(_clock.now, springs.center);
    return null;
  }

  void _presented(SourceGeometry? local) => _motion.place(local?.rect);

  void _departed(SourceGeometry presented, RectSprings? springs) {
    _container?._depart(
      _Departure(
        identity: _identity,
        presented: presented,
        springs: springs,
        transition: widget.transition,
        shape: widget.shape,
        tint: widget.glass.tint,
        hasId: widget.id != null,
      ),
    );
  }

  // Heard in the resolve phase, after the island's state may have gone.
  void _taken() => _container?._taken(_identity);

  @override
  Widget build(BuildContext context) {
    final surface = GlassSurface.live(
      frame: _frame,
      glass: widget.glass,
      child: widget.child,
    );
    return Matched(
      id: _identity.$2,
      namespace: _identity.$1,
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
