import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(
  Widget child, {
  TextScaler textScaler = TextScaler.noScaling,
}) => MediaQuery(
  data: MediaQueryData(textScaler: textScaler),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: Center(child: child),
  ),
);

// 64 points in 0.375 s turns a wheel by two rows (date picker test).
Future<void> _turnTwo(
  WidgetTester tester,
  Finder wheel, {
  bool up = true,
}) async {
  await tester.timedDrag(
    wheel,
    Offset(0, up ? -64 : 64),
    const Duration(milliseconds: 375),
    warnIfMissed: false,
  );
  await tester.pumpAndSettle(
    const Duration(milliseconds: 100),
    EnginePhase.sendSemanticsUpdate,
    const Duration(seconds: 10),
  );
}

void main() {
  test('a value shows floored to the interval, at least one interval and '
      'at most 23 hours and the last interval', () {
    Duration shown(int seconds, int interval) => GlassCountDownPicker.shownFor(
      Duration(seconds: seconds),
      minuteInterval: interval,
    );
    expect(shown(3725, 5), const Duration(hours: 1));
    expect(shown(86399, 5), const Duration(hours: 23, minutes: 55));
    expect(shown(100, 15), const Duration(minutes: 15));
    expect(shown(0, 1), const Duration(minutes: 1));
  });

  testWidgets('the band stands 9 points in from either side', (tester) async {
    await tester.pumpWidget(
      _app(
        GlassCountDownPicker(
          value: const Duration(hours: 1, minutes: 30),
          onChanged: (_) {},
        ),
      ),
    );
    Rect? band;
    expect(
      find.byType(GlassWheelFrame),
      paints..something((method, arguments) {
        band = switch (arguments.firstOrNull) {
          final Path path => path.getBounds(),
          final RSuperellipse shape => shape.outerRect,
          final RRect shape => shape.outerRect,
          _ => null,
        };
        return band != null;
      }),
    );
    expect(band!.left, moreOrLessEquals(9, epsilon: 0.01));
    expect(band!.width, moreOrLessEquals(302, epsilon: 0.01));
  });

  testWidgets('the units keep their size at every text size', (tester) async {
    await tester.pumpWidget(
      _app(
        GlassCountDownPicker(
          value: const Duration(hours: 1, minutes: 30),
          onChanged: (_) {},
        ),
        textScaler: const TextScaler.linear(3),
      ),
    );
    final unit = tester.renderObject<RenderParagraph>(find.text('hour'));
    expect(unit.textScaler.scale(17), 17);
  });

  testWidgets('a screen reader stops at the two wheels and at no unit', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        GlassCountDownPicker(
          value: const Duration(hours: 1, minutes: 30),
          onChanged: (_) {},
        ),
      ),
    );
    expect(
      [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          (node.label, node.value),
      ],
      [('Hour', '1'), ('Minute', '30')],
    );
    semantics.dispose();
  });

  testWidgets('the units stand beside the numbers, "hour" for one and '
      '"hours" for more, and a wheel at rest reports the duration', (
    tester,
  ) async {
    final picked = <Duration>[];
    var value = const Duration(hours: 1, minutes: 30);
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => GlassCountDownPicker(
            value: value,
            onChanged: (next) {
              picked.add(next);
              setState(() => value = next);
            },
          ),
        ),
      ),
    );
    final box = tester.getTopLeft(find.byType(GlassCountDownPicker));
    expect(
      tester.getSize(find.byType(GlassCountDownPicker)),
      const Size(320, 216),
    );
    final hour = tester.getTopLeft(find.text('hour')) - box;
    expect(hour.dx, moreOrLessEquals(112.67, epsilon: 0.01));
    expect(hour.dy, moreOrLessEquals(98.33, epsilon: 0.01));
    expect(
      tester.getTopLeft(find.text('min')).dx - box.dx,
      moreOrLessEquals(197.67, epsilon: 0.01),
    );
    final wheels = find.byType(ListWheelScrollView);
    await _turnTwo(tester, wheels.first);
    expect(picked, [const Duration(hours: 3, minutes: 30)]);
    expect(find.text('hours'), findsOneWidget);
  });

  testWidgets('wheels that stop on 0:00 report one interval and the minute '
      'wheel turns on to it', (tester) async {
    final picked = <Duration>[];
    await tester.pumpWidget(
      _app(
        GlassCountDownPicker(
          value: const Duration(minutes: 10),
          minuteInterval: 5,
          onChanged: picked.add,
        ),
      ),
    );
    await _turnTwo(tester, find.byType(ListWheelScrollView).last, up: false);
    expect(picked, [const Duration(minutes: 5)]);
  });

  testWidgets('a count of another interval stands on the value floored to it', (
    tester,
  ) async {
    Future<int> shownAt(int interval) async {
      await tester.pumpWidget(
        _app(
          GlassCountDownPicker(
            value: const Duration(hours: 1, minutes: 50),
            minuteInterval: interval,
            onChanged: (_) {},
          ),
        ),
      );
      await tester.pump();
      final wheel = tester.widget<ListWheelScrollView>(
        find.byType(ListWheelScrollView).last,
      );
      final row =
          (wheel.controller! as FixedExtentScrollController).selectedItem;
      return row % (60 ~/ interval) * interval;
    }

    expect(await shownAt(5), 50);
    expect(await shownAt(15), 45);
    expect(await shownAt(10), 50);
  });

  testWidgets('a drag on a unit turns the wheel of its column', (
    tester,
  ) async {
    var value = const Duration(hours: 1, minutes: 30);
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => GlassCountDownPicker(
            value: value,
            onChanged: (next) => setState(() => value = next),
          ),
        ),
      ),
    );
    await _turnTwo(tester, find.text('hour'));
    expect(value, const Duration(hours: 3, minutes: 30));
    await _turnTwo(tester, find.text('min'));
    expect(value, const Duration(hours: 3, minutes: 32));
  });

  final month = DateTime(2026, 3);
  for (final (name, picker) in <(String, Widget Function(VoidCallback))>[
    (
      'count-down',
      (told) => GlassCountDownPicker(
        value: const Duration(hours: 1, minutes: 30),
        onChanged: (_) => told(),
      ),
    ),
    (
      'time',
      (told) => GlassTimePicker(value: month, onChanged: (_) => told()),
    ),
    (
      'month',
      (told) => GlassMonthYearPicker(value: month, onChanged: (_) => told()),
    ),
  ]) {
    testWidgets('the $name wheels turn back to the value of an app that takes '
        'none, with no build of its own', (tester) async {
      var told = 0;
      await tester.pumpWidget(_app(picker(() => told++)));
      final wheel = find.byType(RawGlassWheel).first;
      int row() => tester.widget<RawGlassWheel>(wheel).value;
      final stood = row();
      await _turnTwo(tester, wheel);
      expect(told, 1);
      expect(row(), stood);
      final wheels = find.byType(ListWheelScrollView).first;
      final controller =
          tester.widget<ListWheelScrollView>(wheels).controller!
              as FixedExtentScrollController;
      expect(
        controller.selectedItem % tester.widget<RawGlassWheel>(wheel).itemCount,
        stood,
      );
    });
  }
}
