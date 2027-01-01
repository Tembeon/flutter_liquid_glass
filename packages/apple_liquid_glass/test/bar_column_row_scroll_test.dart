import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/duo_column.dart';

// The navigation row beside iPhone Duo's column of bars under a scroll, as
// captured on the iOS 27.3 simulator.

const _title = Key('title');

// Where the row has gone, and how far it goes.
const double _height = 58;

typedef _Row = ({double away, double shown});

_Row _rowOf(WidgetTester tester) {
  var shown = 1.0;
  final title = find.byKey(_title);
  tester.element(title).visitAncestorElements((element) {
    if (element.widget case MotionTransition(:final opacity?)) {
      shown *= opacity.value;
    }
    return true;
  });
  return (away: _resting - tester.getRect(title).top, shown: shown);
}

late double _resting;

Future<ScrollController> _pump(
  WidgetTester tester,
  DuoPose pose, {
  int rows = 60,
  Widget Function(ScrollController scroll)? list,
}) async {
  final scroll = ScrollController();
  addTearDown(scroll.dispose);
  await _show(tester, pose, scroll, rows: rows, list: list);
  _resting = tester.getRect(find.byKey(_title)).top;
  return scroll;
}

Future<void> _show(
  WidgetTester tester,
  DuoPose pose,
  ScrollController scroll, {
  required int rows,
  Widget Function(ScrollController scroll)? list,
}) async {
  pose.window.apply(tester);
  await tester.pumpWidget(
    duoApp(
      GlassPageScaffold(
        navigationBar: const GlassNavigationBar(
          largeTitle: Text('Inbox', key: _title),
        ),
        child:
            list?.call(scroll) ??
            ListView(
              controller: scroll,
              physics: const BouncingScrollPhysics(),
              children: [
                for (var i = 0; i < rows; i++)
                  SizedBox(height: 60, child: Text('Row $i')),
              ],
            ),
      ),
      pose,
    ),
  );
  await tester.settleMotion();
}

// A finger that has the content go by points: up for more than 0.
Future<TestGesture> _finger(WidgetTester tester) async {
  final gesture = await tester.startGesture(const Offset(200, 400));
  await gesture.moveBy(const Offset(0, -kDragSlopDefault));
  await tester.pump(glassPumpStep);
  return gesture;
}

Future<void> _scroll(
  WidgetTester tester,
  TestGesture finger,
  double by,
) async {
  for (var i = 0; i < 4; i++) {
    await finger.moveBy(Offset(0, -by / 4));
    await tester.pump(glassPumpStep);
  }
}

// Lifts a finger that rested, so that the content stands.
Future<void> _lift(WidgetTester tester, TestGesture finger) async {
  await tester.pump(const Duration(milliseconds: 200));
  await finger.moveBy(Offset.zero);
  await tester.pump(const Duration(milliseconds: 200));
  await finger.up();
  await tester.pump(glassPumpStep);
}

