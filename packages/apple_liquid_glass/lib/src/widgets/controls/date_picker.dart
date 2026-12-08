import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis/widgets.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/raw/date_picker.dart';
import 'package:apple_liquid_glass/src/widgets/controls/date_picker_style.dart';
import 'package:apple_liquid_glass/src/widgets/controls/wheel_look.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/painting.dart';

part 'package:apple_liquid_glass/src/widgets/controls/date_picker_calendar.dart';
part 'package:apple_liquid_glass/src/widgets/controls/date_picker_count_down.dart';
part 'package:apple_liquid_glass/src/widgets/controls/date_picker_month_year.dart';
part 'package:apple_liquid_glass/src/widgets/controls/date_picker_time_wheels.dart';
part 'package:apple_liquid_glass/src/widgets/controls/date_picker_wheels.dart';

// The opacity of the wheels' rows outside the band, drawn in the label
// color at the smaller size (21 points against the band's 23.5), before
// they darken toward the cylinder's edges. UIKit's labels report 0.447; 0.4
// matches the screen (the rows next to the band read 0.36 of black on an
// iPhone 16 Pro).
const double _wheelFadedOpacity = 0.4;

// The opacity of a month chevron that leads past the picker's range (not
// measured on a device).
const double _unavailableChevronOpacity = 0.35;

/// Whether a picker shows 24-hour time at [context]: [given], else the
/// platform's setting.
@internal
bool use24HourFormatAt(BuildContext context, bool? given) =>
    given ?? MediaQuery.maybeAlwaysUse24HourFormatOf(context) ?? false;

/// The iOS 27 calendar date picker: a month calendar in place.
///
/// UIKit: `UIDatePicker` with `.inline` and `.date`. SwiftUI: `DatePicker`
/// with `.graphical`. Flutter: `CalendarDatePicker`.
///
/// Its behaviour, keys and accessibility are [RawGlassDatePicker]'s: the arrows
/// and a swipe on the days turn the month with a slide, a tap on the month
/// title turns the day grid into month and year wheels (the title takes the
/// accent color at once and its chevron turns to point down over 0.25 s, as
/// UIKit does), and a tap on a day picks it. The picked day sits on a disc in
/// the label color, or in the accent when it is today, its number in the color
/// that reads on it ([GlassThemeData.primaryContrastingColor]; on the accent
/// the prominent glass button's rule, not measured on the calendar), and
/// today's number takes the accent on a disc of the accent at 12 percent, in
/// light and dark; a day outside [minimumDate] and [maximumDate] draws its
/// number in quaternaryLabel with no disc, as UIKit draws a day it cannot
/// select. Texts come from [GlassLocalizations]. The calendar follows the text
/// scale up to [maxTextScale], except the day numbers, which keep their size.
/// It works with any renderer.
///
/// Focused from the keyboard, the title, an arrow or a day draws Flutter's
/// Cupertino focus ring inside it, and a mouse over one washes it as a
/// glass body's hover does (the rule of the glass controls; an
/// approximation, not measured). Each month grid is a layer of its own, so
/// a page turn moves recorded grids instead of painting every day again
/// (IDENTICAL).
///
/// Fidelity. From UIKit's code: the 0.25 s of the title's chevron (date picker
/// passport, "Spec - month and year wheels"), today's disc of the accent at 12
/// percent and the look of a day that cannot be picked (calendar passport,
/// "Decorations, multi-date selection and unselectable days").
///
/// See also:
///
///  * [RawGlassDatePicker], the core it is built on.
///  * [GlassDatePickerStyle], its colors and text.
///  * [GlassTimePicker], the wheels of a time of day.
///  * `GlassCompactDatePicker`, which shows it in an overlay.
class GlassDatePicker extends StatelessWidget {
  /// Creates a calendar with [value] picked.
  const GlassDatePicker({
    required this.value,
    required this.onChanged,
    this.minimumDate,
    this.maximumDate,
    this.firstDayOfWeek,
    this.today,
    this.style,
    this.focusNode,
    this.autofocus = false,
    this.restorationId,
    super.key,
  }) : _defersDays = false;

