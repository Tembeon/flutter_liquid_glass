import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bar_items.dart';
import 'support/capturing_view.dart';

const _start = Key('start');
const _middle = Key('middle');
const _end = Key('end');
const _screen = Key('screen');
const _red = Color(0xFFFF0000);

Widget _mark(Key key, {VoidCallback? onTap}) => GestureDetector(
  behavior: HitTestBehavior.opaque,
  onTap: onTap,
  child: SizedBox.square(
    key: key,
    dimension: 20,
    child: const ColoredBox(color: _red),
  ),
);

Widget _marks({VoidCallback? onEnd}) => Row(
  mainAxisAlignment: MainAxisAlignment.spaceBetween,
  children: [
    _mark(_start),
    _mark(_middle),
    _mark(_end, onTap: onEnd),
  ],
);

Widget _app(
  ValueNotifier<bool> open, {
  required GlassNavigationBar Function({required bool open}) bar,
  TextDirection direction = TextDirection.ltr,
  GlassTraitsOverrideData traits = const GlassTraitsOverrideData(),
}) => RepaintBoundary(
  key: _screen,
  child: GlassTestApp(
    textDirection: direction,
    traits: traits,
    home: ValueListenableBuilder(
      valueListenable: open,
      builder: (context, open, _) => GlassPageScaffold(
        navigationBar: bar(open: open),
        child: const ColoredBox(color: Color(0xFFFFFFFF)),
      ),
    ),
  ),
);

ValueNotifier<bool> _closed() {
  final open = ValueNotifier(false);
  addTearDown(open.dispose);
  return open;
}

Rect _capsule(WidgetTester tester, Finder finder) => [
  for (final probe in tester.probeGlassContainers())
    for (final body in probe.unions)
      if (body.frame.rect != null && body.isShown) body.scaledRect,
].firstWhere((rect) => rect.contains(tester.getCenter(finder)));

Matcher _near(double value) => moreOrLessEquals(value, epsilon: 0.01);

Future<bool> _isRed(WidgetTester tester, Offset at) async {
  final (:r, :g, b: _, a: _) = await boundaryPixelAt(
    tester,
    find.byKey(_screen),
    at,
  );
  return r - g > 250;
}

