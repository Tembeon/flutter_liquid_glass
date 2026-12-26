import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/frames.dart';

const _box = Size(300, 200);

final class _Reader({final bool hovers = true}) {
  final List<String> log = [];
  final List<PointInteractionDetails> said = [];

  void _say(String what, PointInteractionDetails at) {
    said.add(at);
    final other = at.other;
    log.add(
      '$what ${at.position.dx.round()}'
      '${other == null ? '' : '-${other.dx.round()}'}',
    );
  }

  late final PointInteraction point = PointInteraction(
    hovers: hovers,
    onStart: (at) => _say('start', at),
    onUpdate: (at) => _say('at', at),
    onEnd: (at) => _say('end', at),
    onCancel: (t) => log.add('cancel'),
  );
}

Widget _region(List<Interaction> interactions, {bool scrolls = false}) {
  final region = InputRegion(
    interactions: interactions,
    child: SizedBox.fromSize(key: const Key('chart'), size: _box),
  );
  return Directionality(
    textDirection: TextDirection.ltr,
    child: scrolls
        ? ListView(
            children: [
              Align(child: region),
              const SizedBox(height: 2000),
            ],
          )
        : Align(alignment: Alignment.topLeft, child: region),
  );
}

void main() {
  Future<TestGesture> finger(WidgetTester tester, double x) =>
      tester.startGesture(Offset(x, 100));

  testWidgets('a finger that has rested points, and goes on pointing where it '
      'goes', (tester) async {
    final reader = _Reader();
    await tester.pumpWidget(_region([reader.point]));
    final hand = await finger(tester, 50);
    await tester.pump(const Duration(milliseconds: 190));
    expect(reader.log, isEmpty);
    await tester.pump(const Duration(milliseconds: 20));
    expect(reader.log, ['start 50']);
    expect(
      reader.said.single.time,
      closeTo(MotionClock.instance.frameTime - 0.01, 0.0001),
      reason: 'at its due time and not at the frame that ran it',
    );
    await hand.moveTo(const Offset(120, 100));
    await hand.up();
    expect(reader.log, ['start 50', 'at 120', 'end 120']);
  });

  testWidgets('a second finger makes it a span, whichever side it is on, and '
      'the first that lifts ends it as it was', (tester) async {
    final reader = _Reader();
    await tester.pumpWidget(_region([reader.point]));
    final one = await finger(tester, 150);
    await tester.pump(const Duration(milliseconds: 210));
    final two = await finger(tester, 60);
    await two.moveTo(const Offset(40, 100));
    await one.moveTo(const Offset(160, 100));
    expect(reader.log, ['start 150', 'at 150-60', 'at 150-40', 'at 160-40']);
    expect(reader.said.last.isSpan, isTrue);

    await one.up();
    expect(reader.log.last, 'end 160-40');
    await two.moveTo(const Offset(20, 100));
    await tester.pump(const Duration(seconds: 1));
    await two.up();
    expect(reader.log, hasLength(5), reason: 'the finger left points at none');

    final again = await finger(tester, 70);
    await tester.pump(const Duration(milliseconds: 210));
    expect(reader.log.last, 'start 70');
    await again.up();
  });

  testWidgets(
    'two that land together point after a rest, two that part pinch',
    (
      tester,
    ) async {
      final reader = _Reader();
      final scales = <double>[];
      for (final interactions in [
        () => [
          reader.point,
          PinchInteraction(onUpdate: (p) => scales.add(p.scale)),
        ],
        () => [
          PinchInteraction(onUpdate: (p) => scales.add(p.scale)),
          reader.point,
        ],
      ]) {
        reader.log.clear();
        scales.clear();
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(_region(interactions()));

        var one = await finger(tester, 100);
        var two = await finger(tester, 200);
        await tester.pump(const Duration(milliseconds: 210));
        expect(reader.log, ['start 100-200']);
        await two.moveTo(const Offset(260, 100));
        expect(scales, isEmpty, reason: 'the span has the fingers');
        await one.up();
        await two.up();

        reader.log.clear();
        one = await finger(tester, 100);
        two = await finger(tester, 200);
        await two.moveTo(const Offset(230, 100));
        await two.moveTo(const Offset(260, 100));
        expect(scales, isNotEmpty);
        await tester.pump(const Duration(milliseconds: 400));
        expect(reader.log, isEmpty);
        await one.up();
        await two.up();
      }
    },
  );

  testWidgets('in a scroll view a finger that moves on scrolls, and one that '
      'rested does not', (tester) async {
    final reader = _Reader();
    await tester.pumpWidget(_region([reader.point], scrolls: true));
    double top() => tester.getTopLeft(find.byKey(const Key('chart'))).dy;

    var hand = await tester.startGesture(const Offset(400, 100));
    await hand.moveBy(const Offset(0, -15));
    await hand.moveBy(const Offset(0, -15));
    await hand.moveBy(const Offset(0, -15));
    await tester.pump(const Duration(milliseconds: 400));
    expect(reader.log, isEmpty);
    expect(top(), lessThan(-10));
    await hand.up();
    await tester.pumpAndSettle();

    final rested = top();
    hand = await tester.startGesture(const Offset(400, 100));
    await tester.pump(const Duration(milliseconds: 210));
    await hand.moveBy(const Offset(0, -40));
    await tester.pump();
    expect(top(), rested);
    expect(reader.log, hasLength(2));
    await hand.up();
  });

  testWidgets('a mouse points where it rests and drags a span', (tester) async {
    final reader = _Reader();
    var clicks = 0;
    await tester.pumpWidget(
      _region([reader.point, PressInteraction(onTap: (_) => clicks++)]),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(700, 500));
    addTearDown(mouse.removePointer);
    await mouse.moveTo(const Offset(50, 100));
    await mouse.moveTo(const Offset(80, 100));
    expect(reader.log, ['start 50', 'at 80']);

    await mouse.down(const Offset(80, 100));
    await mouse.up();
    expect(clicks, 1);
    expect(reader.log, ['start 50', 'at 80'], reason: 'a click is no pointing');

    await mouse.down(const Offset(80, 100));
    await mouse.moveTo(const Offset(140, 100));
    await mouse.moveTo(const Offset(180, 100));
    await mouse.up();
    expect(reader.log.skip(2), ['at 80-140', 'at 80-180', 'end 80-180']);
    expect(clicks, 1);

    await mouse.moveTo(const Offset(190, 100));
    await mouse.moveTo(const Offset(700, 500));
    expect(reader.log.skip(5), ['start 190', 'end 190']);
  });

  testWidgets('a mouse alone says nothing where hovers is false', (
    tester,
  ) async {
    final reader = _Reader(hovers: false);
    await tester.pumpWidget(_region([reader.point]));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(700, 500));
    addTearDown(mouse.removePointer);
    await mouse.moveTo(const Offset(50, 100));
    expect(reader.log, isEmpty);
    await mouse.down(const Offset(50, 100));
    await mouse.up();
    expect(reader.log, ['start 50', 'end 50']);
  });

  testWidgets('it is told once when the region goes or the touch is taken, '
      'and points again after', (tester) async {
    final reader = _Reader();
    await tester.pumpWidget(_region([reader.point]));
    final one = await finger(tester, 50);
    await tester.pump(const Duration(milliseconds: 210));
    final two = await finger(tester, 90);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(reader.log, ['start 50', 'at 50-90', 'cancel']);
    await one.up();
    await two.up();

    await tester.pumpWidget(_region([reader.point]));
    final again = await finger(tester, 70);
    await tester.pump(const Duration(milliseconds: 210));
    expect(reader.log.last, 'start 70');
    await again.up();
    await untilRest(tester);
  });

  testWidgets('a third finger that lands before the rest is over leaves it '
      'be, and one that lands later changes nothing', (tester) async {
    final reader = _Reader();
    await tester.pumpWidget(_region([reader.point]));
    var hands = [
      for (final x in [50.0, 90.0, 130.0]) await finger(tester, x),
    ];
    await tester.pump(const Duration(milliseconds: 400));
    expect(reader.log, isEmpty);
    for (final hand in hands) {
      await hand.up();
    }
    hands = [
      for (final x in [50.0, 90.0]) await finger(tester, x),
    ];
    await tester.pump(const Duration(milliseconds: 210));
    hands.add(await finger(tester, 130));
    expect(reader.log, ['start 50-90']);
    for (final hand in hands) {
      await hand.up();
    }
    expect(reader.log, ['start 50-90', 'end 50-90']);
  });
}
