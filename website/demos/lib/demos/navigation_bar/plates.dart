import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/foundation.dart' show GlassBody;
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/stage.dart';

// #docregion
// #docregion look
const _paper = Color(0xFFF7F0E1);
const _ink = Color(0xFF21302A);
const _clay = Color(0xFFE0603A);

Widget _plate(BuildContext context, GlassBarCapsuleDetails details) =>
    CustomPaint(painter: _Plate(details.frame, details.glass.tint));

class _Plate(final ValueListenable<GlassFrame> frame, final Color? tint)
    extends CustomPainter {
  this : super(repaint: frame.inFrame);

  @override
  void paint(Canvas canvas, Size size) {
    final frame = this.frame.value;
    final edge = GlassBody.of(frame, size).edgeInBox;
    final fill = Color.alphaBlend(
      frame.tint ?? tint ?? _paper.withValues(alpha: 0),
      _paper,
    );
    canvas
      ..saveLayer(
        edge.getBounds().inflate(6),
        Paint()..color = _paper.withValues(alpha: frame.opacity),
      )
      ..drawPath(edge.shift(const Offset(2, 3)), Paint()..color = _ink)
      ..drawPath(edge, Paint()..color = fill)
      ..drawPath(
        edge,
        Paint()
          ..color = _ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_Plate oldDelegate) =>
      oldDelegate.frame != frame || oldDelegate.tint != tint;
}

Widget _strip(BuildContext context, GlassBarBackgroundDetails details) =>
    CustomPaint(painter: _Strip(details.scrolledUnder, details.edge));

class _Strip(
  final ValueListenable<double> scrolledUnder,
  final AxisDirection edge,
) extends CustomPainter {
  this : super(repaint: scrolledUnder.inFrame);

  @override
  void paint(Canvas canvas, Size size) {
    final under = scrolledUnder.value;
    final y = edge == AxisDirection.up ? size.height - 1 : 1.0;
    final inset = lerpDouble(size.width / 2, 0, under)!;
    canvas
      ..drawRect(Offset.zero & size, Paint()..color = _paper)
      ..drawLine(
        Offset(inset, y),
        Offset(size.width - inset, y),
        Paint()
          ..color = _ink
          ..strokeWidth = 2,
      );
  }

  @override
  bool shouldRepaint(_Strip oldDelegate) =>
      oldDelegate.scrolledUnder != scrolledUnder || oldDelegate.edge != edge;
}

final _print = GlassThemeData(
  styles: [
    GlassNavigationBar.styleFrom(
      foregroundColor: _ink,
      prominentColor: _clay,
      capsuleBuilder: _plate,
      backgroundBuilder: _strip,
      metrics: GlassBarMetrics.navigation.copyWith(capsuleCornerRadius: 10),
    ),
    GlassToolbar.styleFrom(
      foregroundColor: _ink,
      prominentColor: _clay,
      capsuleBuilder: _plate,
      backgroundBuilder: _strip,
      metrics: GlassBarMetrics.toolbar.copyWith(capsuleCornerRadius: 10),
    ),
  ],
);
// #enddocregion look

class const SeedDrawer({super.key}) extends StatelessWidget {
  static const _seeds = [
    ('Broad bean', 'Sow in March', Color(0xFF6E8B3D)),
    ('Nasturtium', 'Sow in April', Color(0xFFE08A2C)),
    ('Beetroot', 'Sow in April', Color(0xFF8C2F4B)),
    ('Chard', 'Sow in April', Color(0xFFC7443B)),
    ('Borage', 'Sow in May', Color(0xFF4A6FA5)),
    ('Courgette', 'Sow in May', Color(0xFF3F7D4E)),
    ('Sunflower', 'Sow in May', Color(0xFFE3B23C)),
    ('Kale', 'Sow in June', Color(0xFF55756A)),
    ('Radish', 'Sow all summer', Color(0xFFD1495B)),
  ];

  @override
  Widget build(BuildContext context) => GlassTheme(
    data: _print,
    child: GlassPageScaffold(
      backgroundColor: _paper,
      navigationBar: GlassNavigationBar(
        largeTitle: const Text('Seeds'),
        trailing: [
          GlassBarItem(
            icon: const Icon(CupertinoIcons.line_horizontal_3_decrease),
            semanticLabel: 'Filter',
            onPressed: () {},
          ),
          GlassBarItem(
            icon: const Icon(CupertinoIcons.add),
            semanticLabel: 'Add a packet',
            onPressed: () {},
          ),
        ],
      ),
      toolbar: GlassToolbar(
        items: [
          GlassBarItem(
            icon: const Icon(CupertinoIcons.calendar),
            semanticLabel: 'Calendar',
            onPressed: () {},
          ),
          const GlassBarSpacer.flexible(),
          GlassBarItem.prominent(
            label: const Text('Sow today'),
            onPressed: () {},
          ),
        ],
      ),
      child: ListView(
        children: [
          for (final (name, time, color) in _seeds)
            _Packet(
              name: name,
              time: time,
              color: color,
              onPressed: () => Navigator.of(context).push(
                GlassPageRoute<void>(
                  builder: (context) => SeedPage(name: name, color: color),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class const _Packet({
  required final String name,
  required final String time,
  required final Color color,
  required final VoidCallback onPressed,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onPressed,
    child: SafeArea(
      top: false,
      bottom: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        constraints: const BoxConstraints(minHeight: 76),
        decoration: BoxDecoration(
          color: color,
          border: Border.all(color: _ink, width: 1.5),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.center,
        child: SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                name,
                style: const TextStyle(
                  color: _paper,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(time, style: const TextStyle(color: _paper, fontSize: 15)),
            ],
          ),
        ),
      ),
    ),
  );
}

class const SeedPage({
  required final String name,
  required final Color color,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassTheme(
    data: _print,
    child: GlassPageScaffold(
      backgroundColor: _paper,
      navigationBar: GlassNavigationBar(
        title: Text(name),
        trailing: [
          GlassBarItem(
            icon: const Icon(CupertinoIcons.heart),
            semanticLabel: 'Keep',
            onPressed: () {},
          ),
        ],
      ),
      toolbar: GlassToolbar(
        items: [
          GlassBarItem(
            icon: const Icon(CupertinoIcons.calendar),
            semanticLabel: 'Calendar',
            onPressed: () {},
          ),
          GlassBarItem(
            icon: const Icon(CupertinoIcons.camera),
            semanticLabel: 'Take a photo',
            onPressed: () {},
          ),
          const GlassBarSpacer.flexible(),
          GlassBarItem(
            icon: const Icon(CupertinoIcons.trash),
            semanticLabel: 'Throw away',
            onPressed: () {},
          ),
        ],
      ),
      child: ListView(
        children: [
          ColoredBox(color: color, child: const SizedBox(height: 300)),
          const SafeArea(
            top: false,
            bottom: false,
            minimum: EdgeInsets.all(20),
            child: Text(
              'Two fingers deep, a hand apart. Water once and leave them '
              'alone until the first leaves show.',
              style: TextStyle(color: _ink, fontSize: 18, height: 1.5),
            ),
          ),
        ],
      ),
    ),
  );
}
// #enddocregion

const demo = Demo(
  child: SeedDrawer(),
  frame: DemoFrame.phone,
  height: 560,
  brightness: Brightness.light,
);
