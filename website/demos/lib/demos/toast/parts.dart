import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const Board({super.key}) extends StatelessWidget {
  // #docregion look
  static final _theme = GlassThemeData(
    styles: [
      GlassToastStyle(
        foregroundColor: const Color(0xFF2B2A33),
        subtitleColor: const Color(0xB32B2A33),
        metrics: const GlassToastMetrics(leadingInsetWithIcon: 22),
        builder: (context, details) => Transform.rotate(
          angle: -0.02,
          child: CustomPaint(
            painter: const Tape(Color(0xFFF7C6D9)),
            child: GlassToastContent(details: details),
          ),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => GlassTheme(
    data: _theme,
    child: const GlassToast(
      icon: Icon(CupertinoIcons.pin_fill),
      title: Text('Pinned to the board'),
      subtitle: Text('Everyone in the studio sees it'),
      action: GlassToastAction(onPressed: _unpin, child: Text('Unpin')),
    ),
  );
  // #enddocregion look

  static void _unpin() {}
}

/// A strip of paper tape, torn at both ends.
class const Tape(final Color color) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const teeth = 9;
    final step = size.height / teeth;
    final tape = Path()..moveTo(0, 0);
    for (var tooth = 0; tooth < teeth; tooth++) {
      tape
        ..lineTo(size.width - 5, (tooth + 0.5) * step)
        ..lineTo(size.width, (tooth + 1) * step);
    }
    for (var tooth = teeth; tooth > 0; tooth--) {
      tape
        ..lineTo(0, tooth * step)
        ..lineTo(5, (tooth - 0.5) * step);
    }
    tape.close();
    canvas
      ..drawShadow(tape, const Color(0xFF000000), 3, false)
      ..drawPath(tape, Paint()..color = color)
      ..clipPath(tape);
    final stripe = Paint()
      ..color = const Color(0x40FFFFFF)
      ..strokeWidth = 6;
    for (var x = -size.height; x < size.width; x += 18) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        stripe,
      );
    }
  }

  @override
  bool shouldRepaint(Tape oldDelegate) => color != oldDelegate.color;
}
// #enddocregion

const demo = Demo(
  child: Board(),
  backdrop: Backdrop.grid,
  height: 260,
  zoom: 1.7,
);
