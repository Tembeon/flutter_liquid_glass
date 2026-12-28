part of 'date_picker.dart';

/// A duration in hours and minutes on two wheels, as a timer sets it.
///
/// UIKit: `UIDatePicker` with `datePickerMode = .countDownTimer` and
/// `countDownDuration`. Flutter: `CupertinoTimerPicker` in
/// `CupertinoTimerPickerMode.hm`.
///
/// The hour wheel runs from 0 to 23 and stops at its ends; the minute
/// wheel loops through the multiples of [minuteInterval]. Each number
/// stands right-aligned before its unit, "hour" or "hours" and "min" in 17
/// point semibold, which stay where they are while the wheels turn. The
/// minutes stand in one place in every language, and the hours as far before
/// them as the widest of the units and of the hour's name
/// ([GlassLocalizations.hourLabel]) needs. A wheel coming
/// to rest on a new row calls [onChanged] once with the duration; a
/// count-down never rests at zero: wheels that stop on 0:00 report one
/// [minuteInterval] and the minute wheel turns on to it. A [value] between two
/// multiples of the interval shows floored to the earlier one, and one under
/// an interval shows as one.
///
/// ```dart
/// GlassCountDownPicker(
///   value: timer,
///   onChanged: (picked) => setState(() => timer = picked),
/// )
/// ```
///
/// They have one size, in the middle of a wider place and drawn smaller in a
/// narrower one (not measured).
///
/// Fidelity. Measured on the iOS 27.2 simulator, and the places of the hours in
/// seven languages on 27.3: the size, the columns, the units, the band 9 points
/// in from either side and the rules for zero and for values set from code
/// (date picker passport, "Recheck: count-down layout"; date picker API
/// passport, "Time, dateAndTime and countDownTimer wheels"). The wheels' rows
/// and fade are the calendar's month and year wheels'.
///
/// See also:
///
///  * [GlassTimePicker], the wheels of a time of day.
///  * [GlassDatePickerStyle], its look.
///  * [RawGlassWheel], the wheel it is built on.
class const GlassCountDownPicker({
  /// The duration shown, as [shownFor] gives it.
  required final Duration value,

  /// Called with the duration when a wheel comes to rest on a new row;
  /// null disables the wheels, but for a turn under way: it ends under the
  /// finger, and the callback the picker had hears it.
  ///
  /// Set the value first, then save it: a picker goes back to the old value
  /// if the app has not set the new one by the next frame.
  required final ValueChanged<Duration>? onChanged,

  /// The step of the minute wheel in minutes, a divisor of 60 from 1 to
  /// 30 (UIKit `minuteInterval`).
  final int minuteInterval = 1,

  /// The picker's focus node, which has focus while any of its wheels does;
  /// focusing it focuses the first wheel, the hours'. Null makes one.
  final FocusNode? focusNode,

  /// Whether the first wheel takes focus when the picker is first built.
  final bool autofocus = false,

  /// The picker's states: disabled without [onChanged], focused while any
  /// of its wheels has focus, hovered while a pointer is over one, and
  /// dragged while a finger drags one. A state the app writes there, such
  /// as selected or error, stays.
  final WidgetStatesController? statesController,

  /// The look, over the theme's and the picker's defaults.
  final GlassDatePickerStyle? style,
  super.key,
}) extends StatefulWidget {
  /// Creates wheels showing [value].
  this
    : assert(
        minuteInterval >= 1 && minuteInterval <= 30 && 60 % minuteInterval == 0,
        'minuteInterval divides an hour: 1, 2, 3, 4, 5, 6, 10, 12, 15, '
        '20 or 30, not $minuteInterval.',
      );

  /// The size of the wheels.
  static const Size _size = Size(320, WheelLook.height);

  /// The duration the wheels show for [value]: floored to [minuteInterval],
  /// at least one interval and at most 23 hours and the last multiple of
  /// the interval, as UIKit reads back `countDownDuration` (3725 seconds
  /// with an interval of 5 read 3600; 100 with 15 read 900).
  static Duration shownFor(Duration value, {int minuteInterval = 1}) {
    final minutes = value.inMinutes - value.inMinutes % minuteInterval;
    return Duration(
      minutes: minutes.clamp(minuteInterval, 24 * 60 - minuteInterval),
    );
  }

  @override
  State<GlassCountDownPicker> createState() => _CountDownState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<Duration>('value', value))
      ..add(
        ObjectFlagProperty<ValueChanged<Duration>>.has('onChanged', onChanged),
      )
      ..add(IntProperty('minuteInterval', minuteInterval, defaultValue: 1))
      ..add(
        DiagnosticsProperty<FocusNode>(
          'focusNode',
          focusNode,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>('autofocus', autofocus, defaultValue: false),
      )
      ..add(
        DiagnosticsProperty<WidgetStatesController>(
          'statesController',
          statesController,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassDatePickerStyle>(
          'style',
          style,
          defaultValue: null,
        ),
      );
  }
}

