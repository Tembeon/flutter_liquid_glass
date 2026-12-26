// Every change of a few rows, at every place of a list, scrolled to its start,
// its middle, near its end and to it: what shows and stays is, in the frame of
// the change, where it was.

import 'dart:math' as math;

import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/frames.dart';

const _spring = Spring(duration: 0.4);
const _footer = -1;

final Map<String, List<int> Function(List<int> ids, int at, int count)>
_changes = {
  'leave': (ids, at, count) => [...ids]..removeRange(at, at + count),
  'come': (ids, at, count) => [
    ...ids.take(at),
    for (var i = 0; i < count; i++) 100 + i,
    ...ids.skip(at),
  ],
  'take the place of others': (ids, at, count) => [
    ...ids.take(at),
    for (var i = 0; i < count; i++) 100 + i,
    ...ids.skip(at + count),
  ],
};

final Map<String, double Function(double end)> _places = {
  'at its start': (_) => 0,
  'in its middle': (end) => (end / 2).roundToDouble(),
  'near its end': (end) => math.max(0, end - 17),
  'at its end': (end) => end,
};

void main() {
  for (final MapEntry(key: what, value: change) in _changes.entries) {
    for (final MapEntry(key: where, value: place) in _places.entries) {
      for (final reverse in [false, true]) {
        testWidgets(
          'rows that $what move none of the others in the frame '
          'they do so, in a ${reverse ? 'reversed ' : ''}list scrolled $where',
          (
            tester,
          ) async {
            for (final heights in const <List<double>>[
              [30],
              [12, 44, 26, 60, 18],
            ]) {
              for (final count in const [6, 14]) {
                for (var at = 0; at < count; at++) {
                  for (final rows in const [1, 2, 4]) {
                    if (at + rows > count) continue;
                    final scroll = ScrollController();
                    final list = GlobalKey<_ListState>();
                    await tester.pumpWidget(const SizedBox());
                    await tester.pumpWidget(
                      _List(
                        key: list,
                        controller: scroll,
                        count: count,
                        heights: heights,
                        reverse: reverse,
                      ),
                    );
                    // The end is a guess until its rows are laid out.
                    for (var i = 0; i < 2; i++) {
                      scroll.jumpTo(place(scroll.position.maxScrollExtent));
                      await tester.pump(frame);
                    }
                    await untilRest(tester);
                    final ids = list.currentState!.ids;
                    final next = change(ids, at, rows);
                    final was = _shown(tester);
                    withSpring(_spring, () => list.currentState!.change(next));
                    await tester.pump(frame);
                    final now = _drawn(tester);
                    for (final MapEntry(key: id, value: top) in was.entries) {
                      if (id != _footer && !next.contains(id)) continue;
                      expect(
                        now[id],
                        moreOrLessEquals(top, epsilon: 0.01),
                        reason: '$id of $count, $rows at $at, high $heights',
                      );
                    }
                    await untilRest(tester);
                    scroll.dispose();
                  }
                }
              }
            }
          },
        );
      }
    }
  }
}

Iterable<(int, RenderBox)> _boxes(WidgetTester tester) => [
  for (final element
      in find
          .byWidgetPredicate(
            (widget) => widget is SizedBox && widget.key is ValueKey<int>,
            skipOffstage: false,
          )
          .evaluate())
    if (element.renderObject case final RenderBox box
        when box.attached && box.hasSize)
      ((element.widget.key! as ValueKey<int>).value, box),
];

Map<int, double> _drawn(WidgetTester tester) => {
  for (final (id, box) in _boxes(tester)) id: box.localToGlobal(.zero).dy,
};

// Those of [_drawn] in the view. A footer out of it stands nowhere.
Map<int, double> _shown(WidgetTester tester) => {
  for (final (id, box) in _boxes(tester))
    if (id != _footer || _paints(box))
      if (box.localToGlobal(.zero).dy case final top
          when top < 100 && top + box.size.height > 0)
        id: top,
};

bool _paints(RenderObject box) {
  var parent = box.parent;
  while (parent is! RenderSliver) {
    parent = parent!.parent;
  }
  return parent.geometry!.visible;
}

class const _List({
  required final ScrollController controller,
  required final int count,
  required final List<double> heights,
  required final bool reverse,
  super.key,
}) extends StatefulWidget {
  @override
  State<_List> createState() => _ListState();
}

class _ListState() extends State<_List> {
  late List<int> ids = [for (var i = 0; i < widget.count; i++) i];

  void change(List<int> next) => setState(() => ids = next);

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Align(
      alignment: Alignment.topLeft,
      child: SizedBox.square(
        dimension: 100,
        child: CustomScrollView(
          controller: widget.controller,
          reverse: widget.reverse,
          physics: const ClampingScrollPhysics(),
          slivers: [
            const SliverToBoxAdapter(child: SizedBox(height: 40)),
            SliverMotionList(
              ids: ids,
              itemBuilder: (_, id) => SizedBox(
                key: ValueKey(id),
                height: widget.heights[id % widget.heights.length],
              ),
            ),
            const SliverToBoxAdapter(
              child: SizedBox(key: ValueKey(_footer), height: 10),
            ),
          ],
        ),
      ),
    ),
  );
}
