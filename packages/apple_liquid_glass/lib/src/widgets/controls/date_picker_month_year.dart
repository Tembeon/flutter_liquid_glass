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
/// Fidelity. Measured on iOS 27: the wheels, their rows and their fade in the
/// calendar's overlay, with a month column of 133 points (date picker passport,
/// "Spec - month and year wheels" and "Recheck"). They stand alone in that
/// overlay's 288 by 216, where UIKit's yearAndMonth picker is 320 by 216 like
/// its other wheels, its columns not read.
///
/// See also:
///
///  * [GlassDatePicker], whose title shows the same wheels.
///  * [RawGlassDatePicker.monthYearBuilder], which places them in a calendar.
///  * [GlassDatePickerStyle], their look.
class GlassMonthYearPicker extends StatelessWidget {
  /// Creates wheels showing [value]'s month and year.
  const GlassMonthYearPicker({
    required this.value,
    required this.onChanged,
    this.minimumDate,
    this.maximumDate,
    this.style,
    super.key,
  });

  /// The month shown; its day and time are not read.
  final DateTime value;

  /// Called with the first day of the month a wheel comes to rest on;
  /// null disables the wheels.
  final ValueChanged<DateTime>? onChanged;

  /// The earliest month that can be picked; null for no limit.
  final DateTime? minimumDate;

  /// The latest month that can be picked; null for no limit.
  final DateTime? maximumDate;

  /// The look, over the theme's and the picker's defaults.
  final GlassDatePickerStyle? style;

  /// The size of the wheels.
  static const Size size = Size(288, 216);

  DateTime _bounded(int year, int month) {
    final picked = DateTime(year, month);
    if (minimumDate case final first?
        when picked.isBefore(DateTime(first.year, first.month))) {
      return DateTime(first.year, first.month);
    }
    if (maximumDate case final last?
        when picked.isAfter(DateTime(last.year, last.month))) {
      return DateTime(last.year, last.month);
    }
    return picked;
  }

  @override
  Widget build(BuildContext context) {
    final look = GlassDatePickerStyle.resolve(context, style);
    final onChanged = this.onChanged;
    final wheels = _MonthYearWheels(
      look: look,
      enabled: onChanged != null,
      details: GlassDatePickerMonthYear(
        month: DateTime(value.year, value.month),
        firstDate: minimumDate,
        lastDate: maximumDate,
        onChanged: (year, month) => onChanged?.call(_bounded(year, month)),
      ),
    );
    return DefaultTextStyle(
      style: look.labelStyle(GlassTextScale.fixed(context)),
      child: SizedBox.fromSize(
        size: size,
        child: wheels,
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
class _MonthYearWheels extends StatefulWidget {
  const _MonthYearWheels({
    required this.details,
    required this.look,
    this.enabled = true,
  });

  final GlassDatePickerMonthYear details;
  final GlassDatePickerStyle look;
  final bool enabled;

  @override
  State<_MonthYearWheels> createState() => _MonthYearWheelsState();
}

class _MonthYearWheelsState extends State<_MonthYearWheels> {
  GlassDatePickerMonthYear get _details => widget.details;
  static const _years = 9999;
  late int _month;
  late int _year;
  late (int, int) _emitted;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_MonthYearWheels oldWidget) {
    super.didUpdateWidget(oldWidget);
    final month = _details.month;
    if ((month.year, month.month) != _emitted) _sync();
  }

  void _sync() {
    _month = _details.month.month;
    _year = _details.month.year.clamp(1, _years);
    _emitted = (_year, _month);
  }

  bool _settled(ScrollEndNotification notification) {
    if (_emitted != (_year, _month)) {
      _emitted = (_year, _month);
      _details.onChanged(_year, _month);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final look = widget.look;
    final loc = GlassLocalizations.of(context);
    const geometry = _MonthYearMetrics.geometry;
    return NotificationListener<ScrollEndNotification>(
      onNotification: _settled,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            height: _MonthYearMetrics.band,
            child: _wheelBand(look),
          ),
          Positioned.fill(
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: geometry.fade.shade,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  PositionedDirectional(
                    start: _MonthYearMetrics.monthColumn.left,
                    width: _MonthYearMetrics.monthColumn.width,
                    top: 0,
                    bottom: 0,
                    child: _wheel(
                      geometry: geometry,
                      look: look,
                      count: 12,
                      animatesValue: true,
                      text: (int i) => loc.monthName(i + 1),
                      value: _month - 1,
                      label: loc.monthLabel,
                      alignment: AlignmentDirectional.centerStart,
                      padding: const EdgeInsetsDirectional.only(
                        start: _MonthYearMetrics.monthStart,
                      ),
                      onChanged: !widget.enabled
                          ? null
                          : (int row) => setState(() => _month = row + 1),
                      context: context,
                    ),
                  ),
                  PositionedDirectional(
                    start: _MonthYearMetrics.yearColumn.left,
                    width: _MonthYearMetrics.yearColumn.width,
                    top: 0,
                    bottom: 0,
                    child: _wheel(
                      geometry: geometry,
                      look: look,
                      count: _years,
                      looping: false,
                      animatesValue: true,
                      text: (int i) => '${i + 1}',
                      value: _year - 1,
                      label: loc.yearLabel,
                      onChanged: !widget.enabled
                          ? null
                          : (int row) => setState(() => _year = row + 1),
                      context: context,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
