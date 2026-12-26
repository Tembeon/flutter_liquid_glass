import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion/animation/value_motion.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drawn.dart';
import 'package:apple_liquid_glass/src/motion/widgets/follow.dart';
import 'package:apple_liquid_glass/src/motion/widgets/resolve.dart';
import 'package:apple_liquid_glass/src/motion/widgets/scope.dart';
import 'package:apple_liquid_glass/src/motion/widgets/transition.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/motion/animation.dart'
    show MotionAnimation, MotionPose;

/// Draws [child] in the [pose] the build gives it, and moves it there
/// whenever a build gives it another one.
///
/// SwiftUI: `offset`, `scaleEffect`, `rotationEffect`, `opacity` and `blur`
/// under `animation(_:value:)`. Flutter: `AnimatedScale`, `AnimatedSlide`,
/// `AnimatedRotation` and `AnimatedOpacity` in one, which keeps its speed
/// when the pose changes again on the way.
///
/// ```dart
/// MotionPosed(
///   pose: selected
///       ? const MotionPose(scale: 1.15, rotation: -0.1)
///       : MotionPose.identity,
///   animation: Spring.bouncy,
///   child: card,
/// )
/// ```
///
/// There is no value to keep: a plain `setState`, a stream or a parent that
/// builds it anew is enough. A change runs on the animation of the
/// `withAnimation` or `withSpring` it was made in, not at all inside
/// `withoutAnimation`, and on [animation] outside one, after [delay].
///
/// With a [from] the child enters: the first build draws it in [from], and it
/// moves to [pose] from there. A row that scrolls out of a lazy list and back
/// is built anew and enters again; for a list's rows give a `MotionLayout` or
/// a `SliverMotionList` a planner that has them appear
/// (`LayoutPlanner.appears`).
///
/// [onEnd] hears that the child came to rest, for one that leaves the tree once
/// it has faded out:
///
/// ```dart
/// child: _there
///     ? MotionPosed(
///         pose: _shown ? MotionPose.identity : const MotionPose(opacity: 0),
///         onEnd: () => setState(() => _there = _shown),
///         child: hint,
///       )
///     : null,
/// ```
///
/// Under Reduce Motion the child stands in the new pose at once and only its
/// opacity changes on the way, so a state the pose shows, such as a chevron
/// that points down, is never lost.
///
/// A frame of a change updates one composited layer: no build, layout or
/// repaint.
///
/// See also:
///
///  * `MotionTransition`, which draws poses and single values that you move
///    yourself, under a finger for one.
///  * `MotionContentTransition`, which changes one child for another.
///  * `MotionLayout`, for a child whose place in a layout changes.
class const MotionPosed({
  /// How [child] looks once it has come to rest.
  required final MotionPose pose,

  /// The look the child enters from, or null for one that is there from the
  /// start.
  final MotionPose? from,

  /// The [MotionAnimation] a change made outside a transaction runs on.
  final MotionAnimation animation = Spring.smooth,

  /// Seconds a change waits before it sets out, the entrance included.
  final double delay = 0,

  /// The point the child scales and turns about.
  final AlignmentGeometry alignment = Alignment.center,

  /// Where the child takes touches while it moves: by default where it is
  /// drawn.
  final MotionHitPolicy hitPolicy = MotionHitPolicy.drawn,

  /// When accessibility reads the child while it moves: by default once it
  /// rests.
  final MotionSemanticsPolicy semanticsPolicy = MotionSemanticsPolicy.atRest,

  /// Called each time [child] has come to rest in [pose], the entrance
  /// included, at the end of that frame.
  ///
  /// A change that another one takes over on the way has no end of its own.
  /// One that nothing moves on, as inside `withoutAnimation`, ends at once.
  final VoidCallback? onEnd,

  /// The widget below this widget in the tree.
  final Widget? child,
  super.key,
}) extends StatefulWidget {
  /// Draws [child] in [pose].
  this;

  @override
  State<MotionPosed> createState() => _MotionPosedState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<MotionPose>('pose', pose))
      ..add(DiagnosticsProperty<MotionPose>('from', from, defaultValue: null))
      ..add(DiagnosticsProperty<MotionAnimation>('animation', animation))
      ..add(DoubleProperty('delay', delay, defaultValue: 0.0))
      ..add(
        DiagnosticsProperty<AlignmentGeometry>(
          'alignment',
          alignment,
          defaultValue: Alignment.center,
        ),
      )
      ..add(
        EnumProperty<MotionHitPolicy>(
          'hitPolicy',
          hitPolicy,
          defaultValue: MotionHitPolicy.drawn,
        ),
      )
      ..add(
        EnumProperty<MotionSemanticsPolicy>(
          'semanticsPolicy',
          semanticsPolicy,
          defaultValue: MotionSemanticsPolicy.atRest,
        ),
      )
      ..add(ObjectFlagProperty<VoidCallback>.has('onEnd', onEnd));
  }
}

