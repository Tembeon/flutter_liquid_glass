part of 'date_picker.dart';

/// A month and a year on two wheels in place.
///
/// UIKit: `UIDatePicker` with `datePickerMode = .yearAndMonth` and the
/// wheels style. Flutter: `CupertinoDatePicker` in
/// `CupertinoDatePickerMode.monthYear`.
///
/// The wheels are the calendar's own, those a tap on its month title
/// shows: the month wheel loops and the year wheel runs from 1 to 9999. A
/// wheel coming to rest on a new row calls [onChanged] once with the first
/// day of that month, at midnight, moved into [minimumDate] and
/// [maximumDate] by month; a new [value] turns the wheels to it, so an app
/// that sets the value it gets turns a wheel back from a month out of
/// bounds, as UIKit's roll back.
///
/// ```dart
/// GlassMonthYearPicker(
///   value: month,
///   onChanged: (picked) => setState(() => month = picked),
/// )
/// ```
///
/// The wheel of years stands first where the language of the app says so:
/// [GlassLocalizations.yearComesFirst]. The two then stand in the middle, as
/// far apart as their widest words need.
///
/// They have one size, in the middle of a wider place and drawn smaller in a
/// narrower one (not measured).
///
/// Fidelity. Measured on iOS 27: the wheels, their rows and their fade in the
/// calendar's overlay, with a month column of 133 points (date picker passport,
/// "Spec - month and year wheels" and "Recheck"). They stand alone in that
/// overlay's 288 by 216, where UIKit's yearAndMonth picker is 320 by 216 like
/// its other wheels, its columns not measured. Measured on the iOS 27.3
/// simulator: the places of years before months in Japanese, Korean and
/// Hungarian, which these meet within about 3 points (NEAR).
///
/// See also:
///
///  * [GlassDatePicker], whose title shows the same wheels.
///  * [RawGlassDatePicker.monthYearBuilder], which places them in a calendar.
///  * [GlassDatePickerStyle], their look.
class const GlassMonthYearPicker({
  /// The month shown, moved into [minimumDate] and [maximumDate] by month;
  /// its day and time are not read.
  required final DateTime value,

  /// Called with the first day of the month a wheel comes to rest on;
  /// null disables the wheels, but for a turn under way: it ends under the
  /// finger, and the callback the picker had hears it.
  ///
  /// Set the value first, then save it: a picker goes back to the old value
  /// if the app has not set the new one by the next frame.
  required final ValueChanged<DateTime>? onChanged,

  /// The earliest month that can be picked; null for no limit.
  ///
  /// Later than [maximumDate], both are ignored, as UIKit ignores them.
  final DateTime? minimumDate,

  /// The latest month that can be picked; null for no limit.
  final DateTime? maximumDate,

  /// The picker's focus node, which has focus while any of its wheels does;
  /// focusing it focuses the first wheel. Null makes one.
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
}) extends StatelessWidget {
  /// Creates wheels showing [value]'s month and year.
  this;

  /// The size of the wheels.
  static const Size _size = Size(_MonthYearMetrics.width, WheelLook.height);

  @override
  Widget build(BuildContext context) {
    final look = GlassDatePickerStyleInternal.resolve(context, style);
    final onChanged = this.onChanged;
    final bounds = GlassDateBounds(minimumDate, maximumDate);
    final wheels = _MonthYearWheels(
      look: look,
      enabled: onChanged != null,
      focusNode: focusNode,
      autofocus: autofocus,
      statesController: statesController,
      details: GlassDatePickerMonthYearDetails(
        month: bounds.clampMonth(value),
        bounds: bounds,
        onChanged: (month) => onChanged?.call(bounds.clampMonth(month)),
      ),
    );
    return DefaultTextStyle(
      style: look.labelStyle(context, GlassTextScale.fixed(context)),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox.fromSize(
          size: _size,
          child: wheels,
        ),
      ),
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<DateTime>('value', value))
      ..add(
        ObjectFlagProperty<ValueChanged<DateTime>>.has('onChanged', onChanged),
      )
      ..add(
        DiagnosticsProperty<DateTime>(
          'minimumDate',
          minimumDate,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<DateTime>(
          'maximumDate',
          maximumDate,
          defaultValue: null,
        ),
      )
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

/// The calendar's month and year wheels, shown in place of the day grid
/// after a tap on the month title.
///
/// The month wheel loops and the year wheel runs from 1 to 9999 whatever
/// the bounds, as UIKit's do. A wheel coming to rest on a new row reports
/// the year and month, as UIKit sends its value change when the wheel
/// settles; a month outside the bounds comes back clamped, and the wheels
/// turn to it.
class const _MonthYearWheels({
  required final GlassDatePickerMonthYearDetails details,
  required final GlassDatePickerStyle look,
  final bool enabled = true,
  final FocusNode? focusNode,
  final bool autofocus = false,
  final WidgetStatesController? statesController,
}) extends StatefulWidget {
  @override
  State<_MonthYearWheels> createState() => _MonthYearWheelsState();
}

class _MonthYearWheelsState()
    extends State<_MonthYearWheels>
    with _AnsweredWheels<_MonthYearWheels> {
  GlassDatePickerMonthYearDetails get _details => widget.details;
  static const _years = 9999;

  @override
  bool _takes(_MonthYearWheels widget) => widget.enabled;

  late int _month;
  late int _year;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_MonthYearWheels oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_details.month != oldWidget.details.month) _sync();
  }

  @override
  void _sync() {
    _month = _details.month.month;
    _year = _details.month.year.clamp(1, _years);
  }

  void _rested() {
    final shown = _details.month;
    if (_year == shown.year && _month == shown.month) return;
    _ask(() => _answering.details.onChanged(DateTime(_year, _month)));
  }

  @override
  Widget _buildWheels(BuildContext context) {
    final look = widget.look;
    final loc = GlassLocalizations.of(context);
    final yearFirst = loc.yearComesFirst;
    const geometry = _MonthYearMetrics.geometry;
    final wheelLook = GlassPickerStyleInternal.resolve(context, look.wheels);
    double widest(Iterable<String> words) => _widestOf(
      words,
      scale: GlassTextScale.fixed(context).inRow,
      style: wheelLook.textStyle!,
      context: context,
    );
    final places = yearFirst
        ? _MonthYearMetrics.yearFirst(
            year: widest([loc.yearName(_years)]),
            month: widest([for (var i = 1; i <= 12; i++) loc.monthName(i)]),
          )
        : _MonthYearMetrics.monthFirst;
    return _WheelGroup(
      wheels: 2,
      first: yearFirst ? 1 : 0,
      onTurnEnd: _rested,
      enabled: widget.enabled,
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      statesController: widget.statesController,
      builder: (context, parts) => pickerFrame(
        look: wheelLook,
        bandHeight: _MonthYearMetrics.band,
        fade: geometry.fade,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            PositionedDirectional(
              start: places.month.left,
              width: places.month.width,
              top: 0,
              bottom: 0,
              child: _wheel(
                geometry: geometry,
                look: wheelLook,
                count: 12,
                animated: true,
                text: (int i) => loc.monthName(i + 1),
                value: _month - 1,
                label: loc.monthLabel,
                rowsKey: loc,
                alignment: AlignmentDirectional.centerStart,
                padding: EdgeInsetsDirectional.only(start: places.monthStart),
                highlightPadding: places.monthHighlight,
                enabled: widget.enabled,
                onRowChanged: (row, laps) => setState(() => _month = row + 1),
                part: parts[0],
                context: context,
              ),
            ),
            PositionedDirectional(
              start: places.year.left,
              width: places.year.width,
              top: 0,
              bottom: 0,
              child: _wheel(
                geometry: geometry,
                look: wheelLook,
                count: _years,
                looping: false,
                animated: true,
                text: (int i) => loc.yearName(i + 1),
                value: _year - 1,
                label: loc.yearLabel,
                rowsKey: loc,
                enabled: widget.enabled,
                onRowChanged: (row, laps) => setState(() => _year = row + 1),
                part: parts[1],
                context: context,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
