import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_docs_demos/demos/localization/_intl.dart';

// As ICU writes them, but for the halves of the day in Danish and Thai and
// the word after a Thai time, which intl has its own data for.
const _written = [
  (Locale('en'), ('3:04 PM', '15:04', '50%', 'Mon')),
  (Locale('ar'), ('3:04 م', '15:04', '50%', 'ن')),
  (Locale('ar', 'EG'), ('٣:٠٤ م', '١٥:٠٤', '٥٠٪', 'ن')),
  (Locale('he'), ('3:04 PM', '15:04', '50%', 'יום ב׳')),
  (Locale('fa'), ('۳:۰۴ ب.ظ.', '۱۵:۰۴', '۵۰٪', 'د')),
  (Locale('th'), ('3:04 p', '15:04 น.', '50%', 'จันทร์')),
  (Locale('ja'), ('午後3:04', '15:04', '50%', '月')),
  (Locale('zh', 'CN'), ('下午3:04', '15:04', '50%', '周一')),
  (Locale('zh', 'TW'), ('下午3:04', '15:04', '50%', '週一')),
  (Locale('ko'), ('오후 3:04', '15:04', '50%', '월')),
  (Locale('tr'), ('ÖS 3:04', '15:04', '%50', 'Pzt')),
  (Locale('hu'), ('du. 3:04', '15:04', '50%', 'H')),
  (Locale('de'), ('3:04 PM', '15:04', '50 %', 'Mo')),
  (Locale('da'), ('3.04 p', '15.04', '50 %', 'man.')),
  (Locale('fi'), ('3.04 ip.', '15.04', '50 %', 'ma')),
  (Locale('ru'), ('3:04 PM', '15:04', '50 %', 'пн')),
  (Locale('hi'), ('3:04 pm', '15:04', '50%', 'सोम')),
];

String _plain(String text) => text
    .replaceAll(RegExp('[\u00a0\u202f]'), ' ')
    .replaceAll(RegExp('[\u061c\u200e\u200f]'), '');

void main() {
  for (final (locale, written) in _written) {
    test('the strings from intl write $locale as its readers do', () async {
      final strings = await const IntlGlassDelegate().load(locale);
      final time = DateTime(2026, 1, 5, 15, 4);
      expect((
        _plain(strings.compactTime(time, use24HourFormat: false)),
        _plain(strings.compactTime(time, use24HourFormat: true)),
        _plain(strings.percentValue(0.5)),
        strings.weekdayAbbreviation(DateTime.monday),
      ), written);
    });
  }

  test(
    'the strings from intl order the wheels as a language says them',
    () async {
      for (final (locale, yearFirst, dayPeriodFirst) in const [
        (Locale('en'), false, false),
        (Locale('de'), false, false),
        (Locale('ar'), false, false),
        (Locale('ja'), true, true),
        (Locale('ko'), true, true),
        (Locale('hu'), true, true),
        (Locale('tr'), false, true),
      ]) {
        final strings = await const IntlGlassDelegate().load(locale);
        expect(
          (strings.yearComesFirst, strings.dayPeriodComesFirst),
          (yearFirst, dayPeriodFirst),
          reason: '$locale',
        );
      }
    },
  );

  test('the strings from intl name a day in one language', () async {
    final day = DateTime(2026, 1, 5);
    for (final (locale, name) in const [
      (Locale('ar'), 'الاثنين، 5 يناير 2026'),
      (Locale('ja'), '2026年1月5日月曜日'),
      (Locale('de'), 'Montag, 5. Januar 2026'),
    ]) {
      final strings = await const IntlGlassDelegate().load(locale);
      expect(_plain(strings.dayLabel(day, today: false)), name);
    }
  });
}
