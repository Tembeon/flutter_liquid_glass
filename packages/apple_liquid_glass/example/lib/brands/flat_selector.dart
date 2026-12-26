import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

/// A selector without glass: its items on a flat bar, and a flat mark that
/// goes where the lens goes.
///
/// One builder for both `GlassSegmentedControlStyle` and `GlassTabBarStyle`;
/// the drag, the springs, the keys and the semantics stay the control's.
class const FlatSelector({
  required final GlassSelectorDetails details,
  required final Color markColor,

  /// The corners of the bar and the mark.
  final double radius = 0,

  /// The bar's fill, or null for none.
  final Color? color,

  /// The line around the bar, or null for none.
  final Color? borderColor,

  /// Whether the mark is a line under the item, not a fill behind it.
  final bool underlines = false,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final border = GlassDynamicColor.maybeResolve(borderColor, context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: GlassDynamicColor.maybeResolve(color, context),
        border: border == null ? null : Border.all(color: border),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: CustomPaint(
        painter: _MarkPainter(
          lens: details.lens,
          color: GlassDynamicColor.resolve(markColor, context),
          radius: radius,
          underlines: underlines,
        ),
        child: details.items(),
      ),
    );
  }
}

class _MarkPainter({
  required final ValueListenable<GlassFrame> lens,
  required final Color color,
  required final double radius,
  required final bool underlines,
}) extends CustomPainter {
  this : super(repaint: lens.inFrame);

  static const _line = 2.0;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = lens.value.rect;
    if (rect == null) return;
    final mark = underlines
        ? Rect.fromLTRB(rect.left, size.height - _line, rect.right, size.height)
        : rect;
    canvas.drawRRect(
      RRect.fromRectAndRadius(mark, Radius.circular(underlines ? 0 : radius)),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) =>
      lens != oldDelegate.lens ||
      color != oldDelegate.color ||
      radius != oldDelegate.radius ||
      underlines != oldDelegate.underlines;
}
