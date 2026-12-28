---
title: Localization
words: translation, language, rtl, right to left, arabic, hebrew, intl, l10n, i18n, first day of week
names: DefaultGlassLocalizations, GlassLocalizations
---

# Localization

The widgets speak English until you give them another language. How to do that in one class, and what else changes with the locale.

*Recording: A calendar changes from English to Dutch: the month is spelled in Dutch, the weekdays too, and the week starts on Monday.*

```dart
final class const DutchGlassLocalizations() extends DefaultGlassLocalizations {
  static final _months =
      'januari februari maart april mei juni juli '
              'augustus september oktober november december'
          .split(' ');
  static final _days =
      'maandag dinsdag woensdag donderdag vrijdag zaterdag zondag'.split(' ');

  @override
  int get firstDayOfWeek => DateTime.monday;

  @override
  String monthName(int month) => _months[month - 1];

  @override
  String weekdayAbbreviation(int weekday) =>
      _days[weekday - 1].substring(0, 2).toUpperCase();

  @override
  String dayLabel(DateTime date, {required bool today}) =>
      '${_days[date.weekday - 1]} ${date.day} ${monthName(date.month)}'
      '${today ? ', vandaag' : ''}';

  @override
  String get previousMonthLabel => 'Vorige maand';

  @override
  String get nextMonthLabel => 'Volgende maand';
}
```

The whole demo: [`localization/calendar.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/localization/calendar.dart).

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

[`localization/calendar.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/localization/calendar.dart)

```dart
class const DutchGlassDelegate()
    extends LocalizationsDelegate<GlassLocalizations> {
  @override
  bool isSupported(Locale locale) => locale.languageCode == 'nl';

  @override
  Future<GlassLocalizations> load(Locale locale) =>
      SynchronousFuture(const DutchGlassLocalizations());

  @override
  bool shouldReload(DutchGlassDelegate old) => false;
}
```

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