  const GlassDatePicker._internal({
    required this.value,
    required this.onChanged,
    this.minimumDate,
    this.maximumDate,
    this.firstDayOfWeek,
    this.today,
    this.style,
    this.focusNode,
    this.autofocus = false,
    this.restorationId,
    this._defersDays = false,
    super.key,
  });

  /// The picked day; its time of day is kept when another day is picked.
  final DateTime value;

  /// Called with the day the user picks; null disables the picker.
  final ValueChanged<DateTime>? onChanged;

  /// The earliest moment that can be picked; null for no limit.
  ///
  /// Later than [maximumDate], both are ignored, as UIKit ignores them.
  final DateTime? minimumDate;

  /// The latest moment that can be picked; null for no limit.
  final DateTime? maximumDate;

  /// The first column of the calendar, as a [DateTime] weekday; null for
  /// the locale's ([GlassLocalizations.firstDayOfWeek]).
  final int? firstDayOfWeek;

  /// The day to tint as today; null for the current day.
  final DateTime? today;

  /// The colors, over the theme's and the picker's defaults.
  final GlassDatePickerStyle? style;

  /// The focus node of the days, or null for the picker's own: focusing it
  /// focuses the picked day.
  final FocusNode? focusNode;

  /// Whether the days take focus when they first appear.
  final bool autofocus;

  /// Restores the month the calendar shows under this id, when a page or a
  /// swipe turned it from the picked day's; null restores nothing.
  final String? restorationId;

  final bool _defersDays;

  /// The largest text scale the fixed-size calendar follows.
  ///
  /// Source not recorded.
  static const double maxTextScale = 1.2;

  @override
  Widget build(BuildContext context) {
    final look = GlassDatePickerStyleInternal.resolve(context, style);
    final text = GlassTextScale.of(
      context,
      max: maxTextScale,
      role: GlassDatePickerStyleInternal.labelRole,
    );
    final heading = GlassTextScale.of(
      context,
      max: maxTextScale,
      role: GlassDatePickerStyleInternal.titleRole,
    );
    final weekdays = GlassTextScale.of(
      context,
      max: maxTextScale,
      role: GlassDatePickerStyleInternal.weekdayRole,
    );
    final days = GlassTextScale.fixed(context);
    final title = heading.resolve(look.titleTextStyle!);
    final weekday = weekdays.resolve(look.weekdayTextStyle!);
    final day = days.resolve(look.dayTextStyle!);
    final selectedDay = days.resolve(look.selectedDayTextStyle!);
    final highlights = look.highlightsAt(context);
    final onAccent = GlassTheme.contentColorOf(context)(
      look.accentColor!,
    );
    return text.apply(
      DefaultTextStyle(
        style: look.labelStyle(context, text),
        child: RawGlassDatePickerInternal.create(
          value: value,
          onChanged: onChanged,
          minimumDate: minimumDate,
          maximumDate: maximumDate,
          firstDayOfWeek:
              firstDayOfWeek ?? GlassLocalizations.of(context).firstDayOfWeek,
          today: today,
          focusNode: focusNode,
          autofocus: autofocus,
          restorationId: restorationId,
          defersDays: defersDays,
          dayBuilder: (context, details) => _day(
            details,
            look: look,
            onAccent: onAccent,
            highlights: highlights,
            scale: days,
            style: details.selected && details.enabled ? selectedDay : day,
          ),
          titleBuilder: (context, details) => glassPickerHighlight(
            highlights,
            states: details.states,
            child: heading.apply(
              GlassDatePickerTitleLabel(
                details: details,
                color: look.labelColor!,
                accentColor: look.accentColor!,
                style: title,
              ),
            ),
          ),
          arrowBuilder: (context, details) => glassPickerHighlight(
            highlights,
            states: details.states,
            shape: const LiquidOval(),
            child: GlassDatePickerArrowChevron(
              details: details,
              color: look.labelColor!,
            ),
          ),
          weekdayBuilder: (context, label) => Text(
            label,
            textAlign: TextAlign.center,
            textScaler: weekdays.scaler,
            style: weekday,
          ),
          monthYearBuilder: (context, details) =>
              _MonthYearWheels(details: details, look: look),
        ),
      ),
    );
  }
}

