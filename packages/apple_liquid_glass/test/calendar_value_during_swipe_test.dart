import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/device_time.dart';

void main() {
  Future<void> show(
    WidgetTester tester,
    DateTime value, {
    ValueChanged<DateTime>? months,
    bool covered = false,
  }) => tester.pumpWidget(
    GlassTestApp(
      home: TickerMode(
        enabled: !covered,
        child: Center(
          child: GlassDatePicker(
            value: value,
            onChanged: (_) {},
            onDisplayedMonthChanged: months,
          ),
        ),
      ),
    ),
  );

  late Duration Function() now;

  Future<TestGesture> swipe(WidgetTester tester, double by) async {
    now = pinDeviceTime(tester);
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(GlassDatePicker)) + const Offset(0, 40),
    );
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(Offset(by / 10, 0), timeStamp: now());
      await tester.pumpMotionFrames(1);
    }
    return finger;
  }

  for (final by in [-90.0, 90.0]) {
    for (final frames in [0, 4, 10]) {
      testWidgets("a value the app sets $frames frames after a swipe by $by is "
          'let go of, and while the month settles back, shows its month', (
        tester,
      ) async {
        final months = <DateTime>[];
        await show(tester, DateTime(2026, 10, 14), months: months.add);
        final finger = await swipe(tester, by);
        // Held still, so it goes back.
        for (var i = 0; i < 3; i++) {
          await tester.pumpMotionFrames(6);
          await finger.moveBy(Offset.zero, timeStamp: now());
        }
        await finger.up(timeStamp: now());
        await tester.pumpMotionFrames(frames);
        await show(tester, DateTime(2027, 5, 3), months: months.add);
        await tester.settleMotion();
        expect(find.text('May 2027'), findsOneWidget);
        expect(months, isEmpty);
      });
    }

    testWidgets('a value the app sets under a finger that swipes by $by shows '
        'its month, and the swipe goes on from there', (tester) async {
      await show(tester, DateTime(2026, 10, 14));
      final finger = await swipe(tester, by);
      await show(tester, DateTime(2027, 5, 3));
      await tester.pumpMotionFrames(1);
      expect(find.text('May 2027'), findsOneWidget);
      // Back to where it came down, and past it: no month was pulled out.
      await finger.moveBy(Offset(-by, 0), timeStamp: now());
      await tester.pumpMotionFrames(12);
      await finger.up(timeStamp: now());
      await tester.settleMotion();
      expect(find.text('May 2027'), findsOneWidget);
    });
  }

  testWidgets('a value the app sets while a swiped month comes in, or between '
      'two taps on an arrow, shows its month', (tester) async {
    await show(tester, DateTime(2026, 10, 14));
    final finger = await swipe(tester, -200);
    await finger.up(timeStamp: now());
    await tester.pumpMotionFrames(2);
    await show(tester, DateTime(2027, 5, 3));
    await tester.settleMotion();
    expect(find.text('May 2027'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Next month'));
    await tester.tap(find.bySemanticsLabel('Next month'));
    await tester.pumpMotionFrames(3);
    await show(tester, DateTime(2026, 1, 3));
    await tester.settleMotion();
    expect(find.text('January 2026'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Next month'));
    await tester.settleMotion();
    expect(find.text('February 2026'), findsOneWidget);
  });

  testWidgets('a value the app sets while a page covers a month that settles '
      'back shows its month', (tester) async {
    final months = <DateTime>[];
    await show(tester, DateTime(2026, 10, 14), months: months.add);
    final finger = await swipe(tester, -90);
    for (var i = 0; i < 3; i++) {
      await tester.pumpMotionFrames(6);
      await finger.moveBy(Offset.zero, timeStamp: now());
    }
    await finger.up(timeStamp: now());
    await tester.pumpMotionFrames(2);
    await show(
      tester,
      DateTime(2026, 10, 14),
      months: months.add,
      covered: true,
    );
    await tester.pump(const Duration(seconds: 3));
    await show(
      tester,
      DateTime(2027, 5, 3),
      months: months.add,
      covered: true,
    );
    await show(tester, DateTime(2027, 5, 3), months: months.add);
    await tester.settleMotion();
    expect(find.text('May 2027'), findsOneWidget);
    expect(months, isEmpty);
  });

  testWidgets('a calendar covered while a swiped month settles back shows its '
      'month in the first frame that shows it again', (tester) async {
    final months = <DateTime>[];
    final value = DateTime(2026, 10, 14);
    await show(tester, value, months: months.add);
    final finger = await swipe(tester, -90);
    for (var i = 0; i < 3; i++) {
      await tester.pumpMotionFrames(6);
      await finger.moveBy(Offset.zero, timeStamp: now());
    }
    await finger.up(timeStamp: now());
    await tester.pumpMotionFrames(2);
    await show(tester, value, months: months.add, covered: true);
    await tester.pump(const Duration(seconds: 3));
    for (var frame = 0; frame < 3; frame++) {
      await show(tester, value, months: months.add);
      expect(tester.takeException(), isNull, reason: 'frame $frame');
      expect(find.text('October 2026'), findsOneWidget);
      expect(
        find.text('31'),
        findsOneWidget,
        reason: 'October has 31 days and November 30: frame $frame',
      );
      await tester.pumpMotionFrames(1);
    }
    expect(months, isEmpty);
  });
}
