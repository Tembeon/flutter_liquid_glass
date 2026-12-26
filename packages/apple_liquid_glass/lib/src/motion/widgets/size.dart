import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion/animation/value_motion.dart';
import 'package:apple_liquid_glass/src/motion/widgets/follow.dart';
import 'package:apple_liquid_glass/src/motion/widgets/resolve.dart';
import 'package:apple_liquid_glass/src/motion/widgets/scope.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Lets its size travel to the size of [child] whenever that changes, so what
/// is laid out around it moves along rather than jumps.
///
/// SwiftUI: the frame of a view under `withAnimation`. Compose:
/// `animateContentSize`. Flutter: [AnimatedSize], which starts over from rest
/// when the size changes again on the way.
///
/// ```dart
/// MotionSize(
///   child: Column(children: [title, if (open) details]),
/// )
/// ```
///
/// [child] is laid out once, at its new size, and shows through a box that
/// grows or shrinks to it, clipped as [clipBehavior] says and held at
/// [alignment]. A change runs on the animation of the `withAnimation` or
/// `withSpring` it was made in, not at all inside `withoutAnimation`, and on
/// [animation] outside one, so a bare `setState` is enough. One that comes on
/// the way carries on from the size shown, at the speed it has.
///
/// A [child] whose size moves by itself, on a spring of its own or under a
/// finger, takes this widget along: from the third frame in a row in which
/// the child has another size, both have the same. What the app changes in the
/// middle of that still travels.
///
/// The size is there at once where nothing in the app changed it: in the
/// first layout, when the constraints change, as on a turned phone, and
/// under a muted `TickerMode`. Under Reduce Motion the size moves on the
/// animation's [MotionAnimation.reduced] one where it has it.
///
/// A frame of a change lays out this box and its parents and paints the
/// child again. It does not build, and does not lay the child out.
///
/// See also:
///
///  * `MotionLayout`, which slides the children of a layout; around one, this
///    moves what stands below it too.
///  * `MotionContentTransition`, whose size slides as it changes one child
///    for another.
///  * `MotionTransition.height`, for a size with a value of its own.
class const MotionSize({
  /// The [MotionAnimation] a change made outside a transaction runs on.
  final MotionAnimation animation = Spring.smooth,

  /// Where [child] is held while its size and this widget's differ: by
  /// default at the top, in the middle, so that a card opens downward.
  final AlignmentGeometry alignment = Alignment.topCenter,

  /// How what [child] draws outside this widget's size is clipped while the
  /// two sizes differ.
  final Clip clipBehavior = Clip.hardEdge,

  /// The widget whose size this one takes.
  final Widget? child,
  super.key,
}) extends StatefulWidget {
  /// Moves this widget's size to that of [child].
  this;

  @override
  State<MotionSize> createState() => _MotionSizeState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<MotionAnimation>('animation', animation))
      ..add(DiagnosticsProperty<AlignmentGeometry>('alignment', alignment))
      ..add(EnumProperty<Clip>('clipBehavior', clipBehavior));
  }
}

class _MotionSizeState() extends State<MotionSize> {
  late final ValueMotion<Size> _motion = ValueMotion(
    Size.zero,
    clock: MotionClockScope.of(context),
  );

  @override
  Widget build(BuildContext context) => MotionScope(
    motion: _motion,
    child: _SizeHost(
      motion: _motion,
      animation: widget.animation,
      alignment: widget.alignment,
      clipBehavior: widget.clipBehavior,
      child: widget.child,
    ),
  );
}

class const _SizeHost({
  required final ValueMotion<Size> motion,
  required final MotionAnimation animation,
  required final AlignmentGeometry alignment,
  required final Clip clipBehavior,
  super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderMotionSize createRenderObject(BuildContext context) =>
      _RenderMotionSize(
        motion: motion,
        animation: animation,
        clipBehavior: clipBehavior,
        alignment: alignment,
        textDirection: Directionality.maybeOf(context),
      )..following = followsMotion(context);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMotionSize renderObject,
  ) {
    renderObject
      ..animation = animation
      ..clipBehavior = clipBehavior
      ..alignment = alignment
      ..textDirection = Directionality.maybeOf(context)
      ..following = followsMotion(context);
  }
}

