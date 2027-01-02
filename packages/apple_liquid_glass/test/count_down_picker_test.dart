import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/roboto.dart';

Widget _app(
  Widget child, {
  TextScaler textScaler = TextScaler.noScaling,
  TextDirection direction = TextDirection.ltr,
}) => MediaQuery(
  data: MediaQueryData(textScaler: textScaler),
  child: Directionality(
    textDirection: direction,
    child: Center(child: child),
  ),
);

/// Says [hour] for one hour, [hours] for more, and [minutes], and [hourLabel]
/// for the wheel of the hours.
final class const _Units(
  final String hour,
  final String hours,
  final String minutes, [
  @override final String hourLabel = 'Hour',
]) extends DefaultGlassLocalizations {
  @override
  String countDownHoursUnit(int hours) => hours == 1 ? hour : this.hours;

  @override
  String get countDownMinutesUnit => minutes;
}

class const _UnitsDelegate(final _Units units)
    extends LocalizationsDelegate<GlassLocalizations> {
  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<GlassLocalizations> load(Locale locale) => SynchronousFuture(units);

  @override
  bool shouldReload(_UnitsDelegate old) => old.units != units;
}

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
  setUpAll(() => loadRoboto('Roboto', ['Regular', 'Medium', 'Bold']));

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

  // Measured on the iOS 27.3 simulator: whatever the language's word, the
  // minutes and their unit stand 188.33 and 197.67 points in, and the hours'
  // word, where it is the widest, ends 158 in, its number 9.34 before it.
  testWidgets('the minutes stand in one place in every language, and the hours '
      'before their own word', (tester) async {
    for (final direction in TextDirection.values) {
      for (final units in const [
        _Units('hour', 'hours', 'min'),
        _Units('Stunde', 'Stunden', 'Min.'),
        _Units('timme', 'timmar', 'min'),
      ]) {
        ({double start, double end}) place(String text) {
          final picker = tester.getRect(find.byType(GlassCountDownPicker));
          final at = tester.getRect(find.text(text));
          return direction == TextDirection.ltr
              ? (start: at.left - picker.left, end: at.right - picker.left)
              : (start: picker.right - at.right, end: picker.right - at.left);
        }

        Future<void> show(int hours) async {
          await tester.pumpWidget(
            _app(
              Localizations(
                locale: const Locale('en'),
                delegates: [
                  _UnitsDelegate(units),
                  DefaultWidgetsLocalizations.delegate,
                ],
                child: Directionality(
                  textDirection: direction,
                  child: GlassTheme(
                    data: const GlassThemeData(fontFamily: 'Roboto'),
                    child: GlassCountDownPicker(
                      value: Duration(hours: hours, minutes: 45),
                      onChanged: (_) {},
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        final reason = '${units.hours}, ${direction.name}';
        await show(1);
        final one = place(units.hour).start;
        await show(12);
        final word = place(units.hours);
        expect(word.start, one, reason: reason);
        expect(word.end, moreOrLessEquals(158, epsilon: 0.01), reason: reason);
        // The band draws its number larger.
        expect(word.start - place('12').end, inInclusiveRange(4, 10));
        expect(place('45').start, greaterThan(158), reason: reason);
        expect(place('45').end, moreOrLessEquals(187, epsilon: 2));
        expect(
          place(units.minutes).start,
          moreOrLessEquals(197.67, epsilon: 0.01),
          reason: reason,
        );
      }
    }
  });

  // Measured on the iOS 27.3 simulator: where the number of the hours ends.
  // Its word has room for the minutes' and for the hour's whole name.
  for (final (language, units, end) in const [
    ('English', _Units('hour', 'hours', 'min'), 103.3),
    ('German', _Units('Std.', 'Std.', 'Min.', 'Stunde'), 91.3),
    ('Hungarian', _Units('óra', 'óra', 'perc', 'Óra'), 113.3),
  ]) {
    testWidgets('the hours end where they do in $language', (tester) async {
      Future<void> show(_Units units) async {
        await tester.pumpWidget(
          _app(
            Localizations(
              locale: const Locale('en'),
              delegates: [
                _UnitsDelegate(units),
                DefaultWidgetsLocalizations.delegate,
              ],
              child: GlassTheme(
                data: const GlassThemeData(fontFamily: 'Roboto'),
                child: GlassCountDownPicker(
                  value: const Duration(hours: 12, minutes: 45),
                  onChanged: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await show(units);
      final picker = tester.getTopLeft(find.byType(GlassCountDownPicker)).dx;
      final word = tester.getRect(find.text(units.hours));
      final minutes = tester.getRect(find.text(units.minutes));
      expect(word.left - 9.34 - picker, closeTo(end, 4));
      expect(word.right, lessThan(minutes.left));
      if (language == 'Hungarian') {
        expect(word.left - picker, closeTo(158 - minutes.width, 0.01));
      }

      await show(
        _Units(units.hour, units.hours, units.minutes, 'Hours ' * 9),
      );
      expect(tester.getRect(find.text('12')).left, greaterThan(picker + 9));
    });
  }

  testWidgets('the units stand beside the numbers, "hour" for one and '
      '"hours" for more, and a wheel at rest reports the duration', (
    tester,
  ) async {
    final picked = <Duration>[];
    var value = const Duration(hours: 1, minutes: 30);
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => GlassTheme(
            data: const GlassThemeData(fontFamily: 'Roboto'),
            child: GlassCountDownPicker(
              value: value,
              onChanged: (next) {
                picked.add(next);
                setState(() => value = next);
              },
            ),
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
