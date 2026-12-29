part of 'date_picker.dart';

/// One of UIKit's picker wheels: a column of rows on a cylinder behind a
/// band that shows the selected row larger and in full, every other row
/// smaller, at [_wheelFadedOpacity] and darkened toward the
/// cylinder's edges. Focused from the keyboard or under a mouse, its
/// selected row draws the focus ring and the hover wash, [highlightPadding]
/// inside the wheel. Its rows are built again only where [rowsKey], what
/// [text] reads, [count] or the style changes.
Widget _wheel({
  required _WheelGeometry geometry,
  required GlassPickerStyle look,
  required int count,
  required String Function(int) text,
  required int value,
  required bool enabled,
  required String label,
  required Object rowsKey,
  required BuildContext context,
  required _WheelPart part,
  void Function(int row, int laps)? onRowChanged,
  bool looping = true,
  bool animated = false,
  AlignmentGeometry alignment = Alignment.center,
  EdgeInsetsGeometry padding = EdgeInsets.zero,
  EdgeInsetsGeometry highlightPadding = EdgeInsets.zero,
}) {
  final scale = GlassTextScale.fixed(context).inRow;
  final style = scale.resolve(look.textStyle!);
  final wheel = RawGlassWheel(
    itemCount: count,
    value: value,
    onChanged: enabled ? (_) {} : null,
    onRowChanged: onRowChanged,
    focusNode: part.focusNode,
    autofocus: part.autofocus,
    statesController: part.statesController,
    looping: looping,
    animated: animated,
    cylinder: geometry.cylinder,
    decelerationRate: geometry.decelerationRate,
    magnification: WheelLook.selectedTitleSize / WheelLook.titleSize,
    overAndUnderCenterOpacity: _wheelFadedOpacity,
    rowsKey: (rowsKey, style, scale),
    semanticLabel: label,
    rowLabel: text,
    selectionBuilder: (context, selection) => Padding(
      padding: highlightPadding,
      child: glassPickerHighlight(
        look.highlightsAt(context),
        states: selection.statesListenable,
        child: const SizedBox.expand(),
      ),
    ),
    rowBuilder: (context, row) => Padding(
      padding: padding,
      // Not cut to the row: a script with tall lines keeps its middle on the
      // row's.
      child: OverflowBox(
        alignment: alignment,
        minWidth: 0,
        minHeight: 0,
        maxHeight: double.infinity,
        child: Text(
          text(row),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textScaler: scale.scaler,
          textHeightBehavior: scale.lineBehavior,
          style: style,
        ),
      ),
    ),
  );
  return Semantics(
    container: true,
    sortKey: OrdinalSortKey(part.place),
    child: FocusTraversalOrder(
      order: NumericFocusOrder(part.place),
      child: wheel,
    ),
  );
}

/// How wide the widest of [words] is on one line of [style], at [scale].
double _widestOf(
  Iterable<String> words, {
  required GlassTextScale scale,
  required TextStyle style,
  required BuildContext context,
}) => words
    .toSet()
    .map(
      (word) => scale
          .measure(
            word,
            style,
            textDirection: Directionality.of(context),
            maxLines: 1,
          )
          .size
          .width,
    )
    .reduce(math.max);

/// The state of a compound picker whose value its app keeps: once the wheels
/// reported one, they show in the next build what the app answered, the same
/// value, another or none.
mixin _AnsweredWheels<T extends StatefulWidget> on State<T> {
  // Whether a value was reported since the last build.
  bool _asked = false;

  /// The last widget whose app takes a value: a turn the app disabled the
  /// picker in ends too, and is reported there.
  late T _answering;

  /// Whether the app of [widget] takes a value.
  bool _takes(T widget);

  /// Stands the wheels on the widget's value.
  void _sync();

  /// Builds the wheels where they stand.
  Widget _buildWheels(BuildContext context);

  @override
  void initState() {
    super.initState();
    _answering = widget;
  }

  @override
  void didUpdateWidget(T oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_takes(widget)) _answering = widget;
  }

  /// Reports a value to the app through [report].
  void _ask(VoidCallback report) {
    // Before the app hears it: an app that throws took no value.
    setState(() => _asked = true);
    tellApp(report);
  }

  @override
  @nonVirtual
  Widget build(BuildContext context) {
    if (_asked) {
      _asked = false;
      _sync();
    }
    return _buildWheels(context);
  }
}

