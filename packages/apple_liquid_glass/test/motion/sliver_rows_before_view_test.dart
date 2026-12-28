import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/scroll_cache.dart';
import 'fixtures/frames.dart';

const _view = 400.0;

/// Rows of 30 to 60 pt in two lists, the first of twelve, in a view 400 pt
/// tall.
class const _Page({
  required final ScrollController controller,
  required final double cache,
  required final bool reverse,
  super.key,
}) extends StatefulWidget {
  @override
  State<_Page> createState() => _PageState();
}

class _PageState() extends State<_Page> {
  List<int> first = [for (var id = 100; id < 112; id++) id];
  final List<int> second = [for (var id = 1000; id < 1080; id++) id];

  void change(List<int> next) => setState(() => first = next);

  static double heightOf(int id) => 30 + id * 7 % 31;

  Widget _row(BuildContext context, int id) =>
      SizedBox(key: ValueKey(id), height: heightOf(id));

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: 100,
        height: _view,
        child: CustomScrollView(
          controller: widget.controller,
          reverse: widget.reverse,
          scrollCacheExtent: scrollCache(widget.cache),
          slivers: [
            SliverMotionList(ids: first, itemBuilder: _row),
            SliverMotionList(ids: second, itemBuilder: _row),
          ],
        ),
      ),
    ),
  );
}

/// A list that lies before the view, all of it and past what the scroll view
/// keeps, holds none of its rows: whatever comes to it or leaves it, what shows
/// stays.
void main() {
  const twelve = [100, 101, 102, 103, 104, 105, 106, 107, 108, 109, 110, 111];
  final many = [for (var id = 200; id < 240; id++) id];

  Future<(_PageState, ScrollController)> open(
    WidgetTester tester, {
    required double cache,
    required bool reverse,
  }) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final page = GlobalKey<_PageState>();
    await tester.pumpWidget(
      _Page(key: page, controller: controller, cache: cache, reverse: reverse),
    );
    controller.jumpTo(1200 + cache);
    await tester.pump();
    return (page.currentState!, controller);
  }

  final rows = find.byWidgetPredicate(
    (widget) => widget is SizedBox && widget.key is ValueKey<int>,
  );

  Map<int, double> shown(WidgetTester tester) => {
    for (final row in rows.evaluate())
      if ((row.widget.key! as ValueKey<int>).value case final id)
        if (tester.getRect(find.byWidget(row.widget)) case final at
            when at.bottom > 0 && at.top < _view)
          id: at.top,
  };

  void expectSame(Map<int, double> now, Map<int, double> then) {
    expect(now.keys, unorderedEquals(then.keys));
    for (final MapEntry(key: id, value: top) in then.entries) {
      expect(now[id], moreOrLessEquals(top, epsilon: 0.01), reason: 'row $id');
    }
  }

  for (final cache in [0.0, 250.0, 700.0]) {
    for (final reverse in [false, true]) {
      final where = '${reverse ? 'reversed, ' : ''}$cache pt kept';
      for (final (what, next) in [
        ('forty rows come before the first', [...many, ...twelve]),
        ('forty rows come after the last', [...twelve, ...many]),
        (
          'forty rows come between',
          [
            ...twelve.take(5),
            ...many,
            ...twelve.skip(5),
          ],
        ),
        ('all but one leave', twelve.take(1).toList()),
        ('all leave', const <int>[]),
        ('forty others take their place', many),
      ]) {
        for (final spring in [Spring.smooth, null]) {
          final how = spring == null ? 'at once' : 'on a spring';

          testWidgets('$what $how, $where', (tester) async {
            final (page, controller) = await open(
              tester,
              cache: cache,
              reverse: reverse,
            );
            expect(find.byKey(const ValueKey(111)), findsNothing);
            final before = shown(tester);
            void change() => page.change(next);
            spring == null ? change() : withSpring(spring, change);
            for (var i = 0; i < 30; i++) {
              await tester.pump(frame);
              expectSame(shown(tester), before);
            }

            // Up through the rows that came, to the first of them.
            for (var i = 0; controller.offset > 0; i++) {
              expect(i, lessThan(200));
              final last = shown(tester);
              controller.jumpTo(
                (controller.offset - 37).clamp(0, double.infinity),
              );
              await tester.pump(frame);
              final rows = shown(tester);
              final step = {
                for (final id in rows.keys)
                  if (last[id] case final was?)
                    ((rows[id]! - was) * (reverse ? -1 : 1)).round(),
              };
              expect(step.length, lessThanOrEqualTo(1), reason: 'apart');
              if (controller.offset > 0) expect(step, anyOf({37}, isEmpty));
            }
            final top = shown(tester);
            final first = [...next, ...page.second].first;
            expect(
              top[first],
              moreOrLessEquals(
                reverse ? _view - _PageState.heightOf(first) : 0,
                epsilon: 0.01,
              ),
            );
          });
        }
      }

      testWidgets('forty rows come in the midst of a glide, $where', (
        tester,
      ) async {
        Future<List<Map<int, double>>> glide({required bool changes}) async {
          final (page, controller) = await open(
            tester,
            cache: cache,
            reverse: reverse,
          );
          controller.jumpTo(controller.offset + 900);
          await tester.pump();
          await tester.fling(
            find.byType(CustomScrollView),
            Offset(0, reverse ? -100 : 100),
            1500,
          );
          final frames = <Map<int, double>>[];
          for (var i = 0; i < 40; i++) {
            if (changes && i == 5) {
              withSpring(
                Spring.smooth,
                () => page.change([...many, ...twelve]),
              );
            }
            await tester.pump(frame);
            frames.add(shown(tester));
          }
          await tester.pumpWidget(const SizedBox());
          return frames;
        }

        final alone = await glide(changes: false);
        final changed = await glide(changes: true);
        expect(alone.first, isNot(alone.last));
        for (final (i, rows) in changed.indexed) {
          expectSame(rows, alone[i]);
        }
      });
    }
  }
}