class _RenderMotionSize({
  required final ValueMotion<Size> motion,
  required var MotionAnimation animation,
  required var Clip _clipBehavior,
  required super.alignment,
  required super.textDirection,
}) extends RenderAligningShiftedBox
    with RenderMotionFollowMixin, MotionResolveHost {
  this {
    motionFollow.hear([(_size, markNeedsLayout)]);
  }

  MotionValue<Size> get _size => motion.value;

  // The constraints of the layout the target comes from, or null before the
  // first.
  BoxConstraints? _placedUnder;
  final LayerHandle<ClipRectLayer> _clip = LayerHandle();

  Clip get clipBehavior => _clipBehavior;
  set clipBehavior(Clip value) {
    if (value == _clipBehavior) return;
    _clipBehavior = value;
    markNeedsPaint();
  }

  Size get _childSize => child?.size ?? Size.zero;

  @override
  void performLayout() {
    child?.layout(constraints, parentUsesSize: true);
    if (_childSize != _size.target || _placedUnder != constraints) {
      scheduleResolve();
    }
    size = constraints.constrain(_shown);
    if (child != null) alignChild();
  }

  // Until the resolve phase has seen the first layout there is no size to
  // move from.
  Size get _shown => _placedUnder == null
      ? _childSize
      : Size(_atLeastZero(_size.value.width), _atLeastZero(_size.value.height));

  static double _atLeastZero(double extent) => extent < 0 ? 0 : extent;

  final _OwnMotion _own = _OwnMotion();

  // Whether the box stood as the child set off.
  bool _stood = false;

  @override
  bool get resolvesEveryFrame => _own.mayGoOn;

  @override
  void resolve() {
    final to = _childSize;
    final from = _size.target;
    final jumps = _placedUnder != constraints || !following;
    _placedUnder = constraints;
    final t = motion.clock.now;
    if (jumps) {
      _own.end();
      if (to == from) return;
      _size.snap(t, to);
      markNeedsLayout();
      return;
    }
    _own.startFrame(t);
    if (to == from) return;
    final step = Offset(to.width - from.width, to.height - from.height);
    final goesAlong = _own.takes(step.distance);
    if (_own.setsOut) _stood = _size.settledAt(t);
    if (goesAlong) {
      _own.isTold && _stood ? _size.snap(t, to) : _size.shift(from, to);
    } else {
      final animation = MotionTransaction.layoutAnimation ?? this.animation;
      // It is there in one frame, and asks for none before the next change.
      if (animation.isImmediate) _own.end();
      _size.animate(
        t,
        to,
        animation: animation,
        delay: MotionTransaction.layoutWait(motion.clock),
      );
    }
    markNeedsLayout();
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    if (_placedUnder == constraints) return constraints.constrain(_shown);
    return child?.getDryLayout(constraints) ?? constraints.smallest;
  }

  // On the way down too: what leaves the child is still drawn where it was.
  bool get _clips => _clipBehavior != Clip.none && _childSize != size;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_clips) {
      _clip.layer = null;
      super.paint(context, offset);
      return;
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      super.paint,
      clipBehavior: _clipBehavior,
      oldLayer: _clip.layer,
    );
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      _clips ? Offset.zero & size : null;

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<Size>('heading for', _size.target))
      ..add(EnumProperty<Clip>('clipBehavior', _clipBehavior));
  }
}

/// Tells a child whose size moves by itself, on a spring or under a finger,
/// from one the app gives another size.
///
/// The first takes a step in each frame, and none much faster than the ones
/// before it. Two steps in a row may still be two changes of the app.
class _OwnMotion() {
  static const _told = 3;
  static const _faster = 3;

  double _time = double.negativeInfinity;
  double _frame = 0;

  // The frames in a row with a step, how long it is in this one, and how fast
  // the motion's own went in the two before it.
  int _frames = 0;
  double _step = 0;
  double _last = 0;
  double _beforeLast = 0;

  // Whether the app took this frame's step for the child, and the last one's.
  bool _isApps = false;
  bool _wasApps = false;

  double get _expected => math.max(_last, _beforeLast) * _frame;

  /// Whether a step in the next frame would go on from this one's.
  bool get mayGoOn => _frames > 0;

  /// Whether this frame's step is the first.
  bool get setsOut => _frames == 1;

  /// Whether this frame told the motion, and all of its steps are the
  /// motion's: a change of the app before it is longer than it sets out.
  bool get isTold => _frames == _told && _expected <= 2 * _step;

  /// Forgets the steps so far.
  void end() {
    _frames = 0;
    _step = _last = _beforeLast = 0;
    _isApps = _wasApps = false;
  }

  /// Starts the frame at [t], if it is not the one of the last call.
  void startFrame(double t) {
    if (t == _time) return;
    final frame = t - _time;
    // One long step is the app's. Another one after it is how fast it goes.
    if (!_isApps || _wasApps) {
      _beforeLast = _last;
      // The frame before the first step is not known: nothing may have moved.
      _last = _step / (setsOut ? frame : _frame);
    }
    _wasApps = _isApps;
    _frame = frame;
    _time = t;
    _step == 0 ? end() : _step = 0;
  }

  /// Takes a step of [length] in this frame, and returns whether it is one of
  /// a motion.
  bool takes(double length) {
    if (_step == 0) _frames++;
    _step += length;
    if (_frames < _told) return false;
    // As it comes to rest it takes what counts as rest at once.
    _isApps = _step > _faster * _expected + MotionRest.length;
    return !_isApps;
  }
}