/// What a compound picker gives one of its wheels: its place for a screen
/// reader and for Tab, wherever it stands, and its focus and states.
typedef _WheelPart = ({
  double place,
  FocusNode focusNode,
  bool autofocus,
  WidgetStatesController statesController,
});

/// The wheels of a compound picker, one control to its app: [focusNode] has
/// focus while any wheel does and hands focus given to it to the first,
/// and [statesController] shows disabled without
/// [enabled], focused while any wheel has focus, hovered while a pointer is
/// over any, and dragged while a finger drags one, not through the glide
/// that follows. A state the app keeps there, such as selected or error,
/// stays. Each turn of a wheel that ends calls [onTurnEnd], one that came
/// back to its row included.
///
/// A screen reader and Tab go through the wheels in the order [builder] gets
/// them, from the wheel [first] on where a language says that one first.
class const _WheelGroup({
  required final int wheels,
  required final VoidCallback onTurnEnd,
  required final bool enabled,
  required final FocusNode? focusNode,
  required final bool autofocus,
  required final WidgetStatesController? statesController,
  required final Widget Function(BuildContext context, List<_WheelPart> parts)
  builder,
  final int first = 0,
}) extends StatefulWidget {
  @override
  State<_WheelGroup> createState() => _WheelGroupState();
}

class _WheelGroupState() extends State<_WheelGroup> {
  late List<WidgetStatesController> _states = _statesFor(widget.wheels);
  late Listenable _parts = Listenable.merge(_states);
  late List<FocusNode> _nodes = _nodesFor(widget.wheels);
  final _tabOrder = OrderedTraversalPolicy();

  List<WidgetStatesController> _statesFor(int wheels) => [
    for (var i = 0; i < wheels; i++) WidgetStatesController(),
  ];

  List<FocusNode> _nodesFor(int wheels) => [
    for (var i = 0; i < wheels; i++) FocusNode(),
  ];

