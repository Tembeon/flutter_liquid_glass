import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

/// A tooltip as the wooden tag of a plant, its point toward the pot.
///
/// A `GlassTooltipStyle.builder` hands it the [details]; the wait, the place
/// and the fade stay the tooltip's.
class const PlantTag({
  required final GlassTooltipDetails details,
  super.key,
}) extends StatelessWidget {
  static const _point = 12.0;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _TagPainter(_point, pot: details.anchor),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, _point + 7, 14, _point + 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            details.message,
            style: DefaultTextStyle.of(context).style.copyWith(
              color: const Color(0xFF4A3018),
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (details.shortcut case final shortcut?) ...[
            const SizedBox(width: 8),
            DefaultTextStyle.merge(
              style: const TextStyle(color: Color(0xFF9A7A52), fontSize: 12),
              child: shortcut,
            ),
          ],
        ],
      ),
    ),
  );
}

class _TagPainter(
  final double point, {
  required final ValueListenable<Rect> pot,
}) extends CustomPainter {
  this : super(repaint: pot.inFrame);

  @override
  void paint(Canvas canvas, Size size) {
    final board = Rect.fromLTRB(0, point, size.width, size.height - point);
    final at = pot.value.center;
    final x = at.dx.clamp(board.left + 16, board.right - 16);
    final (tip, foot, half) = at.dy < board.center.dy
        ? (0.0, board.top + 1, 9)
        : (size.height, board.bottom - 1, -9);
    final tag = Path()
      ..addRRect(RRect.fromRectAndRadius(board, const Radius.circular(7)))
      ..addPolygon([
        Offset(x - half, foot),
        Offset(x, tip),
        Offset(x + half, foot),
      ], true);
    canvas
      ..drawShadow(tag, const Color(0xFF000000), 3, false)
      ..drawPath(tag, Paint()..color = const Color(0xFFEBCB98));
  }

  @override
  bool shouldRepaint(_TagPainter oldDelegate) =>
      point != oldDelegate.point || pot != oldDelegate.pot;
}
