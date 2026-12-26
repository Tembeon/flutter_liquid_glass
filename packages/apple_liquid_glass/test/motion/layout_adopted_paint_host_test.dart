import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/frames.dart';

const _spring = Spring.response(0.4);
const _extent = 20.0;
const Map<String, Color> _colors = {
  'new': Color(0xFFFFFF00),
  'a': Color(0xFFFF0000),
  'b': Color(0xFF00FF00),
  'c': Color(0xFF0000FF),
};

/// A row whose painter draws the layout's item itself, from where the layout
/// put it.
class const _Drawn(
  final String id, {
  required final Object item,
  required final LayoutMotion motion,
  required final Map<String, int> paints,
  final bool adopts = true,
  super.key,
}) extends StatefulWidget {
  @override
  State<_Drawn> createState() => _DrawnState();
}

class _DrawnState() extends State<_Drawn> {
  ValueListenable<LayoutItem>? _item;
  late final _rect = MotionSelection(() {
    if (!widget.adopts) return const Rect.fromLTWH(0, 0, 100, _extent);
    final rect = _item!.value.rect;
    return rect.shift(-(widget.motion.laidOut(widget.item) ?? rect).topLeft);
  });

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _item = MotionLayout.maybeItemOf(context);
    if (widget.adopts) MotionLayout.adoptItemOf(context);
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _Fill(widget.id, _rect, widget.paints),
    child: const SizedBox(width: 100, height: _extent),
  );
}

class _Fill(
  final String id,
  final MotionSelection<Rect> rect,
  final Map<String, int> paints,
) extends CustomPainter {
  this : super(repaint: rect);

  @override
  void paint(Canvas canvas, Size size) {
    paints[id] = (paints[id] ?? 0) + 1;
    canvas.drawRect(rect.value, Paint()..color = _colors[id]!);
  }

  @override
  bool shouldRepaint(_Fill oldDelegate) => rect != oldDelegate.rect;
}

/// Where each row's color starts on the screen, from its pixels.
Future<Map<String, int>> _tops(WidgetTester tester, GlobalKey boundary) async {
  final box =
      boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  return (await tester.runAsync(() async {
    final image = await box.toImage();
    final bytes = (await image.toByteData())!;
    final tops = <String, int>{};
    for (var y = 0; y < image.height; y++) {
      final rgba = bytes.getUint32((y * image.width + 50) * 4);
      for (final MapEntry(key: id, value: color) in _colors.entries) {
        final (r, g, b) = (color.r, color.g, color.b);
        // Where a row's edge lies within a pixel it is told by its color.
        bool near(int byte, double c) => (byte - c * 255).abs() < 128;
        if (rgba & 0xFF > 128 &&
            near(rgba >> 24, r) &&
            near(rgba >> 16 & 0xFF, g) &&
            near(rgba >> 8 & 0xFF, b)) {
          tops.putIfAbsent(id, () => y);
        }
      }
    }
    image.dispose();
    return tops;
  }))!;
}

void main() {
  final hosts = {
    'a MotionLayout':
        (
          LayoutMotion motion,
          List<String> ids,
          Widget Function(String id, Object item) row,
        ) => MotionLayout(
          motion: motion,
          layoutBuilder: (context, children) => Column(
            mainAxisSize: MainAxisSize.min,
            children: children,
          ),
          children: [for (final id in ids) row(id, ValueKey(id))],
        ),
    'a SliverMotionList':
        (
          LayoutMotion motion,
          List<String> ids,
          Widget Function(String id, Object item) row,
        ) => CustomScrollView(
          slivers: [
            SliverMotionList(
              motion: motion,
              ids: ids,
              itemBuilder: (context, id) => row(id, id),
            ),
          ],
        ),
  };
  for (final MapEntry(key: name, value: host) in hosts.entries) {
    late LayoutMotion motion;
    late GlobalKey boundary;
    late Map<String, int> paints;
    late ValueNotifier<List<String>> ids;

    Future<void> pump(WidgetTester tester, {bool adopts = true}) async {
      motion = LayoutMotion();
      boundary = GlobalKey();
      paints = {};
      ids = ValueNotifier(['a', 'b', 'c']);
      addTearDown(ids.dispose);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 100,
              height: 200,
              child: RepaintBoundary(
                key: boundary,
                child: ValueListenableBuilder(
                  valueListenable: ids,
                  builder: (context, ids, _) => host(
                    motion,
                    ids,
                    (id, item) => _Drawn(
                      id,
                      key: ValueKey(id),
                      item: item,
                      motion: motion,
                      paints: paints,
                      adopts: adopts,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('a painter that draws its item of $name draws it where it '
        'sets out from in the frame a layout moves it', (tester) async {
      await pump(tester);
      var last = await _tops(tester, boundary);
      expect(last, {'a': 0, 'b': 20, 'c': 40});
      withSpring(_spring, () => ids.value = ['a', 'new', 'b', 'c']);
      for (var i = 0; i < 40; i++) {
        await tester.pump(frame);
        final now = await _tops(tester, boundary);
        for (final id in ['a', 'b', 'c']) {
          final by = now[id]! - last[id]!;
          expect(by, inInclusiveRange(0, 5), reason: '$id in frame $i: $now');
        }
        last = now;
      }
      expect(last, containsPair('c', 60));
    });

    testWidgets('a layout of $name paints again only what draws its item '
        'itself and has moved', (tester) async {
      await pump(tester);
      paints.clear();
      withSpring(_spring, () => ids.value = ['a', 'new', 'b', 'c']);
      await tester.pump();
      expect(paints, {'new': 1, 'b': 1, 'c': 1});

      await pump(tester, adopts: false);
      paints.clear();
      withSpring(_spring, () => ids.value = ['a', 'new', 'b', 'c']);
      await tester.pump();
      expect(paints, {'new': 1});
    });
  }
}