class _MotionPosedState() extends State<MotionPosed> {
  late final ValueMotion<MotionPose> _motion = ValueMotion(
    widget.from ?? widget.pose,
    clock: MotionClockScope.of(context),
  );

  @override
  Widget build(BuildContext context) => MotionScope(
    motion: _motion,
    child: _Pose(motion: _motion, look: widget),
  );
}

// Under the MotionScope, which has given the motion the preferences of its
// place by the time this moves it.
class const _Pose({
  required final ValueMotion<MotionPose> motion,
  required final MotionPosed look,
}) extends StatefulWidget {
  @override
  State<_Pose> createState() => _PoseState();
}

class _PoseState() extends State<_Pose> {
  // Hears the change under way for the look's onEnd, and nothing at rest.
  final MotionFollow _way = MotionFollow.widget(following: false)..attach();
  bool _awaited = false;

  @override
  void initState() {
    super.initState();
    if (widget.look.from != null) _move();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _way.following = followsMotion(context);
  }

  @override
  void didUpdateWidget(_Pose oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.look.pose != oldWidget.look.pose) {
      _move();
    } else if (oldWidget.look.onEnd == null && !_rests) {
      _awaitRest();
    }
  }

  @override
  void dispose() {
    _way.detach();
    super.dispose();
  }

  bool get _rests => widget.motion.value.settledAt(widget.motion.clock.now);

  void _awaitRest() {
    if (widget.look.onEnd == null) return;
    _awaited = true;
    _way.hear([(widget.motion.value, _checkRest)]);
    _checkRest();
  }

  void _checkRest() {
    if (!_rests) return;
    final scheduler = SchedulerBinding.instance;
    // After the frame: its build may yet send the child on.
    scheduler.addPostFrameCallback((_) => _tellRest());
    scheduler.ensureVisualUpdate();
  }

  void _tellRest() {
    if (!mounted || !_awaited || !_rests) return;
    _awaited = false;
    _way.hear(const []);
    tellApp(() => widget.look.onEnd?.call());
  }

  void _move() {
    final _Pose(:motion, :look) = widget;
    final t = motion.clock.now;
    if (motion.traits.reduceMotion) {
      motion.value.snap(
        t,
        look.pose.copyWith(opacity: motion.value.value.opacity),
      );
    }
    motion.value.animate(
      t,
      look.pose,
      animation: MotionTransaction.layoutAnimation ?? look.animation,
      delay: look.delay + MotionTransaction.layoutWait(motion.clock),
    );
    _awaitRest();
  }

  @override
  Widget build(BuildContext context) {
    final look = widget.look;
    return TransactionReader(
      child: MotionTransition(
        pose: widget.motion.value,
        alignment: look.alignment,
        hitPolicy: look.hitPolicy,
        semanticsPolicy: look.semanticsPolicy,
        child: look.child,
      ),
    );
  }
}
