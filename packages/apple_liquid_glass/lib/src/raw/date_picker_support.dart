part of 'date_picker.dart';

extension on RawGlassDatePicker {
  GlassDateBounds get _bounds => GlassDateBounds(minimumDate, maximumDate);
}

/// A finger that drags the months, and the wheel, which turns them where it
/// scrolls sideways; up and down it scrolls the page around the calendar.
final class _PageDrag(final _RawGlassDatePickerState _calendar)
    extends DragInteraction {
  this
    : super(
        axis: Axis.horizontal,
        followsTextDirection: true,
        onStart: _calendar._dragPage,
        onUpdate: _calendar._dragPage,
        onEnd: (details) =>
            _calendar._releasePage(details.time, -details.velocity.dx),
        onCancel: (t) => _calendar._releasePage(t, 0),
      );

  @override
  late final Set<InputKind> takes = {...super.takes, InputKind.wheel};

  @override
  bool acceptsScroll(PointerScrollInput scroll) =>
      _calendar._takesScroll(scroll);

  @override
  InteractionUpdate handle(InteractionInput input) {
    if (input is! PointerScrollInput) return super.handle(input);
    _calendar._scrollPages(input);
    return InteractionUpdate.none;
  }
}

int _daysIn(DateTime month) => DateTime.utc(month.year, month.month + 1, 0).day;

/// The days of [month]'s month, in order. A local date looks up its time
/// zone as it is made, so a month's are made once for all that reads them.
List<DateTime> _datesIn(DateTime month) {
  final count = _daysIn(month);
  return [
    for (var day = 1; day <= count; day++)
      DateTime(month.year, month.month, day),
  ];
}

/// Whether [day] of a month is among the days [offered] marks.
bool _offers(int offered, int day) => offered & (1 << (day - 1)) != 0;

/// A month's built days and what they were built from.
typedef _Grid = ({
  ({
    DateTime month,
    int? picked,
    int? today,
    int offered,
    GlassDatePickerDayBuilder builder,
    int firstDayOfWeek,
  })
  key,
  Widget grid,
});

GlassDatePickerWeekdayDetails _weekday(
  GlassLocalizations loc,
  int weekday, {
  required bool narrow,
}) => GlassDatePickerWeekdayDetails(
  label: narrow ? loc.weekdayNarrow(weekday) : loc.weekdayAbbreviation(weekday),
  weekday: weekday,
);

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// The layout of the calendar at 320 points wide, as iOS 27 draws it.
abstract final class _Metrics() {
  static const double top = 16;
  static const double headerHeight = 37.67;
  static const double titleInset = 20.33;
  static const double titleButtonStart = 16;
  static const double titleButtonEnd = 4;
  static const double weekdayTop = 16;
  static const double weekdayHeight = 15.67;
  static const double gridInset = 10.33;
  static const double cell = 42.67;
  static const double row = 45.67;
  static const double gridTop = 1;
  static const double chevronButton = 43.33;
  static const double chevronEnd = 2;
  static const double grid = 7 * cell;

  /// How far a day's least target reaches past its cell on each side.
  static const double reach = (glassMinimumTargetExtent - cell) / 2;

  /// Where the month and year wheels sit in the calendar (iPhone 16 Pro,
  /// fixture ios27-device/date_picker/month-year.json): 288 x 216 at 16 x
  /// 76.84.
  static const double wheelsStart = 16;
  static const double wheelsTop = 76.84;
  static const double wheelsWidth = 288;
  static const double wheelsHeight = 216;
}

/// The calendar's layout at the text size, in the same 320 by 332 frame
/// with the same columns at every size.
enum const _Layout({
  /// The height of the header, the title and the month arrows.
  required final double headerHeight,

  /// The width of each month arrow.
  required final double chevronButton,

  /// The height of the weekday row.
  required final double weekdayHeight,
}) {
  /// The layout at the standard text sizes, as iOS 27 draws it.
  standard(
    headerHeight: _Metrics.headerHeight,
    chevronButton: _Metrics.chevronButton,
    weekdayHeight: _Metrics.weekdayHeight,
  ),

  /// The layout at the accessibility text sizes: its weekday row heads each
  /// column with one letter and its days draw [accessibleDayDisc] across.
  ///
  /// Measured on the iOS 27.2 simulator at AX3 (calendar passport,
  /// "Geometry"): the 51.67 x 51 month arrows, so a 51 tall header, and the
  /// one-letter weekdays. Derived: the weekday row is one line of footnote at
  /// AX1, 27.67 (the typography table); with the header's 13.33 that grows
  /// 25.33, as UICalendarView's own height does at AX3 (367.67 to 393). The
  /// passport's 8 point weekday insets add nothing to the 10.33 grid inset,
  /// and its 50.33 x 60 cells, a seventh of a 370 wide view, do not transfer.
  accessible(headerHeight: 51, chevronButton: 51.67, weekdayHeight: 27.67);

  /// The height of each row of a month of [weeks] weeks.
  ///
  /// At the accessibility sizes the grid keeps the five rows of a default
  /// month less what the header and the weekday row grew, and the month's
  /// weeks share it, as a month of six weeks packs its rows at the standard
  /// sizes; a month of four weeks keeps the rows of five, as it does at the
  /// standard sizes.
  double rowFor(int weeks) {
    if (this == standard) {
      return weeks > 5
          ? DatePickerCalendarMotion.sixWeekRowHeight
          : _Metrics.row;
    }
    final growth =
        headerHeight -
        _Metrics.headerHeight +
        weekdayHeight -
        _Metrics.weekdayHeight;
    return (5 * _Metrics.row - growth) / math.max(weeks, 5);
  }

  /// How far inside the pages' area, which reaches [_Metrics.reach] past the
  /// grid on each side, the pages are clipped across: at the grid's edges,
  /// or where a day's disc ends at the accessibility sizes.
  double get clipInset => _Metrics.reach - _discPast(_Metrics.cell);

  /// How far above the grid the pages paint: as far as the disc of a day in
  /// the first row of a six-week month reaches at the accessibility sizes.
  double get clipOverhang => _discPast(rowFor(6));

  double _discPast(double side) =>
      this == standard ? 0 : math.max(0, (accessibleDayDisc - side) / 2);
}
