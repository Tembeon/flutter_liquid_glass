import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _leaving = [
  AppLifecycleState.inactive,
  AppLifecycleState.hidden,
  AppLifecycleState.paused,
];

/// The app away for [time], drawing nothing.
Future<void> _away(WidgetTester tester, Duration time) async {
  _leaving.forEach(tester.binding.handleAppLifecycleStateChanged);
  await tester.binding.delayed(time);
  [
    ..._leaving.reversed.skip(1),
    AppLifecycleState.resumed,
  ].forEach(tester.binding.handleAppLifecycleStateChanged);
}

void main() {
  group('a calendar with no day given as today', () {
    late DateTime start;
    late DateTime tomorrow;
    late Set<DateTime> today;

    Future<void> pump(WidgetTester tester) async {
      start = DateTime.now();
      tomorrow = DateTime(start.year, start.month, start.day + 1);
      today = {};
      final look = GlassDatePickerStyle(
        dayBuilder: (context, details) {
          (details.isToday ? today.add : today.remove)(details.date);
          return SizedBox.fromSize(size: details.size);
        },
      );
      await tester.pumpWidget(
        GlassTestApp(
          home: Center(
            child: GlassDatePicker(
              value: tomorrow,
              onChanged: (_) {},
              style: look,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(today, tomorrow.month == start.month ? hasLength(1) : isEmpty);
      today.clear();
    }

    testWidgets('moves it on at midnight', (tester) async {
      await pump(tester);
      await tester.binding.delayed(
        tomorrow.difference(start) + const Duration(seconds: 1),
      );
      expect(tester.binding.hasScheduledFrame, isTrue);
      await tester.pump();
      expect(today, {tomorrow});
      await tester.expectFramesRest();
      today.clear();
      await tester.binding.delayed(const Duration(days: 1));
      await tester.pump();
      final after = DateTime(tomorrow.year, tomorrow.month, tomorrow.day + 1);
      expect(today, after.month == tomorrow.month ? {after} : isEmpty);
    });

    testWidgets('moves it on as the app comes back after midnight', (
      tester,
    ) async {
      await pump(tester);
      await _away(
        tester,
        tomorrow.difference(start) + const Duration(seconds: 1),
      );
      await tester.pump();
      expect(today, {tomorrow});
    });
  });

  testWidgets('a progress over a time stands where that time is once the app '
      'comes back, though the motion clock stood still as the device slept', (
    tester,
  ) async {
    // Android's frame clock counts none of the device's sleep, as a clock a
    // test holds.
    final clock = ManualMotionClock();
    final now = DateTime.now();
    late GlassProgressViewDetails bar;
    await tester.pumpWidget(
      MotionClockScope(
        clock: clock,
        child: GlassTestApp(
          home: GlassProgressView.timer(
            start: now,
            end: now.add(const Duration(seconds: 1000)),
            countsDown: false,
            style: GlassProgressViewStyle(
              builder: (context, details) {
                bar = details;
                return const SizedBox(width: 300, height: 4);
              },
            ),
          ),
        ),
      ),
    );
    clock.advanceTo(100);
    expect(bar.fraction.value, moreOrLessEquals(0.1, epsilon: 0.01));
    await _away(tester, const Duration(seconds: 500));
    expect(bar.fraction.value, moreOrLessEquals(0.5, epsilon: 0.01));
    clock.advanceTo(300);
    expect(bar.fraction.value, moreOrLessEquals(0.7, epsilon: 0.01));
  });
}
