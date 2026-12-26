import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _start = DateTime(2026, 10, 3, 9, 41);

/// Shows a compact picker whose app answers each value it is told with
/// [answer]: the value it shows from then on, or null to do nothing.
Future<void> _pump(
  WidgetTester tester,
  DateTime? Function(DateTime told) answer,
) {
  var value = _start;
  return tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFF000000),
      pageRouteBuilder: <T>(settings, builder) =>
          GlassPageRoute<T>(builder: builder, settings: settings),
      builder: (context, page) => GlassTestScope(child: page!),
      home: Align(
        alignment: const Alignment(0, -0.4),
        child: StatefulBuilder(
          builder: (context, setState) => GlassCompactDatePicker(
            value: value,
            mode: GlassDatePickerMode.dateAndTime,
            today: _start,
            onChanged: (told) {
              if (answer(told) case final next?) {
                setState(() => value = next);
              }
            },
          ),
        ),
      ),
    ),
  );
}

DateTime _day(WidgetTester tester) =>
    tester.widget<GlassDatePicker>(find.byType(GlassDatePicker)).value;

void main() {
  testWidgets("the open calendar goes back to its app's day where the app "
      'does not take the one picked', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final told = <DateTime>[];
    await _pump(tester, (value) {
      told.add(value);
      return null;
    });
    await tester.tap(find.text('Oct 3, 2026'));
    await tester.settleMotion();
    await tester.tap(find.text('15'));
    await tester.settleMotion();
    expect(told, [DateTime(2026, 10, 15, 9, 41)]);
    expect(_day(tester), _start);
    // The same day is a new choice again.
    await tester.tap(find.text('15'));
    await tester.settleMotion();
    expect(told, hasLength(2));
  });

  testWidgets("the open wheels go back to their app's time where the app "
      'does not take the one they rest on', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final told = <DateTime>[];
    await _pump(tester, (value) {
      told.add(value);
      return null;
    });
    await tester.tap(find.text('9:41 AM'));
    await tester.settleMotion();
    final wheels = find.byType(GlassTimePicker);
    await tester.timedDragFrom(
      tester.getCenter(find.byType(RawGlassWheel).first),
      const Offset(0, -70),
      const Duration(milliseconds: 300),
    );
    await tester.settleMotion();
    expect(told, hasLength(1));
    expect(told.single, isNot(_start));
    expect(tester.widget<GlassTimePicker>(wheels).value, _start);
    expect(find.text('9:41 AM'), findsOneWidget);
  });

  testWidgets('the open calendar shows a day its app takes, or the one it '
      'sets instead, and none between', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final picked = DateTime(2026, 10, 15, 9, 41);
    final other = DateTime(2026, 10, 20);
    for (final (answer, days) in [
      ((DateTime told) => told, [_start, picked]),
      ((DateTime told) => other, [_start, picked, other]),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, answer);
      await tester.tap(find.text('Oct 3, 2026'));
      await tester.settleMotion();
      final shown = [_day(tester)];
      await tester.tap(find.text('15'));
      for (var frame = 0; frame < 30; frame++) {
        await tester.pump(glassPumpStep);
        if (_day(tester) != shown.last) shown.add(_day(tester));
      }
      expect(shown, days);
    }
  });
}
