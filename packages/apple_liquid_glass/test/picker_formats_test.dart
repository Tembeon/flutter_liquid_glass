import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// Strings that replace the digits alone, as for Egypt.
class const _ArabicDigits() extends DefaultGlassLocalizations {
  @override
  String formatDigits(int number, {int minimumDigits = 1}) =>
      String.fromCharCodes([
        for (final digit
            in super
                .formatDigits(number, minimumDigits: minimumDigits)
                .codeUnits)
          digit - 0x30 + 0x0660,
      ]);
}

// Thailand's calendar, 543 years ahead.
class const _BuddhistYears() extends DefaultGlassLocalizations {
  @override
  String yearName(int year) => formatDigits(year + 543);
}

class const _Strings(final GlassLocalizations strings)
    extends LocalizationsDelegate<GlassLocalizations> {
  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<GlassLocalizations> load(Locale locale) => SynchronousFuture(strings);

  @override
  bool shouldReload(_Strings old) => strings != old.strings;
}

Widget _app(
  Widget child,
  GlassLocalizations strings, {
  String? fontFamily,
}) => WidgetsApp(
  color: const Color(0xFF000000),
  localizationsDelegates: [
    _Strings(strings),
    DefaultWidgetsLocalizations.delegate,
  ],
  builder: (context, _) => GlassTestScope(
    theme: GlassThemeData(fontFamily: fontFamily),
    child: Center(child: child),
  ),
);

final _value = DateTime(2026, 9, 23, 15, 7);

void main() {
  group("a locale's own digits", () {
    testWidgets('number the days of a calendar', (tester) async {
      await tester.pumpWidget(
        _app(
          GlassDatePicker(value: _value, onChanged: (_) {}),
          const _ArabicDigits(),
        ),
      );
      expect(find.text('٢٣'), findsOneWidget);
      expect(find.text('23'), findsNothing);
      expect(find.text('September ٢٠٢٦'), findsOneWidget);
    });

    testWidgets('number the wheels of a time, a month and a count-down', (
      tester,
    ) async {
      for (final (picker, shown) in <(Widget, List<String>)>[
        (
          GlassTimePicker(
            value: _value,
            use24HourFormat: false,
            onChanged: (_) {},
          ),
          ['٣', '٠٧'],
        ),
        (
          GlassTimePicker(
            value: _value.copyWith(hour: 9),
            use24HourFormat: true,
            onChanged: (_) {},
          ),
          ['٠٩', '٠٧'],
        ),
        (GlassMonthYearPicker(value: _value, onChanged: (_) {}), ['٢٠٢٦']),
        (
          GlassCountDownPicker(
            value: const Duration(hours: 1, minutes: 30),
            onChanged: (_) {},
          ),
          ['١', '٣٠'],
        ),
      ]) {
        await tester.pumpWidget(_app(picker, const _ArabicDigits()));
        for (final text in shown) {
          expect(find.text(text), findsWidgets, reason: '$picker: $text');
        }
        expect(
          find.textContaining(RegExp('[0-9]')),
          findsNothing,
          reason: '$picker',
        );
      }
    });

    testWidgets('change on wheels that show already', (tester) async {
      final picker = GlassTimePicker(value: _value, onChanged: (_) {});
      await tester.pumpWidget(_app(picker, const DefaultGlassLocalizations()));
      expect(find.text('07'), findsWidgets);
      await tester.pumpWidget(_app(picker, const _ArabicDigits()));
      await tester.pump();
      expect(find.text('07'), findsNothing);
      expect(find.text('٠٧'), findsWidgets);
    });

    test('write every English date and time', () {
      const strings = _ArabicDigits();
      expect(strings.compactDate(_value), 'Sep ٢٣, ٢٠٢٦');
      expect(strings.compactNumericDate(_value), '٩/٢٣/٢٠٢٦');
      expect(strings.compactTime(_value, use24HourFormat: false), '٣:٠٧ PM');
      expect(strings.compactTime(_value, use24HourFormat: true), '١٥:٠٧');
      expect(
        strings.dayLabel(_value, today: false),
        '٢٣, Wednesday, September ٢٣, ٢٠٢٦',
      );
    });
  });

  testWidgets('a year goes by the name the strings give it', (tester) async {
    await tester.pumpWidget(
      _app(
        GlassMonthYearPicker(value: _value, onChanged: (_) {}),
        const _BuddhistYears(),
      ),
    );
    expect(find.text('2569'), findsOneWidget);
    expect(const _BuddhistYears().monthYear(_value), 'September 2569');
  });
}