  @override
  void didUpdateWidget(_WheelGroup oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.wheels == oldWidget.wheels) return;
    final old = [..._states, ..._nodes.skip(widget.wheels)];
    _states = _statesFor(widget.wheels);
    _parts = Listenable.merge(_states);
    _nodes = [
      ..._nodes.take(widget.wheels),
      ..._nodesFor(math.max(0, widget.wheels - oldWidget.wheels)),
    ];
    // After the frame: a disposal; a wheel that goes writes its states until
    // it unmounts, as the frame ends.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      for (final part in old) {
        part.dispose();
      }
    });
  }

  @override
  void dispose() {
    for (final part in <ChangeNotifier>[..._states, ..._nodes]) {
      part.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ControlGroup(
    focusNode: widget.focusNode,
    entry: _nodes[widget.first],
    enabled: widget.enabled,
    statesController: widget.statesController,
    parts: _parts,
    states: () => {for (final states in _states) ...states.value},
    child: NotificationListener<WheelTurnEnd>(
      onNotification: (_) {
        widget.onTurnEnd();
        return true;
      },
      // A node of its own, or the places would sort the wheels of two pickers
      // on a page into one another.
      child: Semantics(
        container: true,
        child: FocusTraversalGroup(
          policy: _tabOrder,
          child: widget.builder(context, [
            for (var i = 0; i < _states.length; i++)
              (
                place: i == widget.first ? -1 : i.toDouble(),
                focusNode: _nodes[i],
                autofocus: i == widget.first && widget.autofocus,
                statesController: _states[i],
              ),
          ]),
        ),
      ),
    ),
  );
}

/// A wheel's box across the platter, from its left edge.
typedef _WheelColumn = ({double left, double width});

/// The cylinder, the edge darkening and the deceleration of one of UIKit's
/// picker wheels.
@immutable
class const _WheelGeometry({
  /// The cylinder the rows turn on.
  required final GlassPickerCylinder cylinder,

  /// How the rows outside the band fade toward the wheel's top and bottom.
  required final GlassWheelFade fade,

  /// How fast a fling slows down.
  final ScrollDecelerationRate decelerationRate = ScrollDecelerationRate.normal,
}) {}

/// The layout of the time wheels on an iPhone 16 Pro (232 x 204 platter): the
/// column view 218 x 172 inside, the band 200 x 32 centered, the hour and
/// minute labels centered 73.5 and 148.5 points from the platter's leading
/// edge, the rows 32 apart on the cylinder of a 172 point wheel.
abstract final class _WheelMetrics() {
  static const double inset = 7;
  static const double top = 16;
  static const double band = 32;
  static const double bandInset = 9;
  static const double column = 72;

  /// The 24-hour hour wheel, labels centered 73.5 points in.
  static const _WheelColumn hour24 = (left: 73.5 - column / 2, width: column);

  /// The 24-hour minute wheel, labels centered 148.5 points in.
  static const _WheelColumn minute24 = (
    left: 148.5 - column / 2,
    width: column,
  );

  /// The 12-hour hour wheel: its numbers end 51.33 points in (55 at the
  /// band's size), so one and two digits share their trailing edge; the
  /// box reaches past them so the band's magnified numbers are not cut.
  static const _WheelColumn hour12 = (left: 0, width: 60);

  /// The space after the 12-hour hour numbers in [hour12].
  static const double hour12End = 60 - 51.33;

  /// The 12-hour minute wheel, labels centered 110.67 points in.
  static const _WheelColumn minute12 = (left: 110.67 - 30, width: 60);

  /// The AM/PM wheel: its labels start 158 points in (156 at the band's
  /// size), [meridiemStart] into a box centred 178 in, as wide as the minute
  /// wheel leaves it: a language's own halves of the day are longer than
  /// "AM".
  static const _WheelColumn meridiem = (
    left: 110.67 + 30,
    width: 2 * (178 - 110.67 - 30),
  );

  /// The space before the AM/PM labels in [meridiem].
  static const double meridiemStart = 158 - (110.67 + 30);

  /// The space between the sides of [meridiem] and its highlight, 56 wide.
  static const EdgeInsets meridiemHighlight = EdgeInsets.symmetric(
    horizontal: 178 - 110.67 - 30 - 28,
  );

  /// The width of UIKit's AM/PM wheel. Right to left that wheel swaps
  /// sides, mirrored onto the left, and the hour and minute wheels move this
  /// far right, hours still left of minutes. Measured on the iOS 27.2
  /// simulator (en_US@hours=h12): both moved 70.0 points and the AM/PM
  /// labels lay within 1.3 points of their mirror; 24-hour wheels keep their
  /// places.
  static const double meridiemWheel = 70;

  /// [meridiem] on the platter's other side.
  static const _WheelColumn mirroredMeridiem = (
    left: 232 - (178 + (178 - 110.67 - 30)),
    width: 2 * (178 - 110.67 - 30),
  );

  /// The AM/PM wheel where a language says the half of the day first: its
  /// labels centered 58 points in.
  ///
  /// Measured on the iOS 27.3 simulator in Korean, in the wheels of a page:
  /// the middles of the three stand 54 and 72 points apart. NEAR: that they
  /// stand in the middle of this platter, as the English ones do.
  static const _WheelColumn leadingMeridiem = (
    left: 58 - (178 - 110.67 - 30),
    width: 2 * (178 - 110.67 - 30),
  );

  /// How far right of [hour12] and [minute12] the hours and the minutes
  /// stand after [leadingMeridiem].
  static const double afterLeadingMeridiem = 73.33;

  /// The cylinder of a 172 point wheel with rows 32 apart: 16 rows a
  /// turn on a radius of 82.55, its neighbours 31.4, 56.9 and 72.2 points
  /// from the middle (UIKit's 31.3, 56.7 and 71.9).
  ///
  /// The fade is read from lossless screenshots of the wheels on an iPhone
  /// 16 Pro (dark, 07:41): the contrast of each pixel row of the digits
  /// against the platter, native over ours, times the mask that drew ours;
  /// the rows then show 0.33, 0.22 and 0.05 of the band's contrast at 31,
  /// 57 and 72 points out.
  ///
  /// NEAR: the deceleration, fast from a drag of 64 points that turned two
  /// rows. A fling of these wheels is not measured; the wheels of a date
  /// slow down at the normal rate.
  static const geometry = _WheelGeometry(
    decelerationRate: ScrollDecelerationRate.fast,
    cylinder: GlassPickerCylinder(height: 172, row: 32),
    fade: GlassWheelFade([
      GlassWheelFadeStop(16, 1),
      GlassWheelFadeStop(22, 0.86),
      GlassWheelFadeStop(26, 0.855),
      GlassWheelFadeStop(30, 0.83),
      GlassWheelFadeStop(34, 0.815),
      GlassWheelFadeStop(38, 0.81),
      GlassWheelFadeStop(52, 0.62),
      GlassWheelFadeStop(55, 0.55),
      GlassWheelFadeStop(58, 0.455),
      GlassWheelFadeStop(61, 0.39),
      GlassWheelFadeStop(70, 0.15),
      GlassWheelFadeStop(72, 0.1),
      GlassWheelFadeStop(86, 0),
    ]),
  );
}

/// Where the months and the years stand: the boxes of their wheels, the space
/// before the names in the months' and around their highlight.
typedef _MonthYearPlaces = ({
  _WheelColumn month,
  double monthStart,
  EdgeInsetsGeometry monthHighlight,
  _WheelColumn year,
});

/// The layout of the calendar's month and year wheels on an iPhone 16 Pro (the
/// 320 x 332 calendar, fixture ios27-device/date_picker/month-year.json): the
/// picker 288 x 216 at 16 x 76.84 in the platter, the band 288 x 34 across its
/// middle, the month names left-aligned at 54 points from the platter's leading
/// edge in the band (57.95 outside it), the years centered 230 points in.
abstract final class _MonthYearMetrics() {
  /// The width of the wheels.
  static const double width = 288;

  static const double band = 34;

  /// The center of the month wheel's box, from the wheels' leading edge:
  /// the wheel magnifies its band about its box's center, and the band's
  /// month names start at 38 points while the others start at 41.95, so
  /// the center sits where 1 + 2.5 / 21 of that offset lands: 75.13.
  static const double _monthCenter = 75.13;

  static const double _yearLeft = 213.9 - 40;

  /// The wheels where the months stand first.
  ///
  /// The year wheel's box is centered on the years (213.9 points in), and the
  /// month wheel's as far from its center as that one stands: a month's name
  /// has 132 points, about UIKit's column of 133. Its highlight is 152 wide.
  static const _MonthYearPlaces monthFirst = (
    month: (
      left: 2 * _monthCenter - _yearLeft,
      width: 2 * (_yearLeft - _monthCenter),
    ),
    monthStart: 41.95 - (2 * _monthCenter - _yearLeft),
    monthHighlight: EdgeInsets.symmetric(
      horizontal: _yearLeft - _monthCenter - 76,
    ),
    year: (left: _yearLeft, width: 80),
  );

  /// The wheels where a language puts the year first, for its widest year and
  /// month of [year] and [month] points at the rows' size.
  ///
  /// Each column is [_columnRoom] wider than its widest word, and the two stand
  /// [_columnGap] apart in the middle, the years in the middle of theirs and
  /// the months from the start of theirs. NEAR: a law of ours for the places
  /// measured on the iOS 27.3 simulator in Japanese, Korean and Hungarian,
  /// which it meets within about 3 points in the band; the Hungarian months
  /// outside it begin 4 points before those in it there.
  ///
  /// The month wheel's box reaches as far before its column as over it, under
  /// the years': the wheel magnifies its band about its box's middle, so all of
  /// its words begin at one place.
  static _MonthYearPlaces yearFirst({
    required double year,
    required double month,
  }) {
    final yearWidth = math.min(year + _columnRoom, width / 2);
    final monthWidth = math.min(
      month + _columnRoom,
      width - yearWidth - _columnGap,
    );
    final left = (width - yearWidth - _columnGap - monthWidth) / 2;
    return (
      month: (
        left: left + yearWidth + _columnGap - monthWidth,
        width: 2 * monthWidth,
      ),
      monthStart: monthWidth,
      // From where the years end.
      monthHighlight: EdgeInsetsDirectional.only(
        start: monthWidth - _columnGap,
      ),
      year: (left: left, width: yearWidth),
    );
  }

  /// What a column is wider than its widest word: UIKit's are 133 points for
  /// the months and 75 for the years in English.
  static const double _columnRoom = 24;

  /// The space between the columns, UIKit's.
  static const double _columnGap = 5;

  /// The cylinder of a 216 point picker, its neighbours 31.4, 58.4, 77.7
  /// and 87.2 points from the middle (the device's 31.3, 58.3, 77.6 and
  /// 87.1); the rows fade as any 216 point picker's.
  static const geometry = _WheelGeometry(
    cylinder: GlassPickerCylinder(height: WheelLook.height, row: 32),
    fade: pickerWheelFade,
  );
}
