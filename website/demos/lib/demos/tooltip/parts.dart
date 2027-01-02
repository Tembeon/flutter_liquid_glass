import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/tooltip/_mouse.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
class const SnapButton({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassTooltip(
    message: 'Snap to grid',
    shortcut: const Text('G'),
    style: GlassTooltipStyle(
      metrics: const GlassTooltipMetrics(gap: 11),
      builder: (context, details) => KeycapHint(details: details),
    ),
    child: GlassButton(
      onPressed: () {},
      child: const Icon(CupertinoIcons.grid),
    ),
  );
}

// #docregion look
/// A tooltip that shows its shortcut as the key to press.
class const KeycapHint({
  required final GlassTooltipDetails details,
  super.key,
}) extends StatelessWidget {
  static const _ink = Color(0xFF26221C);

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _Bubble(const Color(0xFFFFD84D), tail: details.anchor),
    child: Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 9, 9),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 10,
        children: [
          Text(
            details.message,
            style: const TextStyle(
              color: _ink,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (details.shortcut case final key?)
            DecoratedBox(
              decoration: const BoxDecoration(
                color: Color(0xFFFFFBEF),
                borderRadius: BorderRadius.all(Radius.circular(6)),
                boxShadow: [BoxShadow(color: _ink, offset: Offset(0, 3))],
                border: Border.fromBorderSide(
                  BorderSide(color: _ink, width: 1.5),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                child: DefaultTextStyle.merge(
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                  child: key,
                ),
              ),
            ),
        ],
      ),
    ),
  );
}
// #enddocregion look

// #docregion tail
// It listens to where the button is, and draws its tail toward it.
class _Bubble(final Color color, {required final ValueListenable<Rect> tail})
    extends CustomPainter {
  this : super(repaint: tail.inFrame);

  @override
  void paint(Canvas canvas, Size size) {
    final button = tail.value.center;
    final x = button.dx.clamp(18.0, size.width - 18);
    final (foot, tip, half) = button.dy < 0
        ? (1.0, -7.0, 8)
        : (size.height - 1, size.height + 7, -8);
    final bubble = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(9)),
      )
      ..addPolygon([
        Offset(x - half, foot),
        Offset(x, tip),
        Offset(x + half, foot),
      ], true);
    canvas
      ..drawShadow(bubble, const Color(0xFF000000), 4, false)
      ..drawPath(bubble, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Bubble oldDelegate) =>
      color != oldDelegate.color || tail != oldDelegate.tail;
}
// #enddocregion tail
// #enddocregion

const demo = Demo(
  child: MouseArrow(child: SnapButton()),
  backdrop: Backdrop.grid,
  height: 300,
  zoom: 2.2,
);
