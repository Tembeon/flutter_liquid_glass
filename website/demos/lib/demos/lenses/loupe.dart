import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const TideChart({super.key}) extends StatefulWidget {
  @override
  State<TideChart> createState() => _TideChartState();
}

class _TideChartState() extends State<TideChart> {
  // #docregion loupe
  final _at = MotionValue(Offset.zero);
  final _open = MotionValue<double>(0);

  late final List<Interaction> _interactions = [
    FollowInteraction.callbacks(
      onMoved: (t, position) {
        // The loupe slides along the curve, wherever the finger is over it.
        _at.target = Offset(position.dx, _heightAt(position.dx));
        withSpring(Spring.snappy, () => _open.target = 1);
      },
      onLeft: (t) => withSpring(Spring.snappy, () => _open.target = 0),
      role: InteractionRole.control,
    ),
  ];

  @override
  Widget build(BuildContext context) => InputRegion(
    interactions: _interactions,
    child: GlassLoupe(
      at: _at,
      open: _open,
      child: CustomPaint(
        size: _chart,
        painter: _Tide(GlassTheme.tintOf(context)),
      ),
    ),
  );
  // #enddocregion loupe
}

const _chart = Size(320, 180);

double _heightAt(double x) {
  final level =
      math.sin(x / 26) * 0.6 +
      math.sin(x / 9) * 0.12 +
      math.sin(x / 2.5) * 0.05;
  return _chart.height * (0.5 - 0.42 * level);
}

class _Tide(final Color tint) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = tint
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    final path = Path();
    for (var x = 0.0; x <= size.width; x++) {
      final y = _heightAt(x);
      x == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
      if (x % 40 == 20) {
        canvas.drawCircle(Offset(x, y), 3, Paint()..color = tint);
      }
    }
    canvas.drawPath(path, line);
  }

  @override
  bool shouldRepaint(_Tide old) => old.tint != tint;
}
// #enddocregion

const demo = Demo(
  child: TideChart(),
  height: 340,
  padding: EdgeInsets.fromLTRB(24, 90, 24, 24),
);