class _CountDownState()
    extends State<GlassCountDownPicker>
    with _AnsweredWheels<GlassCountDownPicker> {
  static const _hourRows = 24;

  late int _hours;
  late int _minutes;

  int get _step => widget.minuteInterval;

  @override
  bool _takes(GlassCountDownPicker widget) => widget.onChanged != null;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(GlassCountDownPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value ||
        widget.minuteInterval != oldWidget.minuteInterval) {
      _sync();
    }
  }

  @override
  void _sync() {
    final shown = GlassCountDownPicker.shownFor(
      widget.value,
      minuteInterval: _step,
    );
    _hours = shown.inHours;
    _minutes = shown.inMinutes % 60;
  }

  void _rested() {
    if (_hours == 0 && _minutes == 0) setState(() => _minutes = _step);
    final shown = GlassCountDownPicker.shownFor(
      widget.value,
      minuteInterval: _step,
    );
    if (_hours == shown.inHours && _minutes == shown.inMinutes % 60) return;
    _ask(
      () => _answering.onChanged?.call(
        Duration(hours: _hours, minutes: _minutes),
      ),
    );
  }

  @override
  Widget _buildWheels(BuildContext context) {
    final look = GlassDatePickerStyleInternal.resolve(context, widget.style);
    final loc = GlassLocalizations.of(context);
    final enabled = _takes(widget);
    const geometry = _MonthYearMetrics.geometry;
    final wheelLook = GlassPickerStyleInternal.resolve(context, look.wheels);
    final fixed = GlassTextScale.fixed(context).inRow;
    final unit = fixed.resolve(
      GlassTheme.textStyleOf(
        context,
        GlassTextRole.headline,
      ).merge(TextStyle(color: look.labelColor)),
    );
    double widest(Iterable<String> words) =>
        _widestOf(words, scale: fixed, style: unit, context: context);
    // By the longest word, so that the numbers stay as the hours turn.
    final hoursRoom = math.max(
      widest([
        for (var hours = 0; hours < _hourRows; hours++)
          loc.countDownHoursUnit(hours),
        loc.countDownMinutesUnit,
      ]),
      math.min(widest([loc.hourLabel]), _CountDownMetrics.longestName),
    );
    final hoursUnit = _CountDownMetrics.minutesStart - hoursRoom;
    Widget column({
      required double start,
      required double end,
      required double digitsEnd,
      required int count,
      required int value,
      required bool looping,
      required String Function(int) text,
      required String label,
      required Object rowsKey,
      required void Function(int row, int laps) onRowChanged,
      required _WheelPart part,
    }) => PositionedDirectional(
      start: start,
      width: end - start,
      top: 0,
      bottom: 0,
      child: _wheel(
        geometry: geometry,
        look: wheelLook,
        count: count,
        looping: looping,
        animated: true,
        text: text,
        value: value,
        label: label,
        rowsKey: rowsKey,
        alignment: AlignmentDirectional.centerEnd,
        padding: EdgeInsetsDirectional.only(end: end - digitsEnd),
        enabled: enabled,
        onRowChanged: onRowChanged,
        part: part,
        context: context,
      ),
    );
    Widget units(double start, String text) => PositionedDirectional(
      start: start,
      top: _CountDownMetrics.unitTop,
      child: IgnorePointer(
        // The wheels say what they count.
        child: ExcludeSemantics(
          child: Text(
            text,
            style: unit,
            maxLines: 1,
            textScaler: fixed.scaler,
            textHeightBehavior: fixed.lineBehavior,
          ),
        ),
      ),
    );
    return _WheelGroup(
      wheels: 2,
      onTurnEnd: _rested,
      enabled: enabled,
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      statesController: widget.statesController,
      builder: (context, parts) => DefaultTextStyle(
        style: look.labelStyle(context, fixed),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox.fromSize(
            size: GlassCountDownPicker._size,
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: pickerFrame(
                    look: wheelLook,
                    bandHeight: _MonthYearMetrics.band,
                    bandInset: _WheelMetrics.bandInset,
                    fade: geometry.fade,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        column(
                          start: 0,
                          end: _CountDownMetrics.minutesStart,
                          digitsEnd: hoursUnit - _CountDownMetrics.unitGap,
                          count: _hourRows,
                          looping: false,
                          value: _hours,
                          text: loc.formatDigits,
                          label: loc.hourLabel,
                          rowsKey: loc,
                          onRowChanged: (row, laps) =>
                              setState(() => _hours = row),
                          part: parts[0],
                        ),
                        column(
                          start: _CountDownMetrics.minutesStart,
                          end: _CountDownMetrics.minutesColumnEnd,
                          digitsEnd: _CountDownMetrics.minutesEnd,
                          count: 60 ~/ _step,
                          looping: true,
                          value: _minutes ~/ _step,
                          text: (int i) => loc.formatDigits(i * _step),
                          label: loc.minuteLabel,
                          rowsKey: (_step, loc),
                          onRowChanged: (row, laps) =>
                              setState(() => _minutes = row * _step),
                          part: parts[1],
                        ),
                      ],
                    ),
                  ),
                ),
                units(hoursUnit, loc.countDownHoursUnit(_hours)),
                units(
                  _CountDownMetrics.minutesEnd + _CountDownMetrics.unitGap,
                  loc.countDownMinutesUnit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Where a count-down's numbers and units stand in its 320 points (measured on
/// the iOS 27.2 simulator's picker): the minutes right-aligned to 188.33 points
/// in, each number 9.34 points before its unit, the units' 21.33 point line
/// 98.33 down. Each wheel takes the touches of its column, UIKit's 78 to 158
/// and 163 to 243 (date picker passport): the hour wheel from the start to 158,
/// its unit included, and the minute wheel from 158 to 243. A wheel magnifies
/// its band about its box's middle, where UIKit grows the number from its
/// leading edge: the band's hours stand within two points of UIKit's, its
/// minutes about 5 points before them (NEAR).
///
/// The hours' unit has room for the widest of its words, of the minutes' unit
/// and of the hour's name, and begins where that room does, which ends with the
/// column: 45.7 points for "hours" in English, 35.7 in Hungarian, whose "óra"
/// is narrower than "perc", and 56.7 in German, whose "Std." has the room of
/// "Stunde". NEAR: the places are measured on the iOS 27.3 simulator, in
/// English, French, Swedish, Japanese, Korean, German and Hungarian; what iOS
/// compares there is read off the widths. The German minutes stand 1 point
/// further out there.
abstract final class _CountDownMetrics() {
  static const double minutesEnd = 188.33;
  static const double unitGap = 9.34;
  static const double unitTop = 98.33;
  static const double minutesStart = 158;
  static const double minutesColumnEnd = 243;

  /// The most room the hour's name gets, which nothing draws: the number, 29
  /// points wide in the band, stays on it.
  static const double longestName =
      minutesStart - unitGap - 29 - _WheelMetrics.bandInset;
}
