import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/foundation.dart' show GlassBody;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
// #docregion look
const _ink = Color(0xFF4A3420);
const _rule = Color(0xFFC9703F);

Widget _paper(BuildContext context, GlassMenuBackgroundDetails details) =>
    CustomPaint(painter: _Paper(details.frame));

class _Paper(final ValueListenable<GlassFrame> frame) extends CustomPainter {
  this : super(repaint: frame.inFrame);

  @override
  void paint(Canvas canvas, Size size) {
    final frame = this.frame.value;
    final edge = GlassBody.of(frame, size).edgeInBox;
    Paint ink(Color color) =>
        Paint()..color = color.withValues(alpha: color.a * frame.opacity);
    canvas
      ..drawPath(
        edge.shift(const Offset(0, 3)),
        ink(const Color(0x59000000))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      )
      ..drawPath(edge, ink(const Color(0xFFFBF1DC)))
      ..drawPath(
        edge,
        ink(_rule)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
  }

  @override
  bool shouldRepaint(_Paper oldDelegate) => oldDelegate.frame != frame;
}

Widget _band(BuildContext context, GlassMenuSubmenuHeaderDetails details) =>
    Stack(
      fit: StackFit.expand,
      children: [
        MotionDriven(
          template: () => Opacity(opacity: details.frame.value.chevronTurn),
          child: const ColoredBox(color: Color(0x59C9703F)),
        ),
        GlassMenuSubmenuHeader(details: details),
      ],
    );

const _recipe = GlassMenuStyle(
  textStyle: TextStyle(color: _ink, fontWeight: FontWeight.w500),
  highlightColor: Color(0x33C9703F),
  separatorColor: Color(0x66C9703F),
  metrics: GlassMenuMetrics(cornerRadius: 14),
  backgroundBuilder: _paper,
  submenuHeaderBuilder: _band,
);
// #enddocregion look

class const RecipeMenu({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassMenuAnchor(
    style: _recipe,
    menuChildren: [
      GlassMenuItem(title: 'Cook it tonight', onPressed: () {}),
      GlassSubmenu(
        title: 'Change servings',
        children: [
          for (final servings in const ['Two', 'Four', 'Six'])
            GlassMenuItem(title: servings, onPressed: () {}),
        ],
      ),
      const GlassMenuDivider(),
      GlassMenuItem(title: 'Share', onPressed: () {}),
    ],
    builder: (context, controller, child) => GlassButton(
      onPressed: controller.open,
      child: const Text('Lemon cake'),
    ),
  );
}
// #enddocregion

const demo = Demo(
  child: Align(alignment: Alignment.topCenter, child: RecipeMenu()),
  backdrop: Backdrop.dunes,
  height: 370,
  zoom: 1.6,
);
