---
title: Date and time pickers
words: showDatePicker, showTimePicker, CupertinoDatePicker, CupertinoTimerPicker, calendar
---

# Date and time pickers

A calendar for a day, wheels for a time, a duration or a month, and a compact label that opens them over the page.

*Recording: A list row with a date label and a time label. A tap on the date opens a calendar in glass, a day is picked, a tap on the time turns the calendar into wheels, a finger turns the minutes, and a tap beside it closes them.*

## Choose a form

| Widget | Picks | Points |
| --- | --- | --- |
| `GlassCompactDatePicker` | a day, a time or both, in an overlay | the size of its labels |
| `GlassDatePicker` | a day on a month calendar | 320 x 332 |
| `GlassTimePicker` | an hour and a minute | 232 x 204 |
| `GlassCountDownPicker` | a `Duration` of hours and minutes | 320 x 216 |
| `GlassMonthYearPicker` | a month | 288 x 216 |

Use the compact picker in a form, where a date is one field of many. Put the others on the page when
picking the date is what the page is for.

Each one shows the `value` you pass and hands the new one to `onChanged`. Store it there with
`setState`. Set the value first, then save it: a picker goes back to the old value if the app has not
set the new one by the next frame. To refuse a value, leave yours as it is. Without `onChanged` a
picker is disabled.

