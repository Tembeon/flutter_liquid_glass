import 'package:flutter/rendering.dart';
import 'package:meta/meta.dart';

/// A stroked chevron filling its box, as iOS draws the back chevron of a bar
/// and the edit menu's page chevrons: a stroke of 0.19 of the width, round
/// ends, its arms 0.12 of the width in from the sides.
///
/// Source not recorded.
@internal
class GlassChevronPainter extends CustomPainter {
  /// Paints a chevron in [color] whose tip points left, or right.
  const GlassChevronPainter({required this.color, required this.pointsLeft});

  /// The stroke's color.
  final Color color;

  /// Whether the tip points to the left side.
  final bool pointsLeft;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.19;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final near = stroke / 2 + size.width * 0.12;
    final far = size.width - stroke / 2 - size.width * 0.12;
    final (tip, ends) = pointsLeft ? (near, far) : (far, near);
    canvas.drawPath(
      Path()
        ..moveTo(ends, stroke / 2)
        ..lineTo(tip, size.height / 2)
        ..lineTo(ends, size.height - stroke / 2),
      paint,
    );
  }

  @override
  bool shouldRepaint(GlassChevronPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.pointsLeft != pointsLeft;
}
