import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/scroll_cache.dart';
import 'fixtures/frames.dart';

/// Rows that leave several lists of one scroll view at once, most of them from
/// before what shows: each list corrects the scroll as it is laid out, while
/// the others say how far it can go.
void main() {
  for (final (name, scrolled, filled, heights, changes) in const [
    (
      'nine rows, with the rest of the view filled',
      890.0,
      true,
      [
        [30, 70, 90, 70, 90, 70, 50, 50, 50, 90, 70],
        [90, 50, 70, 50, 50, 50, 70, 30],
      ],
      [
        (60, [0, 1, 2, 4, 5, 6, 7, 8, 101]),
      ],
    ),
    (
      'five rows, with the rest of the view filled',
      540.0,
      true,
      [
        [70, 90, 30, 90, 70, 30],
        [90, 30, 70, 90, 70, 30, 70, 50],
      ],
      [
        (60, [0, 1, 3, 4, 102]),
      ],
    ),
    (
      'three rows, the last two as the scroll goes back',
      50.0,
      false,
      [
        [70],
        [90, 90, 50, 50, 50, 50, 90, 70],
      ],
      [
        (12, [0]),
        (60, [100, 107]),
      ],
    ),
  ]) {
    for (final padding in [0.0, 10.0]) {
      for (final direction in AxisDirection.values) {
        testWidgets(
          '$name leave two lists${padding == 0 ? '' : ' in a padding'}, '
          '${direction.name}',
          (tester) async {
            final page = _Page(
              tester,
              direction: direction,
              padding: padding,
              filled: filled,
              heights: heights,
            );
            await page.start(scrolled: scrolled + 3 * padding);
            for (final (frames, leaving) in changes) {
              await page.leave(leaving, frames);
            }
          },
        );
      }
    }
  }
  for (final direction in AxisDirection.values) {
    testWidgets(
      'a list whose rows left moves the scroll no more once the app has '
      'scrolled far from it, ${direction.name}',
      (tester) async {
        final page = _Page(
          tester,
          direction: direction,
          padding: 0,
          filled: false,
          heights: [List.filled(20, 50), List.filled(8, 50)],
        );
        await page.start(scrolled: 1000);
        await page.leave([102, 103, 104, 105], 6);
        page._scroll.jumpTo(100);
        await tester.pump(frame);
        final stands = page._scroll.offset;
        for (var i = 0; i < 60; i++) {
          await tester.pump(frame);
          expect(tester.takeException(), isNull, reason: 'frame $i');
          expect(page._scroll.offset, stands, reason: 'frame $i');
        }
      },
    );
  }
}

const _view = 400.0;

class _Page(
  final WidgetTester tester, {
  required final AxisDirection direction,
  required final double padding,
  required final bool filled,
  required final List<List<int>> heights,
}) {
  final ScrollController _scroll = ScrollController();
  final Set<int> _gone = {};
  late StateSetter _set;

  bool get _vertical => axisDirectionToAxis(direction) == Axis.vertical;

  Future<void> start({required double scrolled}) async {
    addTearDown(_scroll.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox.square(
            dimension: _view,
            child: StatefulBuilder(
              builder: (context, set) {
                _set = set;
                return CustomScrollView(
                  controller: _scroll,
                  scrollDirection: axisDirectionToAxis(direction),
                  reverse: axisDirectionIsReversed(direction),
                  scrollCacheExtent: scrollCache(0),
                  slivers: [
                    for (var list = 0; list < heights.length; list++)
                      _padded(_list(list)),
                    if (filled)
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: SizedBox.square(dimension: 40),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
    _scroll.jumpTo(scrolled);
    await tester.pump(frame);
  }

  Widget _padded(Widget list) => padding == 0
      ? list
      : SliverPadding(
          padding: _vertical
              ? EdgeInsets.symmetric(vertical: padding)
              : EdgeInsets.symmetric(horizontal: padding),
          sliver: list,
        );

  Widget _list(int list) => SliverMotionList<int>(
    ids: [
      for (var row = 0; row < heights[list].length; row++)
        if (!_gone.contains(list * 100 + row)) list * 100 + row,
    ],
    itemBuilder: (context, id) {
      final height = heights[id ~/ 100][id % 100].toDouble();
      return SizedBox(
        key: ValueKey(id),
        width: _vertical ? null : height,
        height: _vertical ? height : null,
      );
    },
  );

  /// The rows [ids] leave, and those that stay go on from where they are in
  /// each of [frames].
  Future<void> leave(List<int> ids, int frames) async {
    var before = _starts();
    withSpring(Spring.smooth, () => _set(() => _gone.addAll(ids)));
    for (var i = 0; i < frames; i++) {
      await tester.pump(frame);
      expect(tester.takeException(), isNull);
      final now = _starts();
      for (final MapEntry(key: id, value: start) in now.entries) {
        final was = before[id];
        if (was == null) continue;
        expect(
          start,
          closeTo(was, 20),
          reason: 'row $id in frame $i\nbefore $before\nnow    $now',
        );
      }
      before = now;
    }
  }

  // Where the rows that stay and show start.
  Map<int, double> _starts() {
    final starts = <int, double>{};
    for (final element
        in find
            .byWidgetPredicate(
              (widget) => widget.key is ValueKey<int>,
              skipOffstage: false,
            )
            .evaluate()) {
      final id = (element.widget.key! as ValueKey<int>).value;
      final box = element.renderObject! as RenderBox;
      if (_gone.contains(id) || !box.attached || !box.hasSize) continue;
      final rect = box.localToGlobal(Offset.zero) & box.size;
      final (start, end) = switch (direction) {
        AxisDirection.down => (rect.top, rect.bottom),
        AxisDirection.up => (_view - rect.bottom, _view - rect.top),
        AxisDirection.right => (rect.left, rect.right),
        AxisDirection.left => (_view - rect.right, _view - rect.left),
      };
      if (end > 0 && start < _view) starts[id] = start;
    }
    return starts;
  }
}
