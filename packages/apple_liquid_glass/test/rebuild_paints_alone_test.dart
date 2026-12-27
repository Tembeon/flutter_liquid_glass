import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'paint_probe.dart';
import 'support/device_time.dart';

// A control in the layer of its page, built by an app that keeps its value:
// it builds again with each value a finger gives it.
class const _Page<T>(
  final T value,
  final Widget Function(T, ValueChanged<T>) control,
) extends StatefulWidget {
  @override
  State<_Page<T>> createState() => _PageState<T>();
}

class _PageState<T>() extends State<_Page<T>> {
  late T value = widget.value;
  int paints = 0;
  int builds = 0;
  late final _ground = PaintProbe(() => paints++);

  void again() => setState(() {});

  @override
  Widget build(BuildContext context) {
    builds++;
    return RepaintBoundary(
      child: CustomPaint(
        painter: _ground,
        child: Center(
          child: SizedBox(
            width: 320,
            child: widget.control(value, (to) => setState(() => value = to)),
          ),
        ),
      ),
    );
  }
}

Future<_PageState<T>> _pump<T>(
  WidgetTester tester,
  T value,
  Widget Function(T, ValueChanged<T>) control,
) async {
  GlassTestWindows.iPhone.apply(tester);
  await tester.pumpWidget(GlassTestApp(home: _Page<T>(value, control)));
  await tester.settleMotion();
  final page = tester.state<_PageState<T>>(find.byType(_Page<T>));
  page.again();
  await tester.settleMotion();
  return page;
}

void main() {
  for (final (name, control) in [
    (
      'a slider',
      (double value, ValueChanged<double> set) =>
          GlassSlider(value: value, onChanged: set),
    ),
    (
      'a slider with stops and labels',
      (double value, ValueChanged<double> set) => GlassSlider(
        value: value,
        ticks: 5,
        snapsToTicks: false,
        minimumValueLabel: const Text('-'),
        maximumValueLabel: const Text('+'),
        onChanged: set,
      ),
    ),
  ]) {
    testWidgets('the page around $name is not painted while a finger drags '
        'it and the app takes every value', (tester) async {
      final now = pinDeviceTime(tester);
      final page = await _pump(tester, 0.3, control);
      final box = tester.getRect(find.byType(GlassSlider));
      final finger = await tester.startGesture(
        Offset(box.left + box.width * 0.36, box.center.dy),
      );
      page
        ..paints = 0
        ..builds = 0;
      for (var i = 0; i < 30; i++) {
        await finger.moveBy(const Offset(3, 0), timeStamp: now());
        await tester.pump(glassPumpStep);
      }
      expect(page.builds, greaterThan(15));
      expect(page.paints, 0);
      await finger.up(timeStamp: now());
      await tester.settleMotion();
      expect(page.paints, 0);
    });
  }

  testWidgets('the page around a wheel is not painted while the wheel turns '
      'and the app takes each row it stops on', (tester) async {
    final now = pinDeviceTime(tester);
    final page = await _pump(
      tester,
      2,
      (int value, set) => GlassPicker(
        columns: [
          GlassPickerColumn(
            value: value,
            titles: const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
            onChanged: set,
          ),
        ],
      ),
    );
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(GlassPicker)),
    );
    page
      ..paints = 0
      ..builds = 0;
    for (var i = 0; i < 30; i++) {
      await finger.moveBy(const Offset(0, -3), timeStamp: now());
      await tester.pump(glassPumpStep);
    }
    await tester.pump(const Duration(milliseconds: 100));
    await finger.up(timeStamp: now());
    await tester.settleMotion();
    expect(page.value, isNot(2));
    expect(page.builds, greaterThan(0));
    expect(page.paints, 0);
  });

  for (final (name, control) in [
    (
      'a calendar',
      (DateTime value, ValueChanged<DateTime> set) =>
          GlassDatePicker(value: value, onChanged: set),
    ),
    (
      'the wheels of a time',
      (DateTime value, ValueChanged<DateTime> set) =>
          GlassTimePicker(value: value, onChanged: set),
    ),
    (
      'the wheels of a month',
      (DateTime value, ValueChanged<DateTime> set) =>
          GlassMonthYearPicker(value: value, onChanged: set),
    ),
    (
      'the wheels of a count-down',
      (DateTime value, ValueChanged<DateTime> set) => GlassCountDownPicker(
        value: Duration(hours: value.hour, minutes: value.minute),
        onChanged: (to) => set(DateTime(value.year).add(to)),
      ),
    ),
  ]) {
    testWidgets('$name whose app builds again with nothing changed paints '
        'nothing', (tester) async {
      final page = await _pump(tester, DateTime(2026, 6, 15, 9, 41), control);
      final work = await tester.watchFrameWork(() async {
        page.again();
        await tester.pump(glassPumpStep);
        await tester.pump(glassPumpStep);
      });
      expect(work.repainted, isEmpty, reason: '$work');
    });
  }
}
