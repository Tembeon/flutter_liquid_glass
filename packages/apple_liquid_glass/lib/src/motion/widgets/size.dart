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
/// finger, takes this widget along, which does not travel after it on a second
/// spring. The first steps of such a child may as well be changes one after
/// another, so this widget picks its speed up over a few frames, as
/// [LayoutCarry] says, and slides the little it is behind.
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
///  * [LayoutCarry], to go along with a layout yourself.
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

  // How the child's size takes the box along: in the last frame it changed in,
  // and in the one before that. A frame may lay the child out more than once,
  // so also the size the last one began at, and how much of the way since then
  // the box went along at once.
  LayoutCarry _carry = const LayoutCarry();
  LayoutCarry _last = const LayoutCarry();
  Size _began = Size.zero;
  Offset _gone = Offset.zero;

  @override
  void resolve() {
    final to = _childSize;
    final from = _size.target;
    final jumps = _placedUnder != constraints || !following;
    _placedUnder = constraints;
    if (to == from) return;
    final t = motion.clock.now;
    if (jumps) {
      _size.snap(t, to);
      _carry = const LayoutCarry();
      markNeedsLayout();
      return;
    }
    if (t != _carry.at) {
      _last = _carry;
      _began = from;
      _gone = Offset.zero;
    }
    final way = Offset(to.width - _began.width, to.height - _began.height);
    final layoutAnimation = MotionTransaction.layoutAnimation;
    final far = way.distance;
    final along = layoutAnimation == null ? _last.along(far, t) : 0.0;
    _carry = layoutAnimation == null ? _last.went(along, t) : _last.past(t);
    if (along == far && far > 0) {
      _size.shift(from, to);
      _gone = way;
    } else {
      final goes = far == 0 ? way : way * (along / far);
      _size
        ..shift(Size(_gone.dx, _gone.dy), Size(goes.dx, goes.dy))
        ..animate(
          t,
          to,
          animation: layoutAnimation ?? animation,
          delay: MotionTransaction.layoutWait(motion.clock),
        );
      _gone = goes;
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
