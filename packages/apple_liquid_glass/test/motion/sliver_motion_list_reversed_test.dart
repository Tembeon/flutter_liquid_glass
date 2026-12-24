import 'dart:math' as math;

import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/frames.dart';

const _spring = Spring.response(0.4);

/// A list of rows, 20 deep until one is resized, in a view 100 deep that runs
/// in [direction].
class const _List({
  required final List<int> ids,
  required final AxisDirection direction,
  final ScrollController? controller,
  final bool beforeCenter = false,
  super.key,
}) extends StatefulWidget {
  @override
  State<_List> createState() => _ListState();
}

class _ListState() extends State<_List> {
  late List<int> ids = widget.ids;
  final Map<int, double> depths = {};
  final List<int> taps = [];

  void change(List<int> next) => setState(() => ids = next);
  void resize(int id, double depth) => setState(() => depths[id] = depth);

  @override
  Widget build(BuildContext context) {
    final axis = axisDirectionToAxis(widget.direction);
    Widget deep(double depth, {Key? key}) => axis == Axis.vertical
        ? SizedBox(key: key, height: depth)
        : SizedBox(key: key, width: depth);
    const center = ValueKey('center');
    return Directionality(
      textDirection: widget.direction == AxisDirection.left
          ? TextDirection.rtl
          : TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox.square(
          dimension: 100,
          child: CustomScrollView(
            controller: widget.controller,
            scrollDirection: axis,
            reverse:
                widget.direction == AxisDirection.up && !widget.beforeCenter,
            center: widget.beforeCenter ? center : null,
            anchor: widget.beforeCenter ? 1 : 0,
            slivers: [
              SliverMotionList(
                ids: ids,
                itemBuilder: (context, id) => GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => taps.add(id),
                  child: deep(depths[id] ?? 20, key: ValueKey(id as int)),
                ),
              ),
              if (widget.beforeCenter)
                const SliverToBoxAdapter(key: center, child: SizedBox()),
            ],
          ),
        ),
      ),
    );
  }
}

/// Where each row in the tree starts, measured from the edge the view of
/// [direction] starts at.
Map<int, double> _starts(WidgetTester tester, AxisDirection direction) {
  final starts = <int, double>{};
  for (var id = 0; id < 300; id++) {
    final row = find.byKey(ValueKey(id));
    if (row.evaluate().isEmpty) continue;
    final rect = tester.getRect(row);
    starts[id] = switch (direction) {
      AxisDirection.down => rect.top,
      AxisDirection.up => 100 - rect.bottom,
      AxisDirection.right => rect.left,
      AxisDirection.left => 100 - rect.right,
    };
  }
  return starts;
}

List<int> _count(int n) => [for (var i = 0; i < n; i++) i];

