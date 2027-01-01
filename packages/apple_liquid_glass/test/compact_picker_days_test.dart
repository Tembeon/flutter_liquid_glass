import 'dart:ui' show Tristate;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _saturday = DateTime(2026, 10, 3, 9, 41);

/// A form with a day of delivery, which goes on the weekdays in [delivers].
class const _Form({
  required final Set<int> delivers,
  final GlassDatePickerMode mode = GlassDatePickerMode.date,
}) extends StatefulWidget {
  @override
  State<_Form> createState() => _FormState();
}

class _FormState() extends State<_Form> {
  late Set<int> _delivers = widget.delivers;
  DateTime value = _saturday;
  final List<DateTime> told = [];

  void deliverOn(Set<int> days) => setState(() => _delivers = days);

  bool _isDelivery(DateTime day) => _delivers.contains(day.weekday);

  @override
  Widget build(BuildContext context) => Align(
    alignment: const Alignment(0, -0.4),
    child: GlassCompactDatePicker(
      value: value,
      today: _saturday,
      mode: widget.mode,
      selectableDayPredicate: _isDelivery,
      onChanged: (picked) => setState(() {
        told.add(picked);
        value = picked;
      }),
    ),
  );
}

Future<_FormState> _show(WidgetTester tester, _Form form) async {
  GlassTestWindows.iPhone.apply(tester);
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFF000000),
      pageRouteBuilder: <T>(settings, builder) =>
          GlassPageRoute<T>(builder: builder, settings: settings),
      builder: (context, page) => GlassTestScope(child: page!),
      home: form,
    ),
  );
  return tester.state(find.byType(_Form));
}

Future<void> _pick(WidgetTester tester, int day) async {
  await tester.tap(find.text('$day'));
  await tester.settleMotion();
}

void main() {
  const weekend = {DateTime.saturday, DateTime.sunday};

  for (final mode in [
    GlassDatePickerMode.date,
    GlassDatePickerMode.dateAndTime,
  ]) {
    testWidgets('the open calendar of a ${mode.name} picker takes only the '
        'days its app allows, and reads the others as disabled', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final form = await _show(tester, _Form(delivers: weekend, mode: mode));
      await tester.tap(find.text('Oct 3, 2026'));
      await tester.settleMotion();
      Tristate enabled(String date) => tester
          .getSemantics(find.bySemanticsLabel(RegExp(date)))
          .flagsCollection
          .isEnabled;
      expect(enabled('October 15'), Tristate.isFalse);
      expect(enabled('October 17'), Tristate.isTrue);
      await _pick(tester, 15);
      expect(form.told, isEmpty);
      await _pick(tester, 17);
      expect(form.told, [DateTime(2026, 10, 17, 9, 41)]);
      handle.dispose();
    });
  }

  testWidgets('the open calendar follows the days its app allows, by the same '
      'function too', (tester) async {
    final form = await _show(tester, const _Form(delivers: weekend));
    await tester.tap(find.text('Oct 3, 2026'));
    await tester.settleMotion();
    form.deliverOn({DateTime.saturday, DateTime.thursday});
    await tester.settleMotion();
    await _pick(tester, 18);
    expect(form.told, isEmpty);
    await _pick(tester, 15);
    expect(form.told, [DateTime(2026, 10, 15, 9, 41)]);
  });

  testWidgets('a value on a day the app does not allow is told of before the '
      'calendar opens, and matters to no picker of a time', (tester) async {
    await _show(
      tester,
      const _Form(delivers: {DateTime.monday}, mode: GlassDatePickerMode.time),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await _show(tester, const _Form(delivers: {DateTime.monday}));
    expect(
      tester.takeException(),
      isAssertionError.having(
        (error) => error.message,
        'message',
        contains('must satisfy selectableDayPredicate'),
      ),
    );
  });
}