void main() {
  for (final pose in [duoCover, duoInner]) {
    testWidgets('the row comes back with the content wherever a finger turns, '
        'as it goes, and fades on all of its way, ${pose.window}', (
      tester,
    ) async {
      final scroll = await _pump(tester, pose);
      final finger = await _finger(tester);
      final start = scroll.offset;
      expect(_rowOf(tester).away, moreOrLessEquals(start));
      for (final by in [10.0, 25.0]) {
        await _scroll(tester, finger, by);
        final row = _rowOf(tester);
        expect(row.away, moreOrLessEquals(scroll.offset));
        expect(row.shown, moreOrLessEquals(1 - row.away / _height));
      }
      await _scroll(tester, finger, 400);
      expect(_rowOf(tester).away, _height);
      expect(_rowOf(tester).shown, 0);

      final deep = scroll.offset;
      for (var back = 10.0; back <= 50; back += 10) {
        await _scroll(tester, finger, -10);
        expect(scroll.offset, moreOrLessEquals(deep - back));
        final row = _rowOf(tester);
        expect(row.away, moreOrLessEquals(_height - back));
        expect(row.shown, moreOrLessEquals(back / _height));
      }
      await _scroll(tester, finger, -40);
      expect(_rowOf(tester), (away: 0.0, shown: 1.0));
      await _scroll(tester, finger, 12);
      expect(_rowOf(tester).away, moreOrLessEquals(12));
      await finger.up();
      await tester.settleMotion();
    });
  }

  for (final (by, ends) in [
    (14.0, 0.0),
    (15.0, _height),
    (-14.0, _height),
    (-18.3, 0.0),
  ]) {
    testWidgets('a row let go $by points on its way ends $ends away, the '
        'content standing', (tester) async {
      final scroll = await _pump(tester, duoCover);
      final finger = await _finger(tester);
      await _scroll(tester, finger, 400);
      if (by > 0) await _scroll(tester, finger, -100);
      await _scroll(tester, finger, by);
      final let = _rowOf(tester).away;
      expect(let, moreOrLessEquals(by > 0 ? by : _height + by, epsilon: 0.1));
      final offset = scroll.offset;
      await _lift(tester, finger);
      const omega = 2 * math.pi / 0.35;
      double left(double t) =>
          (let - ends).abs() * (1 + omega * t) * math.exp(-omega * t);
      final start = tester.binding.clock.now();
      final from = (_rowOf(tester).away - ends).abs();
      expect(from, moreOrLessEquals((let - ends).abs(), epsilon: 1));
      for (var i = 0; i < 20; i++) {
        await tester.pump(glassPumpStep);
        final t =
            tester.binding.clock.now().difference(start).inMicroseconds / 1e6;
        final now = (_rowOf(tester).away - ends).abs();
        expect(now, inInclusiveRange(left(t + 0.02) - 0.1, left(t) + 0.1));
      }
      await tester.settleMotion();
      expect(_rowOf(tester).away, ends);
      expect(_rowOf(tester).shown, 1 - ends / _height);
      expect(scroll.offset, offset);
    });
  }

  testWidgets('the row stands whole at the start of the content, also after it '
      'went on by itself near there', (tester) async {
    final scroll = await _pump(tester, duoCover);
    var finger = await _finger(tester);
    await _scroll(tester, finger, 20 - scroll.offset);
    await _lift(tester, finger);
    await tester.settleMotion();
    expect(scroll.offset, moreOrLessEquals(20));
    expect(_rowOf(tester).away, _height);

    finger = await tester.startGesture(const Offset(200, 300));
    await finger.moveBy(const Offset(0, kDragSlopDefault));
    await tester.pump(glassPumpStep);
    var away = _height;
    while (scroll.offset > 0) {
      expect(_rowOf(tester).away, lessThanOrEqualTo(away));
      away = _rowOf(tester).away;
      await finger.moveBy(const Offset(0, 4));
      await tester.pump(glassPumpStep);
    }
    expect(_rowOf(tester).away, 0);
    await finger.up();
    await tester.settleMotion();
    expect(_rowOf(tester), (away: 0.0, shown: 1.0));
  });

  testWidgets('content that springs back from its end, or is laid out anew, '
      'brings no row back', (tester) async {
    final scroll = await _pump(tester, duoCover, rows: 30);
    await tester.fling(find.text('Row 5'), const Offset(0, -300), 6000);
    var past = 0.0;
    for (var i = 0; i < 240; i++) {
      await tester.pump(glassPumpStep);
      past = math.max(past, scroll.offset - scroll.position.maxScrollExtent);
    }
    expect(past, greaterThan(20));
    await tester.settleMotion();
    expect(scroll.offset, scroll.position.maxScrollExtent);
    expect(_rowOf(tester).away, _height);

    await _show(tester, duoCover, scroll, rows: 20);
    expect(scroll.offset, scroll.position.maxScrollExtent);
    expect(_rowOf(tester).away, _height);
    await _show(tester, duoCover, scroll, rows: 2);
    expect(scroll.offset, 0);
    expect(_rowOf(tester), (away: 0.0, shown: 1.0));
  });

  testWidgets('over scrolled content the row has the edge effect of a bar, as '
      'strong as it shows of the row', (tester) async {
    final scroll = await _pump(tester, duoCover);
    GlassScrollEdgeDetails edge() => tester
        .widget<GlassScrollEdgeBand>(
          find.byWidgetPredicate(
            (widget) =>
                widget is GlassScrollEdgeBand &&
                widget.details.edge == AxisDirection.up,
          ),
        )
        .details;
    double presence() => edge().presence.value;
    final finger = await _finger(tester);
    await _scroll(tester, finger, 20 - scroll.offset);
    expect(presence(), 0);
    await _scroll(tester, finger, 400);
    await tester.settleMotion();
    expect(presence(), 0);
    for (var back = 10.0; back <= 50; back += 10) {
      await _scroll(tester, finger, -10);
      expect(edge().strength!.value, moreOrLessEquals(back / _height));
    }
    await _scroll(tester, finger, -20);
    await tester.settleMotion();
    expect((presence(), edge().strength!.value), (1, 1));
    await finger.up();
    await tester.settleMotion();
    scroll.jumpTo(0);
    await tester.settleMotion();
    expect(presence(), 0);
  });

  testWidgets('a bar and a header under the row go and come with it', (
    tester,
  ) async {
    const filters = Key('filters');
    const header = Key('header');
    final scroll = await _pump(
      tester,
      duoCover,
      list: (scroll) => GlassSafeAreaBar(
        edge: AxisDirection.up,
        bar: const SizedBox(key: filters, height: 40),
        child: CustomScrollView(
          controller: scroll,
          slivers: [
            GlassPinnedSection(
              header: const SizedBox(key: header, height: 30),
              slivers: [
                SliverList.builder(
                  itemCount: 60,
                  itemBuilder: (context, i) => const SizedBox(height: 60),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    final bar = tester.getRect(find.byKey(filters)).top;
    void holds() {
      final under = tester.getRect(find.byKey(filters));
      expect(under.top, moreOrLessEquals(bar - _rowOf(tester).away));
      expect(
        tester.getRect(find.byKey(header)).top,
        moreOrLessEquals(under.bottom),
      );
    }

    holds();
    final finger = await _finger(tester);
    holds();
    for (final by in [10.0, 25.0, 300.0, -10.0, -25.0]) {
      await _scroll(tester, finger, by);
      holds();
    }
    expect(_rowOf(tester).away, moreOrLessEquals(_height - 35));
    await _lift(tester, finger);
    for (var i = 0; i < 30; i++) {
      await tester.pump(glassPumpStep);
      holds();
    }
    expect(_rowOf(tester).away, moreOrLessEquals(0, epsilon: 0.5));
    scroll.jumpTo(0);
    await tester.settleMotion();
    holds();
  });

  testWidgets('a drag that is over within a frame moves the row too', (
    tester,
  ) async {
    await _pump(tester, duoCover);
    await tester.drag(find.text('Row 5'), const Offset(0, -300));
    await tester.settleMotion();
    expect(_rowOf(tester), (away: _height, shown: 0.0));
    await tester.drag(find.text('Row 9'), const Offset(0, 100));
    await tester.settleMotion();
    expect(_rowOf(tester), (away: 0.0, shown: 1.0));
  });

  testWidgets('a scroll of the app moves the row as a finger does', (
    tester,
  ) async {
    final scroll = await _pump(tester, duoCover);
    scroll.jumpTo(900);
    await tester.settleMotion();
    expect(_rowOf(tester).away, _height);
    scroll.jumpTo(700);
    await tester.settleMotion();
    expect(_rowOf(tester).away, 0);
    scroll.jumpTo(710);
    await tester.settleMotion();
    expect(_rowOf(tester).away, 0);
    scroll.jumpTo(900);
    await tester.settleMotion();
    scroll.jumpTo(0);
    await tester.settleMotion();
    expect(_rowOf(tester), (away: 0.0, shown: 1.0));
  });
}
