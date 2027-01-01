import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/scroll_cache.dart';
import 'fixtures/frames.dart';

void main() {
  for (final direction in AxisDirection.values) {
    for (final frames in [1, 3, 12]) {
      for (final to in [0.0, 100.0]) {
        testWidgets(
          'the app jumps to $to while the scroll is on its way back and lands '
          'there, $frames frames after rows left, ${direction.name}',
          (tester) async {
            final page = _Page(tester, [20, 8], direction: direction);
            await page.start();
            page.toEnd();
            await page.pump();
            page.leave(list: 1, rows: 4);
            await page.pump(frames);
            page.scroll.jumpTo(to);
            for (var i = 0; i < 60; i++) {
              await page.pump();
              expect(page.scroll.offset, to, reason: 'frame $i');
            }
          },
        );
      }
    }
  }

  testWidgets(
    'a page stays as long as it was where a jump takes the list whose '
    'rows leave out of view',
    (tester) async {
      final page = _Page(tester, [20, 30]);
      await page.start();
      page.toEnd();
      await page.pump();
      page.toEnd();
      await page.pump();
      page.leave(list: 1, rows: 3);
      await page.pump(4);
      final end = page.scroll.position.maxScrollExtent;
      page.scroll.jumpTo(0);
      await page.pump();
      expect(page.scroll.position.maxScrollExtent, closeTo(end, 30));
    },
  );

  // Pages of random lists and jumps, cut down to what the scroll view could not
  // lay out.
  for (final (:cache, :rows, :fills, :steps) in <_Case>[
    (
      cache: 250,
      rows: [17, 11, 36, 6],
      fills: true,
      steps: (page) async {
        page.toEnd();
        await page.pump(40);
        page.toEnd();
        await page.pump(12);
        page.scroll.jumpTo(2830);
        await page.pump(40);
        page.leave(list: 2, rows: 2);
        await page.pump(12);
        page.scroll.jumpTo(0);
        await page.pump(2);
      },
    ),
    (
      cache: 0,
      rows: [17, 31, 26, 5],
      fills: false,
      steps: (page) async {
        page.leave(list: 2, rows: 8);
        await page.pump(5);
        page.toEnd();
        await page.pump(5);
        page.leave(list: 2, rows: 4);
        await page.pump(12);
        page.toEnd();
        await page.pump(5);
        page.scroll.jumpTo(0);
        await page.pump(2);
      },
    ),
    (
      cache: 250,
      rows: [18, 19, 9],
      fills: false,
      steps: (page) async {
        page.toEnd();
        await page.pump();
        page.leave(list: 1, rows: 4);
        await page.pump(2);
        page.scroll.jumpTo(0);
        await page.pump();
      },
    ),
    (
      cache: 250,
      rows: [42, 40, 11],
      fills: false,
      steps: (page) async {
        page.toEnd();
        await page.pump();
        page.leave(list: 1, rows: 5);
        await page.pump(4);
        page.scroll.jumpTo(0);
        await page.pump(2);
      },
    ),
    (
      cache: 0,
      rows: [48, 14, 9],
      fills: false,
      steps: (page) async {
        page.toEnd();
        await page.pump();
        page.leave(list: 1, rows: 3);
        await page.pump();
        page.scroll.jumpTo(0);
        await page.pump(3);
        page.leave(list: 1, rows: 1);
        await page.pump(3);
      },
    ),
  ]) {
    testWidgets(
      'lists of $rows rows are laid out as the app jumps to the end while rows '
      'leave',
      (tester) async {
        final page = _Page(tester, rows, cache: cache, fills: fills);
        await page.start();
        await steps(page);
        page.toEnd();
        await page.pump(60);
        final position = page.scroll.position;
        expect(position.pixels, lessThan(position.maxScrollExtent + 0.5));
      },
    );
  }
}

typedef _Case = ({
  double cache,
  List<int> rows,
  bool fills,
  Future<void> Function(_Page page) steps,
});

class _Page(
  final WidgetTester tester,
  final List<int> rows, {
  final AxisDirection direction = .down,
  final double cache = 0,
  final bool fills = false,
}) {
  final ScrollController scroll = ScrollController();
  late List<List<int>> _lists;
  late StateSetter _set;

  Future<void> start() async {
    addTearDown(scroll.dispose);
    var next = 0;
    _lists = [
      for (final count in rows) [for (var row = 0; row < count; row++) next++],
    ];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: StatefulBuilder(
          builder: (context, set) {
            _set = set;
            return CustomScrollView(
              controller: scroll,
              scrollDirection: axisDirectionToAxis(direction),
              reverse: axisDirectionIsReversed(direction),
              scrollCacheExtent: scrollCache(cache),
              slivers: [
                for (final list in _lists)
                  SliverMotionList<int>(
                    ids: list,
                    itemBuilder: (_, id) =>
                        SizedBox.square(dimension: 20.0 + id * 37 % 5 * 20),
                  ),
                if (fills)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: SizedBox.square(dimension: 40),
                  ),
              ],
            );
          },
        ),
      ),
    );
    await pump();
  }

  /// The last [rows] of a list leave.
  void leave({required int list, required int rows}) => withSpring(
    Spring.smooth,
    () => _set(() {
      final ids = _lists[list];
      _lists = [..._lists]..[list] = ids.sublist(0, ids.length - rows);
    }),
  );

  void toEnd() => scroll.jumpTo(scroll.position.maxScrollExtent);

  Future<void> pump([int frames = 1]) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(frame);
      expect(tester.takeException(), isNull);
    }
  }
}
