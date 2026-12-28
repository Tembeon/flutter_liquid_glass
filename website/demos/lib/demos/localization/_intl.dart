import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

// #docregion strings
final class const IntlGlassLocalizations(final String locale)
    extends DefaultGlassLocalizations {
  String get _language => Intl.shortLocale(locale);

  String _format(String skeleton, DateTime date) =>
      DateFormat(skeleton, locale).format(date);

  // intl counts from 0 for Monday, DateTime from 1.
  @override
  int get firstDayOfWeek => DateFormat.E(locale).dateSymbols.FIRSTDAYOFWEEK + 1;

  @override
  String monthName(int month) => _format('LLLL', DateTime(2026, month));

  @override
  String monthYear(DateTime month) => _format('yMMMM', month);

  // The short names of these languages are whole words, too long for a column.
  // The 1st of June 2026 is a Monday.
  @override
  String weekdayAbbreviation(int weekday) =>
      const {'ar', 'fa', 'my'}.contains(_language)
      ? weekdayNarrow(weekday)
      : _format('E', DateTime(2026, 6, weekday));

  @override
  String weekdayNarrow(int weekday) =>
      _format('EEEEE', DateTime(2026, 6, weekday));

  // Only a screen reader says it. The word for today is yours to translate.
  @override
  String dayLabel(DateTime date, {required bool today}) =>
      '${_format('yMMMMEEEEd', date)}${today ? ', Today' : ''}';

  @override
  String compactDate(DateTime date) => _format('yMMMd', date);

  @override
  String compactNumericDate(DateTime date) => _format('yMd', date);

  // intl writes 12 hours only for the locales that count them, and so no order
  // for the others.
  @override
  bool get dayPeriodComesFirst =>
      const {'hu', 'ja', 'ko', 'my', 'si', 'tr', 'zh'}.contains(_language);

  @override
  String compactTime(DateTime time, {required bool use24HourFormat}) {
    final clock = DateFormat.Hm(locale).pattern!;
    if (use24HourFormat) return _format(clock, time);
    final hours = clock.contains('H.mm') ? 'h.mm' : 'h:mm';
    return _format(switch (_language) {
      'ja' || 'zh' => 'a$hours',
      _ when dayPeriodComesFirst => 'a $hours',
      _ => '$hours a',
    }, time);
  }

  @override
  String get anteMeridiemAbbreviation => _format('a', DateTime(2026));

  @override
  String get postMeridiemAbbreviation => _format('a', DateTime(2026, 1, 1, 12));

  @override
  bool get yearComesFirst {
    final written = DateFormat.yMMMM(locale).pattern!;
    return written.indexOf('y') < written.indexOf('M');
  }

  @override
  String yearName(int year) => _format('y', DateTime(year));

  @override
  String formatDigits(int number, {int minimumDigits = 1}) =>
      NumberFormat('0' * minimumDigits, locale).format(number);

  @override
  String formatDecimal(int number) =>
      NumberFormat.decimalPattern(locale).format(number);

  @override
  String percentValue(double fraction) =>
      NumberFormat.percentPattern(locale).format(fraction);
}
// #enddocregion strings

// #docregion delegate
class const IntlGlassDelegate()
    extends LocalizationsDelegate<GlassLocalizations> {
  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<GlassLocalizations> load(Locale locale) async {
    await initializeDateFormatting();
    final known = Intl.verifiedLocale(
      locale.toString(),
      DateFormat.localeExists,
      onFailure: (_) => 'en',
    );
    return IntlGlassLocalizations(known!);
  }

  @override
  bool shouldReload(IntlGlassDelegate old) => false;
}
// #enddocregion delegate
