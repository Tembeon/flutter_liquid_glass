---
title: Localization
words: translation, language, rtl, right to left, arabic, hebrew, intl, l10n, i18n, first day of week
---

# Localization

The widgets speak English until you give them another language. How to do that in one class, and what else changes with the locale.

*Recording: A calendar changes from English to Dutch: the month is spelled in Dutch, the weekdays too, and the week starts on Monday.*

## What the widgets say by themselves

Most text on a screen is yours. A few things the widgets have to say on their own: the names of months
in a calendar, "Loading..." in a menu that waits for its rows, and above all what a screen reader
reads where you gave no text, such as "Dismiss sheet".

All of it comes from `GlassLocalizations`, and the package brings one language, English. It ships no
translations, and needs no `flutter_localizations`, no `intl` and no Material: the words and the
formats of another language are your app's to give. An app in another language that sets nothing keeps
working, and prints one line in a debug build that says for which locale the strings are missing.

## Add a language

Extend `DefaultGlassLocalizations` and override what your app shows. What you leave out stays English,
so you can start with the calendar and go on from there. The class above is the start of a Dutch one.

Then write the delegate that loads it:

`website/demos/lib/demos/localization/calendar.dart`

And list it in your app, beside the delegates you already have:

```dart
GlassApp(
  supportedLocales: const [Locale('en'), Locale('nl')],
  localizationsDelegates: const [
    DefaultGlassLocalizations.delegate,
    DutchGlassDelegate(),
  ],
  home: const HomePage(),
)
```

`DefaultGlassLocalizations.delegate` answers for English alone. Flutter takes the first delegate that
supports the locale, so the order of the two does not matter.

**With gen_l10n or another tool** Keep the translations where the rest of yours are, and let the overrides read them. The constructor of
your class can take the generated `AppLocalizations`, and the delegate's `load` can wait for it.

## Dates, times and numbers

The Dutch class above needs no other package. An app in many languages takes the formats from `intl`,
which comes with `flutter_localizations`. Add both:

```yaml title="pubspec.yaml"
dependencies:
  flutter_localizations:
    sdk: flutter
  intl: any
```

One class then writes the dates of every locale `intl` knows:

```dart
final class IntlGlassLocalizations extends DefaultGlassLocalizations {
  const IntlGlassLocalizations(this.locale);

  final String locale;

  // intl counts from 0 for Monday, DateTime from 1.
  @override
  int get firstDayOfWeek => DateFormat.E(locale).dateSymbols.FIRSTDAYOFWEEK + 1;

  @override
  String monthName(int month) => DateFormat.LLLL(locale).format(DateTime(2026, month));

  @override
  String monthYear(DateTime month) => DateFormat.yMMMM(locale).format(month);

  // The 1st of June 2026 is a Monday.
  @override
  String weekdayAbbreviation(int weekday) =>
      DateFormat.E(locale).format(DateTime(2026, 6, weekday));

  @override
  String weekdayNarrow(int weekday) =>
      DateFormat('EEEEE', locale).format(DateTime(2026, 6, weekday));

  @override
  String compactDate(DateTime date) => DateFormat.yMMMd(locale).format(date);

  @override
  String compactNumericDate(DateTime date) => DateFormat.yMd(locale).format(date);

  @override
  String compactTime(DateTime time, {required bool use24HourFormat}) =>
      DateFormat(use24HourFormat ? 'HH:mm' : 'h:mm a', locale).format(time);

  @override
  String get anteMeridiemAbbreviation => DateFormat('a', locale).format(DateTime(2026));

  @override
  String get postMeridiemAbbreviation => DateFormat('a', locale).format(DateTime(2026, 1, 1, 12));

  @override
  String yearName(int year) => DateFormat.y(locale).format(DateTime(year));

  @override
  String formatDigits(int number, {int minimumDigits = 1}) =>
      NumberFormat('0' * minimumDigits, locale).format(number);

  @override
  String formatDecimal(int number) => NumberFormat.decimalPattern(locale).format(number);
}
```

Its delegate loads the data of `intl` first. Until then `DateFormat` throws, so `isSupported` must not
ask it:

```dart
class IntlGlassDelegate extends LocalizationsDelegate<GlassLocalizations> {
  const IntlGlassDelegate();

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
```

`DateFormat` and `NumberFormat` are in `package:intl/intl.dart`, `initializeDateFormatting` in
`package:intl/date_symbol_data_local.dart`. List the delegate beside Flutter's:

```dart
GlassApp(
  supportedLocales: const [Locale('en'), Locale('ar', 'EG'), Locale('ja')],
  localizationsDelegates: const [
    IntlGlassDelegate(),
    GlobalWidgetsLocalizations.delegate,
  ],
  home: const HomePage(),
)
```

The words stay English until you override them too, `dayLabel` among them, which a screen reader says
for each day.

Some of these change more than words:

- `GlassLocalizations.firstDayOfWeek` turns the calendar's columns. It is Sunday by default. A
  `GlassDatePicker.firstDayOfWeek` wins over it.
- `GlassLocalizations.compactTime` and the time wheels follow the system's 24-hour setting, which
  Flutter reports as `MediaQuery.alwaysUse24HourFormatOf`. The method gets it as `use24HourFormat`.
- `GlassLocalizations.formatDigits` writes the days of a calendar and the hours and minutes of the
  wheels, in Arabic or Burmese digits where the locale counts in them.
  `GlassLocalizations.formatDecimal` writes the number in a badge, grouped.
- `GlassLocalizations.yearName` names a year on its wheel: `2026年`, or `2569` for Thailand's calendar.
- `GlassLocalizations.weekdayAbbreviation` heads a column 42 points wide. A longer word ends in an
  ellipsis, so give the shortest form your language has.

**What stays the same everywhere.** The calendar is the Gregorian one: there is no Persian, Islamic or
Hebrew calendar. The wheels stand month before year, and hour, minute and AM/PM in that order, in every
language.

**Time zones.** The pickers read the fields of the `DateTime` you give and report local ones, so call
`toLocal` on a time in UTC first. On the night the clocks go forward, a turn to an hour that is
skipped reports the time an hour later, and the wheels roll on to it.

## Right to left

The reading direction is Flutter's `Directionality`, and it does not come from this package's strings.
For Arabic or Hebrew list `GlobalWidgetsLocalizations.delegate` of `flutter_localizations` among your
delegates, as above. Without it Flutter lays every locale out from left to right.

The widgets then follow it: bars and rows mirror, a switch turns on toward the left, a slider fills from
the right, a pushed page comes in from the left and the swipe back starts at the right edge. Give your
own paddings and alignments the directional kind, such as `EdgeInsetsDirectional`, and they mirror
along.

## Tall scripts and long words

Nastaliq, Tibetan, Burmese and Arabic have taller lines than Latin. Buttons, rows, menus, alerts and
text views grow with them. Controls of a fixed height, such as a segmented control, a wheel's row or a
text field of one line, keep it and let the line reach past its box. If your app
brings a font for a script, name it as the `fontFamilyFallback` of the roles in `GlassTextTheme` and
of the `DefaultTextStyle` around the app.

A label too long for its place wraps in buttons, rows, menus, toasts and the text of an alert. It ends in
an ellipsis in bars, tabs, segments, badges, pop-up buttons and the buttons of an alert.

## Every string

The defaults are the English ones. A string that only a screen reader says is still worth
translating: for the person who hears it, it is the whole button.

To use the strings in a widget of your own, read them with `GlassLocalizations.of`:

```dart
Semantics(
  button: true,
  label: GlassLocalizations.of(context).closeButtonLabel,
  child: const CloseMark(),
)
```

## Reference