/// Package-internal members of [GlassDatePicker].
@internal
extension GlassDatePickerInternal on GlassDatePicker {
  /// Creates a calendar as [GlassDatePicker.new] does whose days mount a
  /// frame after the rest with [defersDays].
  static GlassDatePicker create({
    required DateTime value,
    required ValueChanged<DateTime>? onChanged,
    DateTime? minimumDate,
    DateTime? maximumDate,
    int? firstDayOfWeek,
    DateTime? today,
    GlassDatePickerStyle? style,
    FocusNode? focusNode,
    bool autofocus = false,
    String? restorationId,
    bool defersDays = false,
    Key? key,
  }) => GlassDatePicker._internal(
    value: value,
    onChanged: onChanged,
    minimumDate: minimumDate,
    maximumDate: maximumDate,
    firstDayOfWeek: firstDayOfWeek,
    today: today,
    style: style,
    focusNode: focusNode,
    autofocus: autofocus,
    restorationId: restorationId,
    defersDays: defersDays,
    key: key,
  );

  /// Whether the days mount a frame after the rest.
  bool get defersDays => _defersDays;
}

/// The iOS 27 time picker: the hour and minute wheels, with an AM/PM wheel
/// in 12-hour time.
///
/// UIKit: `UIDatePicker` with `.wheels` and `.time`. SwiftUI: `DatePicker`
/// with `.wheel` and `.hourAndMinute`. Flutter: `CupertinoTimerPicker` or
/// `CupertinoDatePicker` in time mode.
///
/// A wheel coming to rest on a new row calls [onChanged] once with
/// [value]'s day at the new time, bounded by [minimumDate] and
/// [maximumDate], as UIKit sends its value change when the wheel settles;
/// each row passed on the way plays a selection haptic. A new [value] turns
/// the wheels to it. In 12-hour time the hour wheel turning past 11
/// and 12 switches AM and PM, as UIKit's does. A time between two multiples
/// of [minuteInterval] is shown, and reported, rounded down to the earlier
/// one. It is 232 by 204 points and works with any renderer.
///
/// ```dart
/// GlassTimePicker(
///   value: time,
///   minuteInterval: 5,
///   onChanged: (picked) => setState(() => time = picked),
/// )
/// ```
///
/// Fidelity. Measured on iOS 27: the 232 by 204 wheels (date picker passport,
/// "Spec - overlay").
///
/// See also:
///
///  * [GlassDatePicker], the calendar of a day.
///  * [GlassCountDownPicker], the wheels of a duration.
///  * [GlassDatePickerStyle], its look.
///  * [RawGlassWheel], the wheel it is built on.
class const GlassTimePicker({
  /// The time shown; its day is kept when a wheel turns.
  required final DateTime value,

  /// Called with the new time when a wheel comes to rest on a new row;
  /// null disables the wheels.
  required final ValueChanged<DateTime>? onChanged,

  /// The step of the minute wheel in minutes, a divisor of 60 from 1 to 30
  /// (UIKit `minuteInterval`).
  final int minuteInterval = 1,

  /// Whether times use 24 hours; null follows the platform's
  /// [MediaQueryData.alwaysUse24HourFormat] (the device's 24-Hour Time
  /// setting on iOS), as UIKit follows the locale's.
  final bool? use24HourFormat,

  /// The earliest moment that can be picked; null for no limit.
  ///
  /// The wheels honor its time on its day.
  final DateTime? minimumDate,

  /// The latest moment that can be picked; null for no limit.
  ///
  /// The wheels honor its time on its day.
  final DateTime? maximumDate,

  /// The look, over the theme's and the picker's defaults.
  final GlassDatePickerStyle? style,
  super.key,
}) extends StatefulWidget {
  /// Creates wheels showing [value]'s time.
  this
    : assert(
        minuteInterval >= 1 && minuteInterval <= 30 && 60 % minuteInterval == 0,
        'minuteInterval must divide 60 and lie in 1 to 30.',
      );

  @override
  State<GlassTimePicker> createState() => _TimeWheelsState();
}