A picker keeps the part of the value it doesn't pick: a new day keeps the hour and the minute, a new
time keeps the day. What you get is a local `DateTime` without seconds, even where you passed a UTC one.
Only at a [bound](#set-the-bounds) you get the bound itself, with the seconds and the time zone you gave it.
`GlassMonthYearPicker` keeps nothing and gives the first day of the month at midnight.

## Put a label in a row

`GlassCompactDatePicker` draws a gray capsule with the date in it. `mode` is a `GlassDatePickerMode`:
`date` for a day, `time` for a time, and `dateAndTime` for two labels side by side, as in the demo
above.

The overlay grows out of the label the finger tapped. It hangs below, or above where there is no room
below, and follows the label when the page moves. `onChanged` runs for every day tapped and each time
a wheel comes to rest, and the overlay stays open. A tap outside or Escape closes it. With two
labels, a tap on the other one turns the open overlay into that label's picker.

The overlay goes on the app's outermost navigator, and without a `Navigator` above the picker a tap
throws. Its glass comes from a `GlassScope` [above that navigator](guide/scope#put-it-above-the-navigator);
with none there it draws flat.

Pass a `semanticLabel` that says what the date is for. The text beside the label is not part of it,
and a screen reader would read the bare date.

A label never wraps. Where the date doesn't fit, it takes its short form, such as 7/17/2026, and ends in
an ellipsis if that is too wide as well. A disabled picker draws the date as plain text without the
capsule.

## Show a calendar

*Recording: A month calendar on glass. The arrow turns to May, a swipe turns back to April, the title opens month and year wheels and closes them, then a tap picks another day.*

The calendar has the same size for every month, so nothing below it moves. Months turn with the
arrows or a swipe. The title opens wheels for the month and the year, and `onChanged` runs when one
rests: the picked day moves to that month, to its last day if the month is shorter.

`today` is the day drawn in the accent color, the current one unless you give another. Give it in a
test or a golden, where the current day would change the picture.

## Pick a time

*Recording: Hour, minute and AM/PM wheels. The hour turns from 11 to 1 and the last wheel turns from AM to PM with it.*

Turn the hour past 11 and the day period changes with it. Hours and minutes repeat, the day period
doesn't.

- `minuteInterval` spaces the minutes. It has to divide 60 and be at most 30. A value between two
  steps shows as the earlier one.
- `use24HourFormat` follows the device's setting unless you pass it.

The compact picker takes both. Its label rounds down too, unless you set `roundsToMinuteInterval` to
false: then the label shows 12:07 while the wheels stand on 12:00.

## Pick a duration

*Recording: Hours and minutes with their units beside them. The minutes turn from 1 hour 30 to 1 hour 45 and back.*

`GlassCountDownPicker` runs up to 23 hours and the last step of the minutes. Zero is never picked: a
wheel that stops at 0:00 turns on to one `minuteInterval`. A value outside that range shows as the
nearest duration the wheels have, and `GlassCountDownPicker.shownFor` tells you which. Use it to start
a timer with what the reader saw:

```dart
void start(Duration saved) => countDown(
  GlassCountDownPicker.shownFor(saved, minuteInterval: 5),
);
```

The picker sets a duration. It doesn't count.

## Pick a month

*Recording: A month wheel and a year wheel. A finger turns the month from June back to March of the first allowed year, and the wheel returns to June by itself.*

The wheels show every month of every year from 1 to 9999. One outside the bounds can be turned to:
`onChanged` gets the nearest month inside them, and the wheels roll back to it.

## Set the bounds

`minimumDate` and `maximumDate` limit every picker with a date or a time. `selectableDayPredicate`
closes single days of a calendar.

*Recording: A calendar with only Mondays, Wednesdays and Saturdays in full color. A tap on a Thursday does nothing, a tap on a Saturday picks it. The next month ends on the 20th.*

- Both bounds are moments with a time. A day is offered if any moment of it is.
- No picker of a day or a time reports a moment outside the bounds. With a minimum of 9:00 on the 10th
  and a `value` at 8:00 on the 12th, a tap on the 10th reports 9:00 that day. `GlassMonthYearPicker`
  holds to the months of the bounds: with a minimum of March 15 it still reports March 1.
- A `value` outside the bounds shows as the nearest one inside. Only the label of the compact picker
  shows it as it is.
- The arrows and swipes stop at the months the bounds reach. If the minimum is later than the
  maximum, both are ignored.
- The day of `value` has to pass the predicate. In debug mode an assertion says so.
- The month wheels move past closed days: they pick the open day nearest to the one you had. In a month
  without an open day the calendar shows that month, but keeps the day you had and calls nothing.

`GlassCompactDatePicker` takes the bounds but no predicate. For one in a form, open a
`GlassDatePicker` from a button with `showGlassPopover`.

`GlassDateBounds` is the range as the pickers read it. It moves a moment, a day or a month into the
range and says whether a day or a month lies in it, so a "Tomorrow" button beside the calendar can keep
to the same rule:

```dart
GlassButton(
  onPressed: () {
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    setState(() => day = GlassDateBounds(opens, closes).clamp(tomorrow));
  },
  child: const Text('Tomorrow'),
)
```

## Follow the month

The month on screen is the calendar's own, not part of `value`. It starts at the picked day's month and goes
to a new `value` you set. `onDisplayedMonthChanged` tells when the reader turned it, which is the time
to load what the month shows:

```dart
GlassDatePicker(
  value: day,
  onChanged: (picked) => setState(() => day = picked),
  onDisplayedMonthChanged: loadEvents,
  restorationId: 'trip calendar',
)
```

It gets the first day of the month, once for each turn, and stays silent for a month you caused.
`restorationId` brings the month back after the system ended the app, where the app restores its state.

## Speak the reader's language

Names of months and days, the order of a date and the first day of the week come from
`GlassLocalizations`. The package has English. For another language, subclass
`DefaultGlassLocalizations` and override what differs:

*Recording: A calendar in Dutch, headed maart 2026, with Monday as the first column.*

Hand the class to the app through a delegate. [Localization](guide/localization#add-a-language) shows
how to write one:

```dart
GlassApp(
  supportedLocales: const [Locale('en'), Locale('nl')],
  localizationsDelegates: const [
    DefaultGlassLocalizations.delegate,
    DutchGlassDelegate(),
  ],
  home: const TripPage(),
)
```

These are the members the date pickers read. If your app has `intl`, let it answer for the dates, the
times and the digits, as in [Localization](guide/localization#dates-times-and-numbers).

| Members | Where they show |
| --- | --- |
| `monthName`, `monthYear` | the calendar's title, the month wheel |
| `weekdayAbbreviation`, `weekdayNarrow` | the heads of the columns, the narrow one at accessibility text sizes |
| `compactDate`, `compactNumericDate`, `compactTime` | the labels |
| `firstDayOfWeek` | the first column; the picker's own `firstDayOfWeek` goes over it |
| `anteMeridiemAbbreviation`, `postMeridiemAbbreviation` | the AM/PM wheel, 12-hour labels |
| `formatDigits` | the numbers of the days, hours and minutes |
| `yearName` | the wheel of years |
| `countDownHoursUnit`, `countDownMinutesUnit` | the units of a duration |
| `dayLabel`, `compactDatePickerLabel`, `compactDatePickerHint` | what a screen reader says for a day and a label |
| `previousMonthLabel`, `nextMonthLabel`, `showYearPickerLabel`, `hideYearPickerLabel` | the arrows and the title |
| `hourLabel`, `minuteLabel`, `dayPeriodLabel`, `monthLabel`, `yearLabel` | the wheels |
| `datePickerDismissLabel` | what closes the overlay |

Without a delegate for the locale the pickers speak English, and a debug build says so once in the
log.

## Change its look

One `GlassDatePickerStyle` covers all five pickers. Its `wheels` is a `GlassPickerStyle` for every wheel
in them.

*Recording: A calendar with violet numbers and title. The title opens wheels with violet rows and band.*

- `accentColor` colors today, the title's chevron, the title while its wheels are open, and an open
  label. It is the theme's accent unless you set it.
- `labelColor` colors the other days, the title, the arrows, the labels and the units of a duration. It
  also fills the disc behind the picked day, which is black in light mode and white in dark, as on iOS,
  unless you set it. When the picked day is today, the disc takes the accent.
- The rows of the wheels take neither. Color them with the `textStyle` of `wheels`.

A style in the theme reaches every date picker below it, and a style on the widget goes over that, field
by field.

## Build the days

`GlassDatePickerStyle.dayBuilder` draws a day in place of the stock number. Keep the stock number,
`GlassDatePickerDayCell`, and add to it:

*Recording: A training calendar with a green or orange dot under the days that had a run. Taps pick days, and the dots stay.*

The builder gets a `GlassDatePickerDayDetails`:

Give what you build the `size` of the details. The calendar stands the days of a week side by side and
adds no width of its own, so narrower ones leave their columns. The stock cell takes that size itself.

The builder runs when the month's days change, never while a month slides or a finger presses. What
follows a press or the focus listens to `statesListenable`, as the stock cell does to draw its focus
ring. Taps, keys and the words for a screen reader are the calendar's and need nothing from you. A screen
reader hears only the date, so if a mark means something, say it elsewhere on the page.

A closure made in `build` is a new builder each time, so its days are always up to date. A static
function, as here, builds them again only when the calendar's own days change.

**Look days up by year, month and day** `details.date` is local midnight. A key made from a UTC time, or one that still has its hours, is
  never equal to it.

## Make it yours

The other parts have a builder in the style too, and a stock widget each to keep or replace:

| Builder and what it draws | It gets | Stock part |
| --- | --- | --- |
| `labelBuilder`, a label of the compact picker | `GlassDatePickerLabelDetails` | its `child` |
| `titleBuilder`, the month and year | `GlassDatePickerTitleDetails` | `GlassDatePickerTitleLabel` |
| `arrowBuilder`, one of the two arrows | `GlassDatePickerArrowDetails` | `GlassDatePickerArrowChevron` |
| `weekdayBuilder`, the head of a column | `GlassDatePickerWeekdayDetails` | a `Text` of its `label` |
| `monthYearBuilder`, what the title opens | `GlassDatePickerMonthYearDetails` | the month and year wheels |

A label of your own still opens its picker, which grows out of whatever you draw:

*Recording: A departure card with the date set as a large day number over its month. A tap opens the calendar out of it, and picking another day changes the number.*

An arrow's `pointsRight` is already mirrored for right to left, so draw what it says. The title's
`chevronAngle` moves every frame while the wheels open: hand it to something that listens, such as a
`ValueListenableBuilder` around a `Transform`. `monthYearBuilder` may show any month, since the calendar
moves the answer into the bounds by itself.

`RawGlassDatePicker` is the calendar without a look. It pages, picks, keeps the bounds and speaks to
keys and screen readers, and takes the other five builders, none of them optional. It reads no style and no theme, and its
`firstDayOfWeek` is Sunday unless you set it.

The wheel pickers have one core below their style, `RawGlassWheel`, on the
[picker's page](widgets/picker#the-wheel).

## Accessibility

- **Screen reader.** A day reads its number and its full date, and "Today", selected or dimmed where
  it applies. A compact label is a button that reads its `semanticLabel` and the date and says
  whether it is open. Its overlay is a dialog that takes the focus and gives it back.
- **Keys.** The title, each arrow and the days are Tab stops, the days one stop together. Arrow keys
  move by a day or a week, past the days that can't be picked and into the next month. Space or Enter
  picks. Wheels take the keys of a [picker](widgets/picker#accessibility).
- **Focus and states.** A picker has one `focusNode` and one `statesController` for all its parts.
  Focusing the node lands on the picked day, the first wheel or the first label. The controller has
  `focused` while any part has the focus, `hovered` while the pointer is over one, `disabled` without
  `onChanged`, `dragged` while a finger drags a month or a wheel, and `pressed` while one is on a label.
- **Text size.** The compact labels grow with the text, up to 40 points, and stand one above the
  other at the accessibility sizes. The calendar keeps its size: at the accessibility sizes the days
  grow to 31 points and the columns are headed by one letter. Wheels keep theirs, as on iOS.
- **Right to left.** Days, arrows and swipes are mirrored. The AM/PM wheel changes sides, and hours stay
  left of minutes.
- **Reduce Motion.** The overlay fades in place in 0.3 seconds instead of growing out of its label.

## Test it

`selectGlassDate` turns the months with the arrows and taps the day, as a reader would. Wheels take
`selectGlassWheelRow`:

```dart
testWidgets('a later start moves the end', (tester) async {
  await tester.pumpWidget(const GlassTestApp(home: TripPage()));
  await tester.selectGlassDate(find.byType(GlassDatePicker), DateTime(2026, 8, 3));
  expect(find.text('Ends August 10'), findsOneWidget);
});
```

It finds the arrows and days by what a screen reader hears in the picker's language, so it works with
days you build yourself. For a compact picker, tap the label first: the overlay holds a
`GlassDatePicker`.

## Reference

### GlassCompactDatePicker

### GlassDatePicker

### GlassTimePicker

### GlassCountDownPicker

### GlassMonthYearPicker

### GlassDatePickerDayCell
