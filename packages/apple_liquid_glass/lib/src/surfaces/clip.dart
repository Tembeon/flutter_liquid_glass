import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/foundation/heard_in_frame.dart';
import 'package:apple_liquid_glass/src/foundation/kept_child.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Clips its child to a glass body, so content laid over the glass ends
/// where the renderer draws the glass's edge.
///
/// See also:
///
///  * [GlassBody.of], the body each frame draws.
///  * `GlassSurface`, which clips its content so by itself.
///  * [ClipPath], Flutter's clip to a path.
class GlassClip extends StatelessWidget {
  /// Clips [child] to a body of [shape] that fills the child's box.
  const GlassClip({required LiquidShape this.shape, super.key, this.child})
    : frame = null;

  /// Clips [child] to the body each of [frame]'s frames draws in the child's
  /// box: its outline, or its shape where it is drawn.
  ///
  /// The clip follows the frames without a rebuild. They come from any
  /// source: a [MotionSelection] of the motion that moves the body, or the
  /// frames an owner writes, such as those of a `GlassSurface.written` body
  /// or a bar's capsule.
  const GlassClip.live({
    required ValueListenable<GlassFrame> this.frame,
    super.key,
    this.child,
  }) : shape = null;

  /// The body of a clip that fills the box, or null for [frame]'s.
  final LiquidShape? shape;

  /// The frames whose bodies clip, or null for [shape]'s.
  final ValueListenable<GlassFrame>? frame;

  /// The clipped widget.
  final Widget? child;

  @override
  Widget build(BuildContext context) => switch (child) {
    null => _clip(null),
    final child => KeptChild(around: _clip, child: child),
  };

  Widget _clip(Widget? child) => switch (shape) {
    LiquidRoundedSuperellipse(:final borderRadius) => ClipRSuperellipse(
      borderRadius: borderRadius,
      child: child,
    ),
    LiquidRoundedRectangle(:final borderRadius) => ClipRRect(
      borderRadius: borderRadius,
      child: child,
    ),
    LiquidOval() => ClipOval(child: child),
    final LiquidPathShape shape => _PathClip(
      clipper: ShapeBorderClipper(shape: shape),
      child: child,
    ),
    null => _PathClip(clipper: GlassFrameClipper(frame!), child: child),
  };

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        DiagnosticsProperty<LiquidShape>('shape', shape, defaultValue: null),
      )
      ..add(
        DiagnosticsProperty<ValueListenable<GlassFrame>>(
          'frame',
          frame,
          defaultValue: null,
        ),
      );
  }
}

// Clips to what the code of a [LiquidPathShape] draws, and to what it draws
// after a hot reload: the function stays equal, and an equal clipper clips no
// more.
class const _PathClip({
  required final CustomClipper<Path> clipper,
  required final Widget? child,
}) extends StatefulWidget {
  @override
  State<_PathClip> createState() => _PathClipState();
}

class _PathClipState() extends State<_PathClip> {
  int _reloads = 0;

  @override
  void reassemble() {
    super.reassemble();
    _reloads++;
  }

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: _reloads == 0
        ? widget.clipper
        : _ReloadedClipper(widget.clipper, _reloads),
    child: widget.child,
  );
}

class _ReloadedClipper(final CustomClipper<Path> clipper, final int reloads)
    extends CustomClipper<Path> {
  this : super(reclip: clipper.inFrame);

  @override
  Path getClip(Size size) => clipper.getClip(size);

  @override
  bool shouldReclip(_ReloadedClipper oldClipper) =>
      oldClipper.reloads != reloads || clipper.shouldReclip(oldClipper.clipper);
}

/// Clips to the body [frame] draws in the clipped box, and clips again
/// whenever [frame] changes.
///
/// See also:
///
///  * [GlassClip.live], the widget that clips with it.
///  * [GlassBody.of], the body it clips to.
@internal
class GlassFrameClipper(final ValueListenable<GlassFrame> frame)
    extends CustomClipper<Path> {
  /// Clips to the body of [frame], following it.
  this : super(reclip: frame.inFrame);

  @override
  Path getClip(Size size) => GlassBody.of(frame.value, size).edgeInBox;

  @override
  bool shouldReclip(GlassFrameClipper oldClipper) => oldClipper.frame != frame;
}
