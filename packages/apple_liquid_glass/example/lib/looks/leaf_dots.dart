import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';

/// The dots of a page control as buds, the current page's open into a leaf.
///
/// Drawn from the pose `RawGlassPageControl` hands its builder: where each
/// indicator stands and how far it is filled.
class const LeafDots({
  required final GlassPageControlDetails details,
  required final Color color,
  super.key,
}) extends StatefulWidget {
  @override
  State<LeafDots> createState() => _LeafDotsState();
}

class _LeafDotsState() extends State<LeafDots> {
  // The page whose leaf is open: the pose turns to another at once, and one
  // leaf closes as the next one opens.
  late final _open = MotionValue<double>(_page);

  double get _page => widget.details.pose.value.page.toDouble();

  @override
  void initState() {
    super.initState();
    widget.details.pose.addListener(_turn);
  }

  @override
  void didUpdateWidget(LeafDots oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.details.pose == oldWidget.details.pose) return;
    oldWidget.details.pose.removeListener(_turn);
    widget.details.pose.addListener(_turn);
    _turn();
  }

  @override
  void dispose() {
    widget.details.pose.removeListener(_turn);
    super.dispose();
  }

  void _turn() {
    if (_page == _open.target) return;
    withSpring(Spring.snappy, () => _open.target = _page);
  }

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _LeafPainter(widget.details, _open, widget.color));
}

class _LeafPainter(
  final GlassPageControlDetails details,
  final MotionValue<double> openAt,
  final Color color,
) extends CustomPainter {
  this
    : super(repaint: Listenable.merge([details.pose.inFrame, openAt.inFrame]));

  static final _leaf = Path()
    ..moveTo(0, 1)
    ..cubicTo(-1.1, 0.3, -0.7, -0.6, 0, -1.2)
    ..cubicTo(0.7, -0.6, 1.1, 0.3, 0, 1)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final pose = details.pose.value;
    for (final (index, box) in pose.indicators.indexed) {
      final open = math.max(
        1 - (index - openAt.value).abs().clamp(0.0, 1.0),
        index == pose.page ? 0.0 : pose.fills[index],
      );
      final paint = Paint()
        ..color = Color.lerp(const Color(0x80FFFFFF), color, open)!;
      final bud = box.shortestSide * 0.42;
      canvas
        ..save()
        ..translate(box.center.dx, box.center.dy)
        ..rotate(math.pi / 5 * open)
        ..scale(bud * (1 + open * 1.1))
        ..drawPath(_leaf, paint)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_LeafPainter oldDelegate) =>
      details.pose != oldDelegate.details.pose || color != oldDelegate.color;
}
