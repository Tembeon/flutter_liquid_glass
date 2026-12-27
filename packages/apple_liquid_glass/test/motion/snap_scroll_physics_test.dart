import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/frames.dart';

const _extent = 60.0;

void main() {
  late ScrollController scroll;

  setUp(() => scroll = ScrollController(initialScrollOffset: 20 * _extent));
  tearDown(() => scroll.dispose());

  Widget strip({
    ScrollPhysics physics = const SnapScrollPhysics(
      extent: _extent,
      parent: BouncingScrollPhysics(),
    ),
    TextDirection direction = TextDirection.ltr,
    int count = 60,
    double tail = 0,
  }) => Directionality(
    textDirection: direction,
    child: ListView.builder(
      controller: scroll,
      scrollDirection: Axis.horizontal,
      physics: physics,
      padding: EdgeInsetsDirectional.only(end: 800 - _extent + tail),
      itemExtent: _extent,
      itemCount: count,
      itemBuilder: (context, index) => Text('$index'),
    ),
  );

  Matcher restsOnAnItem() => predicate<double>(
    (offset) => (offset / _extent - (offset / _extent).round()).abs() < 1e-6,
    'rests on an item',
  );

  testWidgets('a throw goes about as far as in a list and rests on an item', (
    tester,
  ) async {
    for (final direction in TextDirection.values) {
      for (final speed in [250.0, 800.0, 2000.0, -900.0]) {
        Future<double> thrown(ScrollPhysics physics) async {
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            strip(physics: physics, direction: direction),
          );
          scroll.jumpTo(20 * _extent);
          await tester.fling(
            find.byType(ListView),
            Offset(speed.isNegative ? 50 : -50, 0),
            speed.abs(),
          );
          await untilRest(tester);
          return scroll.offset;
        }

        final free = await thrown(const BouncingScrollPhysics());
        final snapped = await thrown(
          const SnapScrollPhysics(
            extent: _extent,
            parent: BouncingScrollPhysics(),
          ),
        );
        expect(snapped, restsOnAnItem(), reason: '$speed $direction');
        expect(
          snapped,
          closeTo(free, _extent / 2 + 8),
          reason: '$speed $direction',
        );
      }
    }
  });

  testWidgets('it leaves the finger at the speed of the finger', (
    tester,
  ) async {
    await tester.pumpWidget(strip());
    await tester.fling(find.byType(ListView), const Offset(-60, 0), 1200);
    final from = scroll.offset;
    await tester.pump();
    await tester.pump(frame);
    expect(scroll.offset - from, inInclusiveRange(12, 20));
    await untilRest(tester);
  });

  testWidgets('let go at rest it goes to the nearer item', (tester) async {
    await tester.pumpWidget(strip());
    for (final (drag, items) in [(25.0, 20), (35.0, 21), (-130.0, 19)]) {
      final from = scroll.offset;
      final hand = await tester.startGesture(const Offset(400, 100));
      await hand.moveBy(Offset(drag.isNegative ? 18.1 : -18.1, 0));
      await hand.moveBy(Offset(-drag, 0));
      await tester.pump(const Duration(seconds: 1));
      await hand.moveBy(Offset.zero);
      await tester.pump(const Duration(seconds: 1));
      await hand.up();
      await untilRest(tester);
      expect(scroll.offset, items * _extent, reason: '$drag from $from');
    }
  });

  testWidgets('it can be caught on the way, and thrown again', (tester) async {
    await tester.pumpWidget(strip());
    await tester.fling(find.byType(ListView), const Offset(-60, 0), 2500);
    await pumpFrames(tester, 6);
    final hand = await tester.startGesture(const Offset(400, 100));
    await tester.pump(frame);
    final caught = scroll.offset;
    await pumpFrames(tester, 5);
    expect(scroll.offset, caught);
    await hand.up();
    await untilRest(tester);
    expect(scroll.offset, restsOnAnItem());
    expect(scroll.offset, closeTo(caught, _extent / 2 + 0.01));
  });

  testWidgets('the ends are places to rest, though no item ends there', (
    tester,
  ) async {
    await tester.pumpWidget(strip(tail: 20));
    await tester.fling(find.byType(ListView), const Offset(-300, 0), 9000);
    await untilRest(tester);
    await tester.fling(find.byType(ListView), const Offset(-300, 0), 9000);
    await untilRest(tester);
    expect(scroll.offset, scroll.position.maxScrollExtent);
    expect(scroll.offset, isNot(restsOnAnItem()));
    scroll.jumpTo(100);
    await tester.fling(find.byType(ListView), const Offset(200, 0), 5000);
    await untilRest(tester);
    expect(scroll.offset, 0);
  });

  testWidgets('after a mouse wheel it goes to the nearer item', (tester) async {
    await tester.pumpWidget(strip());
    final mouse = TestPointer(1, PointerDeviceKind.mouse)
      ..hover(const Offset(400, 100));
    await tester.sendEventToBinding(mouse.scroll(const Offset(100, 0)));
    await untilRest(tester);
    expect(scroll.offset, 22 * _extent);
  });

  testWidgets('a step of a mouse wheel of any length leaves the item, one way '
      'and the other, and steps on its way add nothing', (tester) async {
    for (final direction in TextDirection.values) {
      await tester.pumpWidget(strip(direction: direction));
      final mouse = TestPointer(1, PointerDeviceKind.mouse)
        ..hover(const Offset(400, 100));
      final sign = direction == TextDirection.rtl ? -1.0 : 1.0;
      Future<double> turned(List<double> steps) async {
        for (final step in steps) {
          await tester.sendEventToBinding(mouse.scroll(Offset(step * sign, 0)));
          await tester.pump(frame);
        }
        await untilRest(tester);
        return scroll.offset / _extent;
      }

      scroll.jumpTo(20 * _extent);
      await untilRest(tester);
      expect(await turned([5]), 21);
      expect(await turned([-5]), 20);
      expect(await turned([_extent + 1]), 21, reason: 'a step just past one');
      expect(await turned([for (var i = 0; i < 6; i++) 2]), 22);
      expect(await turned([5, -20]), 22, reason: 'turned back on its way');
      scroll.jumpTo(5 * _extent);
      await untilRest(tester);
      expect(await turned([5]), 6, reason: 'after a jump');
    }
  });

  testWidgets('steps close after each other rest where they add up to', (
    tester,
  ) async {
    // Rows of any height: the end moves as they are built.
    Widget rows(ScrollPhysics physics) => Directionality(
      textDirection: TextDirection.ltr,
      child: ListView.builder(
        controller: scroll,
        physics: physics,
        itemCount: 60,
        itemBuilder: (context, index) =>
            SizedBox(height: 30.0 + index * 37 % 70),
      ),
    );
    const snap = SnapScrollPhysics(extent: _extent);
    final mouse = TestPointer(1, PointerDeviceKind.trackpad)
      ..hover(const Offset(400, 100));
    for (final (along, view) in [
      (Axis.horizontal, strip(physics: snap)),
      (Axis.vertical, rows(snap)),
    ]) {
      await tester.pumpWidget(view);
      Future<double> scrolled(double by, {int steps = 40}) async {
        scroll.jumpTo(20 * _extent);
        await untilRest(tester);
        for (var i = 0; i < steps; i++) {
          await tester.sendEventToBinding(
            mouse.scroll(
              along == Axis.horizontal
                  ? Offset(by / steps, 0)
                  : Offset(0, by / steps),
            ),
          );
          await tester.pump(frame);
        }
        await untilRest(tester);
        return scroll.offset / _extent - 20;
      }

      expect(await scrolled(20), 1, reason: '$along');
      expect(await scrolled(5.3 * _extent), 5, reason: '$along');
      expect(await scrolled(5.6 * _extent), 6, reason: '$along');
      expect(await scrolled(-7.8 * _extent), -8, reason: '$along');
    }
  });

  testWidgets('a wheel turned again later goes on from where it rests', (
    tester,
  ) async {
    await tester.pumpWidget(strip());
    final mouse = TestPointer(1, PointerDeviceKind.mouse)
      ..hover(const Offset(400, 100));
    for (var i = 1; i <= 4; i++) {
      await tester.sendEventToBinding(mouse.scroll(const Offset(5, 0)));
      await untilRest(tester);
      expect(scroll.offset, (20 + i) * _extent);
      await tester.pump(const Duration(milliseconds: 150));
    }
  });

  testWidgets('a mouse wheel goes to the end of the content and back from it, '
      'though no item ends there', (tester) async {
    await tester.pumpWidget(strip(tail: 20));
    final mouse = TestPointer(1, PointerDeviceKind.mouse)
      ..hover(const Offset(400, 100));
    final end = scroll.position.maxScrollExtent;
    final last = (end / _extent).floor() * _extent;
    scroll.jumpTo(last);
    for (final (step, to) in [(5.0, end), (-5.0, last), (-5.0, last - 60)]) {
      await tester.sendEventToBinding(mouse.scroll(Offset(step, 0)));
      await untilRest(tester);
      expect(scroll.offset, to, reason: '$step');
    }
  });

  testWidgets('a finger let go at rest after a wheel goes to the nearer item', (
    tester,
  ) async {
    await tester.pumpWidget(strip());
    final mouse = TestPointer(1, PointerDeviceKind.mouse)
      ..hover(const Offset(400, 100));
    await tester.sendEventToBinding(mouse.scroll(const Offset(5, 0)));
    await untilRest(tester);
    expect(scroll.offset, 21 * _extent);
    final hand = await tester.startGesture(const Offset(400, 100));
    await hand.moveBy(const Offset(-18.1, 0));
    await hand.moveBy(const Offset(-20, 0));
    await tester.pump(const Duration(seconds: 1));
    await hand.moveBy(Offset.zero);
    await tester.pump(const Duration(seconds: 1));
    await hand.up();
    await untilRest(tester);
    expect(scroll.offset, 21 * _extent);
  });

  test('physics of one extent and way to slow down are equal', () {
    const physics = SnapScrollPhysics(extent: 60);
    expect(physics, const SnapScrollPhysics(extent: 60));
    expect(physics, isNot(const SnapScrollPhysics(extent: 61)));
    expect(
      physics.applyTo(const ClampingScrollPhysics()).parent,
      const ClampingScrollPhysics(),
    );
  });
}
