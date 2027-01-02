import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart' show GlassBody, GlassFrame;
import 'package:apple_liquid_glass/motion/animation.dart' show RenderListening;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

const ink = Color(0xFF1F1B2E);
const sun = Color(0xFFFFD23F);

/// Someone of the household, and how to draw them.
class const Person(
  final String name, {
  required final Color skin,
  required final Color hair,
  final double fringe = 0.5,
  final double smile = 1,
});

const people = [
  Person('Ada', skin: Color(0xFFF2C39B), hair: Color(0xFFB4421F)),
  Person(
    'Ben',
    skin: Color(0xFF8C5A3C),
    hair: Color(0xFF241A17),
    fringe: 0.3,
  ),
  Person(
    'Cleo',
    skin: Color(0xFFFFDFC4),
    hair: Color(0xFF2E6F95),
    fringe: 0.75,
    smile: 0.4,
  ),
  Person(
    'Dan',
    skin: Color(0xFFD99A6C),
    hair: Color(0xFF5B4636),
    fringe: 0.2,
  ),
  Person(
    'Eva',
    skin: Color(0xFFF7D3B5),
    hair: Color(0xFFE7B23C),
    fringe: 0.65,
  ),
  Person(
    'Finn',
    skin: Color(0xFFBF7E55),
    hair: Color(0xFF7A3E9D),
    smile: 0.2,
  ),
];

/// A face in a circle as wide as [size].
class const Face(
  final Person person, {
  required final double size,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _Face(person));
}

class _Face(final Person person) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 52;
    canvas.scale(unit);
    const head = Rect.fromLTWH(2, 2, 48, 48);
    final line = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.5;
    final spread = math.pi * (0.35 + person.fringe);
    canvas
      ..drawOval(head, Paint()..color = person.skin)
      ..drawArc(
        head,
        -math.pi / 2 - spread / 2,
        spread,
        false,
        Paint()..color = person.hair,
      )
      ..drawCircle(const Offset(18, 27), 2.4, Paint()..color = ink)
      ..drawCircle(const Offset(34, 27), 2.4, Paint()..color = ink)
      ..drawPath(
        Path()
          ..moveTo(18, 35)
          ..quadraticBezierTo(26, 35 + 10 * person.smile, 34, 35),
        line,
      )
      ..drawOval(head, line);
  }

  @override
  bool shouldRepaint(_Face old) => old.person != person;
}

/// A sticker in the shape of each frame: white, in a thick line of ink, over
/// a hard shadow.
class Sticker(final ValueListenable<GlassFrame> frame) extends CustomPainter {
  this : super(repaint: frame.inFrame);

  @override
  void paint(Canvas canvas, Size size) {
    final frame = this.frame.value;
    final edge = GlassBody.of(frame, size).edgeInBox;
    canvas
      ..saveLayer(
        null,
        Paint()..color = ink.withValues(alpha: frame.opacity.clamp(0, 1)),
      )
      ..drawPath(edge.shift(const Offset(5, 6)), Paint()..color = ink)
      ..drawPath(edge, Paint()..color = const Color(0xFFFFFFFF))
      ..drawPath(
        edge,
        Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(Sticker old) => old.frame != frame;
}

/// A spot of sun where the highlight is.
class Sun(final ValueListenable<RRect?> place) extends CustomPainter {
  this : super(repaint: place.inFrame);

  @override
  void paint(Canvas canvas, Size size) {
    if (place.value case final place?) {
      canvas.drawRRect(place, Paint()..color = sun);
    }
  }

  @override
  bool shouldRepaint(Sun old) => old.place != place;
}
