import 'package:apple_liquid_glass/raw.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/tooltip/_mouse.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
/// The plan of a small hall: the seat under the mouse shows its ticket.
class const SeatPlan({super.key}) extends StatelessWidget {
  static const _seats = 12;
  static const _rows = ['A', 'B', 'C', 'D'];
  static const _step = 34.0;

  static Rect _seatOf(int row, int seat) =>
      Rect.fromLTWH(seat * _step + 4, row * _step + 4, _step - 8, _step - 8);

  // #docregion look
  static GlassTooltipConfiguration? _ticketAt(Offset position) {
    final row = position.dy ~/ _step;
    final seat = position.dx ~/ _step;
    final place = _seatOf(row, seat);
    if (!place.contains(position)) return null;
    return GlassTooltipConfiguration(
      'Row ${_rows[row]}, seat ${seat + 1}',
      rect: place,
      shortcut: Text(row < 2 ? '24.00' : '16.00'),
    );
  }

  @override
  Widget build(BuildContext context) => RawGlassTooltip(
    message: 'Plan of the hall',
    configurationAt: _ticketAt,
    waitDuration: const Duration(milliseconds: 200),
    gap: 12,
    margin: 16,
    builder: (context, details) => Ticket(
      seat: details.anchor,
      title: details.message,
      price: details.shortcut!,
    ),
    child: const CustomPaint(
      size: Size(_seats * _step, 4 * _step),
      painter: _Hall(),
    ),
  );
  // #enddocregion look
}

/// A paper ticket whose notch points at its seat.
class const Ticket({
  required final ValueListenable<Rect> seat,
  required final String title,
  required final Widget price,
  super.key,
}) extends StatelessWidget {
  static const _ink = Color(0xFF3B1D14);

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _Paper(seat),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
      child: DefaultTextStyle.merge(
        style: const TextStyle(color: _ink, fontSize: 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            price,
          ],
        ),
      ),
    ),
  );
}

class _Paper(final ValueListenable<Rect> seat) extends CustomPainter {
  this : super(repaint: seat.inFrame);

  @override
  void paint(Canvas canvas, Size size) {
    final at = seat.value.center;
    final x = at.dx.clamp(20.0, size.width - 20);
    final (foot, tip, half) = at.dy < 0
        ? (1.0, -9.0, 9)
        : (size.height - 1, size.height + 9, -9);
    final paper = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(4)),
      )
      ..addPolygon([
        Offset(x - half, foot),
        Offset(x, tip),
        Offset(x + half, foot),
      ], true);
    final holes = Path();
    for (final side in [0.0, size.width]) {
      holes.addOval(
        Rect.fromCircle(center: Offset(side, size.height / 2), radius: 6),
      );
    }
    final ticket = Path.combine(PathOperation.difference, paper, holes);
    canvas
      ..drawShadow(ticket, const Color(0xFF000000), 4, false)
      ..drawPath(ticket, Paint()..color = const Color(0xFFFBEFD5));
  }

  @override
  bool shouldRepaint(_Paper oldDelegate) => seat != oldDelegate.seat;
}

class const _Hall() extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    for (var row = 0; row < SeatPlan._rows.length; row++) {
      for (var seat = 0; seat < SeatPlan._seats; seat++) {
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            SeatPlan._seatOf(row, seat),
            topLeft: const Radius.circular(9),
            topRight: const Radius.circular(9),
            bottomLeft: const Radius.circular(3),
            bottomRight: const Radius.circular(3),
          ),
          Paint()
            ..color = row < 2
                ? const Color(0xFFB3261E)
                : const Color(0xFFE08A3C),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Hall oldDelegate) => false;
}
// #enddocregion

const demo = Demo(
  child: MouseArrow(child: SeatPlan()),
  height: 360,
  zoom: 1.6,
  narrowest: 440,
);