void main() {
  for (final (how, traits) in [
    ('', const GlassTraitsOverrideData()),
    (
      ' under Reduce Motion',
      const GlassTraitsOverrideData(
        reduceMotion: true,
        prefersCrossFade: false,
      ),
    ),
  ]) {
    for (final direction in TextDirection.values) {
      testWidgets('what a title item shows at an end or in the middle of its '
          'capsule stays there in every frame as the capsule grows and narrows '
          '(${direction.name})$how', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        final open = _closed();
        await tester.pumpWidget(
          _app(
            open,
            direction: direction,
            traits: traits,
            bar: ({required open}) => GlassNavigationBar(
              title: const Text('Library'),
              titleItem: GlassBarItem.custom(child: _marks()),
              leading: [barIcon('back')],
              trailing: [
                if (!open) ...[barIcon('a'), barIcon('b')],
              ],
            ),
          ),
        );
        await tester.settleMotion();
        final stands = tester.getCenter(find.byKey(_start));
        for (final next in [true, false]) {
          open.value = next;
          final ends = <double>[tester.getCenter(find.byKey(_end)).dx];
          for (var frame = 0; frame < 40; frame++) {
            await tester.pump(glassPumpStep);
            final [start, middle, end] = [
              for (final mark in [_start, _middle, _end])
                tester.getCenter(find.byKey(mark)),
            ];
            expect(start.dx, _near(stands.dx), reason: 'frame $frame');
            expect(
              middle.dx,
              _near((start.dx + end.dx) / 2),
              reason: 'frame $frame',
            );
            final capsule = _capsule(tester, find.byKey(_middle));
            for (final center in [start, middle, end]) {
              final mark = Rect.fromCircle(center: center, radius: 10);
              expect(capsule.intersect(mark), mark, reason: 'frame $frame');
              expect(await _isRed(tester, center), isTrue);
            }
            ends.add(end.dx);
          }
          final whole = (ends.last - ends.first).abs();
          expect(whole, greaterThan(90));
          for (final (i, end) in ends.skip(1).indexed) {
            expect((end - ends[i]).abs(), lessThan(whole / 4));
          }
          await tester.settleMotion();
        }
      });
    }
  }

  testWidgets('what a title item shows takes a tap where it stands as the '
      'capsule grows', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final open = _closed();
    var taps = 0;
    await tester.pumpWidget(
      _app(
        open,
        bar: ({required open}) => GlassNavigationBar(
          title: const Text('Library'),
          titleItem: GlassBarItem.custom(child: _marks(onEnd: () => taps++)),
          trailing: [
            if (!open) ...[barIcon('a'), barIcon('b')],
          ],
        ),
      ),
    );
    await tester.settleMotion();
    open.value = true;
    for (var frame = 0; frame < 30; frame++) {
      await tester.pump(glassPumpStep);
      await tester.tapAt(tester.getCenter(find.byKey(_end)));
      expect(taps, frame + 1);
    }
  });

  for (final direction in TextDirection.values) {
    testWidgets('what a title item as wide as its content shows stays in its '
        'place as the capsule grows and narrows from an edge that stays '
        '(${direction.name})', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final open = _closed();
      await tester.pumpWidget(
        _app(
          open,
          direction: direction,
          bar: ({required open}) => GlassNavigationBar(
            title: const Text('Library'),
            titleItem: GlassBarItem.custom(
              child: SizedBox(width: open ? 200 : 120, child: _marks()),
            ),
            titleItemWidth: const GlassTitleItemWidth.fitted(),
            leading: [barIcon('a'), barIcon('b'), barIcon('c')],
          ),
        ),
      );
      await tester.settleMotion();
      Rect capsule() => _capsule(tester, find.byKey(_start));
      double edge() =>
          direction == TextDirection.ltr ? capsule().left : capsule().right;
      final (stands, from) = (edge(), capsule().width);
      final at = tester.getCenter(find.byKey(_start));
      for (final next in [true, false]) {
        open.value = next;
        for (var frame = 0; frame < 40; frame++) {
          await tester.pump(glassPumpStep);
          expect(edge(), _near(stands));
          expect(
            tester.getCenter(find.byKey(_start)).dx,
            _near(at.dx),
            reason: 'frame $frame',
          );
          expect(await _isRed(tester, at), isTrue, reason: 'frame $frame');
        }
        await tester.settleMotion();
        expect(capsule().width, _near(from + (next ? 80 : 0)));
      }
    });
  }

  testWidgets('what a title item as wide as its content shows stays in the '
      'middle of the bar as the capsule grows and narrows around it', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final open = _closed();
    await tester.pumpWidget(
      _app(
        open,
        bar: ({required open}) => GlassNavigationBar(
          title: const Text('Library'),
          titleItem: GlassBarItem.custom(
            child: SizedBox(width: open ? 200 : 120, child: _marks()),
          ),
          titleItemWidth: const GlassTitleItemWidth.fitted(),
        ),
      ),
    );
    await tester.settleMotion();
    for (final next in [true, false]) {
      open.value = next;
      for (var frame = 0; frame < 40; frame++) {
        await tester.pump(glassPumpStep);
        final center = tester.getCenter(find.byKey(_middle));
        expect(center.dx, _near(201));
        expect(await _isRed(tester, center), isTrue);
      }
      await tester.settleMotion();
    }
  });

  for (final width in [
    const GlassTitleItemWidth.fill(),
    const GlassTitleItemWidth.fitted(),
  ]) {
    testWidgets('what stands in the middle of all the room there is goes to '
        'its next place in no single frame: $width', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final open = _closed();
      await tester.pumpWidget(
        _app(
          open,
          bar: ({required open}) => GlassNavigationBar(
            title: const Text('Library'),
            titleItem: GlassBarItem.custom(
              child: Center(child: _mark(_middle)),
            ),
            titleItemWidth: width,
            leading: [barIcon('back')],
            trailing: [
              if (!open) ...[barIcon('a'), barIcon('b')],
            ],
          ),
        ),
      );
      await tester.settleMotion();
      for (final next in [true, false]) {
        open.value = next;
        var last = tester.getCenter(find.byKey(_middle)).dx;
        final from = last;
        for (var frame = 0; frame < 40; frame++) {
          await tester.pump(glassPumpStep);
          final at = tester.getCenter(find.byKey(_middle));
          expect((at.dx - last).abs(), lessThan(54 / 4));
          expect(await _isRed(tester, at), isTrue);
          last = at.dx;
        }
        expect((last - from).abs(), moreOrLessEquals(54, epsilon: 1));
        await tester.settleMotion();
      }
    });
  }
}