[`localization/_intl.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/localization/_intl.dart)

```dart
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
```

Its delegate loads the data of `intl` first. Until then `DateFormat` throws, so `isSupported` must not
ask it:

[`localization/_intl.dart`](https://github.com/Tembeon/flutter_liquid_glass/blob/main/website/demos/lib/demos/localization/_intl.dart)

```dart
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

The words stay English until you override them too, the one for today in `dayLabel` among them, which
a screen reader says for each day.

Some of these change more than words:

- `GlassLocalizations.firstDayOfWeek` turns the calendar's columns. It is Sunday by default. A
  `GlassDatePicker.firstDayOfWeek` wins over it.
- `GlassLocalizations.compactTime` and the time wheels follow the system's 24-hour setting, which
  Flutter reports as `MediaQuery.alwaysUse24HourFormatOf`. The method gets it as `use24HourFormat`.
- `GlassLocalizations.formatDigits` writes the days of a calendar and the hours and minutes of the
  wheels, in Arabic or Burmese digits where the locale counts in them.
  `GlassLocalizations.formatDecimal` writes the number in a badge, grouped.
- `GlassLocalizations.yearName` names a year on its wheel: `2026年`, or `2569` for Thailand's calendar.
- `GlassLocalizations.yearComesFirst` stands the wheel of years before the months, as in Japanese,
  Korean and Hungarian, and `GlassLocalizations.dayPeriodComesFirst` the AM/PM wheel before the hours, as
  in Korean. A screen reader and Tab go by the same order. Both are false by default.
- `GlassLocalizations.weekdayAbbreviation` heads a column 42 points wide. A longer word ends in an
  ellipsis, so give the shortest form your language has: the class above takes the letters of
  `weekdayNarrow` where `intl` shortens nothing, as in Arabic.

**What stays the same everywhere.** The calendar is the Gregorian one: there is no Persian, Islamic or
Hebrew calendar. On the wheels of a time the hours stand before the minutes.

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
brings a font for a script, name it as a `fontFamilyFallback` in the `base` of `GlassTextTheme`:
every text on glass and the plain text below the scope take it.

A label too long for its place wraps in buttons, rows, menus, toasts and the text of an alert. It ends in
an ellipsis in bars, tabs, segments, badges, pop-up buttons and the buttons of an alert.

## Every string

The defaults are the English ones. A string that only a screen reader says is still worth
translating: for the person who hears it, it is the whole button.

Fields of `GlassLocalizations`:

- `alertLabel`: `String`. The name of an alert whose title and message are not plain text, as `CupertinoLocalizations.alertDialogLabel` names one.
- `actionSheetDismissLabel`: `String`. The label of the dimming behind an action sheet, whose tap dismisses it.
- `sheetDismissLabel`: `String`. The label of the dimming behind a sheet, whose tap dismisses it.
- `popoverDismissLabel`: `String`. The label of the dimming behind a popover, whose tap dismisses it.
- `menuDismissLabel`: `String`. The label of what lies around a menu, whose tap dismisses it, as `CupertinoLocalizations.menuDismissLabel`.
- `menuLabel`: `String`. The name of a menu whose source gives it none, as `MaterialLocalizations.popupMenuLabel` names one.
- `sheetDragHandleLabel`: `String`. The label of a sheet's drag handle, which steps the sheet between its detents.
- `sheetLargeDetentValue`: `String`. The value a sheet's drag handle reads at the large detent, the full height.
- `sheetMediumDetentValue`: `String`. The value a sheet's drag handle reads at the medium detent, half the height.
- `backButtonLabel`: `String`. The label of the button that goes back a page.
- `closeButtonLabel`: `String`. The label of a button that closes what it sits in.
- `cancelButtonLabel`: `String`. The button of a question that leaves everything as it is, which `showGlassConfirmation` shows unless it is given another, as `CupertinoLocalizations.cancelButtonLabel` is.
- `searchLabel`: `String`. The label of a search field and of the button that opens one.
- `sectionIndexLabel`: `String`. The label of a list's section index, the strip of its section titles.
- `loadingLabel`: `String`. The title of the row a menu shows while a deferred group loads.
- `clearTextLabel`: `String`. The label of the button that clears a text field.
- `moreInfoLabel`: `String`. The label of a row's button that shows more about it.
- `moreLabel`: `String`. The label of a navigation bar's button that holds the items its bar has no room for.
- `expandLabel`: `String`. The label of an outline row's button that shows its children.
- `collapseLabel`: `String`. The label of an outline row's button that hides its children.
- `incrementLabel`: `String`. The label of the half of a stepper that raises its value.
- `decrementLabel`: `String`. The label of the half of a stepper that lowers its value.
- `yearComesFirst`: `bool`. Whether the wheel of years stands before the wheel of months, as in Japanese, Korean and Hungarian. Flutter: `CupertinoLocalizations.datePickerDateOrder`.
- `dayPeriodComesFirst`: `bool`. Whether the wheel of the half of the day stands before those of the hours and the minutes, as in Korean. Flutter: `CupertinoLocalizations.datePickerDateTimeOrder`.
- `deleteLabel`: `String`. A list row's delete control in editing, and the action it reveals.
- `insertLabel`: `String`. A list row's insert control in editing.
- `reorderLabel`: `String`. A list row's reorder control in editing.
- `openLabel`: `String`. The action that opens a list row, with the rest of the selection it is in: a screen reader's way to double click.
- `moveUpLabel`: `String`. The action that moves a list row one place up.
- `moveDownLabel`: `String`. The action that moves a list row one place down.
- `pickedUpLabel`: `String`. What is said as a thing is picked up without a finger.
- `putBackLabel`: `String`. What is said as a picked up thing goes back where it was.
- `firstDayOfWeek`: `int`. The weekday a calendar's week starts on, as a [`DateTime`](https://api.flutter.dev/flutter/dart-core/DateTime-class.html) weekday, as UIKit takes it from the locale's calendar (`firstWeekday`); Flutter's `MaterialLocalizations.firstDayOfWeekIndex`.
- `showSidebarLabel`: `String`. The label of a split view's button that shows its sidebar.
- `hideSidebarLabel`: `String`. The label of a split view's button that hides its sidebar.
- `columnDividerLabel`: `String`. The label of the divider that resizes a split view's columns.
- `previousMonthLabel`: `String`. The label of a calendar's button that shows the previous month.
- `nextMonthLabel`: `String`. The label of a calendar's button that shows the next month.
- `showYearPickerLabel`: `String`. The label of a calendar's month title while it shows the days: a tap shows the month and year wheels.
- `hideYearPickerLabel`: `String`. The label of a calendar's month title while it shows the month and year wheels: a tap shows the days again.
- `monthLabel`: `String`. The label of the wheel of months.
- `yearLabel`: `String`. The label of the wheel of years.
- `hourLabel`: `String`. The label of the wheel of hours, the hour's whole name.
- `minuteLabel`: `String`. The label of the wheel of minutes.
- `dayPeriodLabel`: `String`. The label of the wheel of the half of the day.
- `countDownMinutesUnit`: `String`. The unit beside a count-down's minutes: "min".
- `anteMeridiemAbbreviation`: `String`. The first half of the day on a wheel of 12 hours.
- `postMeridiemAbbreviation`: `String`. The second half of the day on a wheel of 12 hours.
- `compactDatePickerHint`: `String`. What a compact date picker's label says it does when activated.
- `datePickerDismissLabel`: `String`. The label of what lies around a compact date picker's calendar or wheels, whose tap dismisses them.

To use the strings in a widget of your own, read them with `GlassLocalizations.of`:

```dart
Semantics(
  button: true,
  label: GlassLocalizations.of(context).closeButtonLabel,
  child: const CloseMark(),
)
```

## Reference

- DefaultGlassLocalizations: The English `GlassLocalizations`, used where an app loaded none.
- GlassLocalizations: The words the package's widgets say by themselves, most of them to assistive technology, such as the label of a sheet's drag handle, and the formats of their dates, times and numbers.