void main() {
  for (final (name, direction, beforeCenter) in const [
    ('that grows up', AxisDirection.up, false),
    ('that reads from the right', AxisDirection.left, false),
    ('before the center of its view', AxisDirection.up, true),
  ]) {
    for (final (what, from, to) in const [
      ('a row arrives first', [0, 1, 2], [9, 0, 1, 2]),
      ('a row leaves', [0, 1, 2, 3], [0, 2, 3]),
      ('rows change places', [0, 1, 2, 3], [3, 1, 0, 2]),
      ('rows come, go and move', [0, 1, 2, 3], [8, 3, 0, 9, 2]),
      ('the last rows leave', [0, 1, 2, 3, 4], [0, 1, 2]),
    ]) {
      testWidgets('a list $name moves as one that grows down does, turned '
          'round, when $what', (tester) async {
        Future<List<Map<int, double>>> run(AxisDirection direction) async {
          final host = GlobalKey<_ListState>();
          await tester.pumpWidget(
            _List(
              key: host,
              ids: from,
              direction: direction,
              beforeCenter: beforeCenter && direction != AxisDirection.down,
            ),
          );
          withSpring(_spring, () => host.currentState!.change(to));
          final frames = <Map<int, double>>[];
          for (var i = 0; i < 60; i++) {
            await tester.pump(frame);
            frames.add(_starts(tester, direction));
          }
          expect(tester.binding.hasScheduledFrame, isFalse);
          return frames;
        }

        final down = await run(AxisDirection.down);
        final turned = await run(direction);
        for (var i = 0; i < down.length; i++) {
          expect(turned[i].keys, down[i].keys, reason: 'frame $i');
          for (final id in down[i].keys) {
            expect(
              turned[i][id],
              moreOrLessEquals(down[i][id]!, epsilon: 0.01),
              reason: 'row $id, frame $i',
            );
          }
        }
        expect(down[2], isNot(down.last), reason: 'it moved');
      });
    }
  }

  testWidgets('a row that slides in a list that grows up is hit where the '
      'list puts it', (tester) async {
    final host = GlobalKey<_ListState>();
    await tester.pumpWidget(
      _List(key: host, ids: const [0, 1, 2], direction: AxisDirection.up),
    );
    final list = host.currentState!;
    withSpring(_spring, () => list.change([9, 0, 1, 2]));
    await tester.pump(frame);
    for (final y in [90.0, 70.0, 50.0]) {
      await tester.tapAt(Offset(50, y));
    }
    expect(list.taps, [9, 0, 1]);
  });

  group('a reader who has scrolled away stays with the rows in view as', () {
    for (final (what, change) in <(String, List<int> Function(List<int>))>[
      ('a row arrives first', (ids) => [100, ...ids]),
      ('a row arrives before the view', (ids) => [...ids]..insert(3, 100)),
      (
        'more rows arrive than the list keeps ready',
        (ids) => [for (var i = 100; i < 160; i++) i, ...ids],
      ),
      ('the first row leaves', (ids) => [...ids]..removeAt(0)),
      ('rows before the view leave', (ids) => [...ids]..removeRange(1, 5)),
      (
        'rows arrive, leave and change places before the view',
        (ids) => [100, 4, 101, 0, ...ids.skip(5)],
      ),
    ]) {
      for (final animated in [true, false]) {
        testWidgets('$what${animated ? ', animated' : ''}', (tester) async {
          final scroll = ScrollController();
          addTearDown(scroll.dispose);
          final host = GlobalKey<_ListState>();
          await tester.pumpWidget(
            _List(
              key: host,
              ids: _count(60),
              direction: AxisDirection.up,
              controller: scroll,
            ),
          );
          scroll.jumpTo(205);
          await tester.pump();
          final list = host.currentState!;
          final before = _starts(tester, AxisDirection.up);
          expect(before[11], 15);
          final next = change(list.ids);
          animated
              ? withSpring(_spring, () => list.change(next))
              : list.change(next);
          for (var i = 0; i < 60; i++) {
            await tester.pump(frame);
            final now = _starts(tester, AxisDirection.up);
            for (var id = 10; id < 16; id++) {
              expect(
                now[id],
                moreOrLessEquals(before[id]!, epsilon: 0.01),
                reason: 'row $id, frame $i',
              );
            }
          }
          expect(tester.binding.hasScheduledFrame, isFalse);
          // The way back leads to the newest row, with nothing between.
          for (var i = 0; i < 400 && scroll.offset > 0; i++) {
            scroll.jumpTo(math.max(0, scroll.offset - 13));
            await tester.pump(frame);
          }
          await tester.pump(frame);
          expect(scroll.offset, 0);
          final now = _starts(tester, AxisDirection.up);
          for (var i = 0; i < 5; i++) {
            expect(now[next[i]], moreOrLessEquals(20.0 * i, epsilon: 0.01));
          }
        });
      }
    }

    testWidgets('a row before the view grows', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final host = GlobalKey<_ListState>();
      await tester.pumpWidget(
        _List(
          key: host,
          ids: _count(40),
          direction: AxisDirection.up,
          controller: scroll,
        ),
      );
      scroll.jumpTo(50);
      await tester.pump();
      final before = _starts(tester, AxisDirection.up);
      host.currentState!.resize(0, 47);
      await tester.pump(frame);
      expect(_starts(tester, AxisDirection.up)[3], before[3]);
      expect(scroll.offset, 77);
    });

    testWidgets('the rows in view still move from an earlier change', (
      tester,
    ) async {
      Future<List<double>> run({required bool arrives}) async {
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        final host = GlobalKey<_ListState>();
        await tester.pumpWidget(
          _List(
            key: host,
            ids: _count(40),
            direction: AxisDirection.up,
            controller: scroll,
          ),
        );
        scroll.jumpTo(100);
        await tester.pump();
        final list = host.currentState!;
        withSpring(_spring, () => list.change([...list.ids]..remove(7)));
        await pumpFrames(tester, 5);
        if (arrives) {
          withSpring(_spring, () => list.change([100, ...list.ids]));
        }
        final course = <double>[];
        for (var i = 0; i < 40; i++) {
          await tester.pump(frame);
          course.add(_starts(tester, AxisDirection.up)[8]!);
        }
        return course;
      }

      final still = await run(arrives: false);
      final arrived = await run(arrives: true);
      expect(still.first, isNot(closeTo(still.last, 1)), reason: 'it moves');
      for (var i = 0; i < still.length; i++) {
        expect(arrived[i], moreOrLessEquals(still[i], epsilon: 0.5));
      }
    });
  });

  testWidgets('a row that arrives during a fling does not hold the fling up', (
    tester,
  ) async {
    Future<List<double>> run({required bool arrives}) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final host = GlobalKey<_ListState>();
      await tester.pumpWidget(
        _List(
          key: host,
          ids: _count(200),
          direction: AxisDirection.up,
          controller: scroll,
        ),
      );
      scroll.jumpTo(100);
      await tester.pump();
      await tester.fling(
        find.byType(CustomScrollView),
        const Offset(0, 80),
        800,
      );
      await pumpFrames(tester, 6);
      final list = host.currentState!;
      if (arrives) withSpring(_spring, () => list.change([200, ...list.ids]));
      final course = <double>[];
      for (var i = 0; i < 20; i++) {
        await tester.pump(frame);
        course.add(scroll.offset - (arrives ? 20 : 0));
      }
      await tester.pumpAndSettle();
      return course;
    }

    final alone = await run(arrives: false);
    final arrived = await run(arrives: true);
    for (var i = 0; i < alone.length; i++) {
      expect(arrived[i], moreOrLessEquals(alone[i], epsilon: 2));
    }
    expect(alone.last - alone.first, greaterThan(50));
  });

  testWidgets('a reader whose rows in view all leave ends at the start of the '
      'list, and one past what is left at its end', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final host = GlobalKey<_ListState>();
    await tester.pumpWidget(
      _List(
        key: host,
        ids: _count(40),
        direction: AxisDirection.up,
        controller: scroll,
      ),
    );
    scroll.jumpTo(10);
    await tester.pump();
    final list = host.currentState!;
    withSpring(_spring, () => list.change([...list.ids]..removeRange(0, 6)));
    await untilRest(tester);
    expect(scroll.offset, 0);
    expect(_starts(tester, AxisDirection.up)[6], 0);
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pump();
    withSpring(_spring, () => list.change([38, 39]));
    await untilRest(tester);
    expect(scroll.offset, 0);
    expect(_starts(tester, AxisDirection.up), {38: 0.0, 39: 20.0});
  });

  for (final direction in AxisDirection.values) {
    testWidgets('rows put after the last of a list shorter than its view take '
        'touches where they show while the end of the list is on its way, '
        '${direction.name}', (tester) async {
      final host = GlobalKey<_ListState>();
      await tester.pumpWidget(
        _List(key: host, ids: const [0, 1], direction: direction),
      );
      withSpring(_spring, () => host.currentState!.change([0, 1, 2, 3]));
      await tester.pump();
      for (var i = 0; i < 3; i++) {
        await tester.pump(frame);
        for (final id in [1, 2, 3]) {
          await tester.tapAt(tester.getCenter(find.byKey(ValueKey(id))));
        }
        expect(host.currentState!.taps, [1, 2, 3], reason: 'frame $i');
        host.currentState!.taps.clear();
      }
    });
  }

  testWidgets('a row in view that goes to the start of the list as its end is '
      'still on its way takes the view along in one frame', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _List(
        ids: const [0, 1, 2, 3, 4, 5, 6, 7, 8],
        direction: AxisDirection.up,
        controller: controller,
      ),
    );
    final state = tester.state<_ListState>(find.byType(_List));
    state.resize(0, 21);
    await tester.pump();
    controller.jumpTo(80);
    await tester.pump();
    // What is left is 1 longer than the view, and drawn much longer.
    withSpring(_spring, () => state.change(const [0, 1, 2, 3, 4]));
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    expect(controller.offset, greaterThan(60));
    for (final first in [4, 3, 2]) {
      final others = [
        for (var i = 0; i < 5; i++)
          if (i != first) i,
      ];
      withSpring(_spring, () => state.change([first, ...others]));
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.takeException(), isNull, reason: '$first first');
    }
    await tester.pumpAndSettle();
    expect(controller.offset, inInclusiveRange(0, 1));
  });
}
