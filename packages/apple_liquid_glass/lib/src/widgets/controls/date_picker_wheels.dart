part of 'date_picker.dart';

String _two(int v) => v.toString().padLeft(2, '0');

/// One of UIKit's picker wheels: a column of rows on a cylinder behind a
/// band that shows the selected row larger and in full, every other row
/// smaller, at [_wheelFadedOpacity] and darkened toward the
/// cylinder's edges. Focused from the keyboard or under a mouse, its
/// selected row draws the focus ring and the hover wash.
Widget _wheel({
  required _WheelGeometry geometry,
  required GlassDatePickerStyle look,
  required int count,
  required String Function(int) text,
  required int value,
  required ValueChanged<int>? onChanged,
  required String label,
  required BuildContext context,
  void Function(int row, int laps)? onRowChanged,
  _WheelPart? part,
  bool looping = true,
  bool animatesValue = false,
  AlignmentGeometry alignment = Alignment.center,
  EdgeInsetsGeometry padding = EdgeInsets.zero,
  Object? rowsKey,
}) {
  final scale = GlassTextScale.fixed(context);
  final style = scale.resolve(look.wheelTextStyle!);
  return RawGlassWheel(
    count: count,
    value: value,
    onChanged: onChanged,
    onRowChanged: onRowChanged,
    focusNode: part?.focusNode,
    autofocus: part?.autofocus ?? false,
    statesController: part?.statesController,
    looping: looping,
    animatesValue: animatesValue,
    cylinder: geometry.cylinder,
    magnification: WheelLook.selectedTitleSize / WheelLook.titleSize,
    overAndUnderCenterOpacity: _wheelFadedOpacity,
    rowsKey: rowsKey == null ? null : (rowsKey, style),
    semanticLabel: label,
    rowLabel: text,
    selectionBuilder: (context, selection) => glassPickerHighlight(
      look.highlightsAt(context),
      states: selection.statesListenable,
      child: const SizedBox.expand(),
    ),
    rowBuilder: (context, row) => Padding(
      padding: padding,
      child: Align(
        alignment: alignment,
        child: Text(
          text(row),
          textScaler: scale.scaler,
          style: style,
        ),
      ),
    ),
  );
}

/// What a compound picker gives one of its wheels: the first takes the
/// focus the picker's own node is given.
typedef _WheelPart = ({
  FocusNode? focusNode,
  bool autofocus,
  WidgetStatesController statesController,
});

/// The wheels of a compound picker, one control to its app: [focusNode] has
/// focus while any wheel does and hands focus given to it to the first,
/// and [statesController] shows disabled without
/// [enabled], focused while any wheel has focus, hovered while a pointer is
/// over any, and dragged while a finger drags one, not through the glide
/// that follows. A state the app keeps there, such as selected or error,
/// stays.
class const _WheelGroup({
  required final int wheels,
  required final bool enabled,
  required final FocusNode? focusNode,
  required final bool autofocus,
  required final WidgetStatesController? statesController,
  required final Widget Function(BuildContext context, List<_WheelPart> parts)
  builder,
}) extends StatefulWidget {
  @override
  State<_WheelGroup> createState() => _WheelGroupState();
}

class _WheelGroupState() extends State<_WheelGroup> {
  static const Set<WidgetState> _shownHere = {
    WidgetState.disabled,
    WidgetState.focused,
    WidgetState.hovered,
    WidgetState.dragged,
  };

  late List<WidgetStatesController> _states = _statesFor(widget.wheels);
  Set<WidgetState> _written = const {};
  final FocusNode _first = FocusNode();
  FocusNode? _ownFocus;

  FocusNode get _focus => widget.focusNode ?? (_ownFocus ??= FocusNode());

  List<WidgetStatesController> _statesFor(int wheels) => [
    for (var i = 0; i < wheels; i++)
      WidgetStatesController()..addListener(_sync),
  ];

  @override
  void initState() {
    super.initState();
    _focus.addListener(_focusChanged);
    _sync();
  }

  @override
  void didUpdateWidget(_WheelGroup oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _ownFocus)?.removeListener(_focusChanged);
      if (widget.focusNode != null) {
        _ownFocus?.dispose();
        _ownFocus = null;
      }
      _focus.addListener(_focusChanged);
    }
    if (widget.wheels != oldWidget.wheels) {
      final old = _states;
      _states = _statesFor(widget.wheels);
      for (final states in old) {
        states.dispose();
      }
    }
    final previous = oldWidget.statesController;
    if (previous != widget.statesController && previous != null) {
      previous.value = {
        for (final state in previous.value)
          if (!_written.contains(state)) state,
      };
      _written = const {};
    }
    _sync();
  }

  @override
  void dispose() {
    _focus.removeListener(_focusChanged);
    _ownFocus?.dispose();
    _first.dispose();
    for (final states in _states) {
      states.dispose();
    }
    super.dispose();
  }

  void _focusChanged() {
    if (_focus.hasPrimaryFocus) _first.requestFocus();
  }

  bool _any(WidgetState state) =>
      _states.any((states) => states.value.contains(state));

  void _sync() {
    final controller = widget.statesController;
    if (controller == null) return;
    final shown = {
      if (!widget.enabled) WidgetState.disabled,
      if (_any(WidgetState.focused)) WidgetState.focused,
      if (_any(WidgetState.hovered)) WidgetState.hovered,
      if (_any(WidgetState.dragged)) WidgetState.dragged,
    };
    final next = {
      for (final state in controller.value)
        if (!_shownHere.contains(state) && !_written.contains(state)) state,
      ...shown,
    };
    _written = shown;
    if (!setEquals(next, controller.value)) controller.value = next;
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: _focus,
    skipTraversal: true,
    includeSemantics: false,
    child: widget.builder(context, [
      for (var i = 0; i < _states.length; i++)
        (
          focusNode: i == 0 ? _first : null,
          autofocus: i == 0 && widget.autofocus,
          statesController: _states[i],
        ),
    ]),
  );
}

/// The band behind a picker's selected row: a capsule across the wheels.
Widget _wheelBand(GlassDatePickerStyle look) => DecoratedBox(
  decoration: ShapeDecoration(
    color: look.wheelBandColor,
    shape: const StadiumBorder(),
  ),
);

/// A wheel's box across the platter, from its leading edge.
typedef _WheelColumn = ({double left, double width});

/// The cylinder and the edge darkening of one of UIKit's picker wheels.
@immutable
class const _WheelGeometry({
  /// The cylinder the rows turn on.
  required final GlassPickerCylinder cylinder,

  /// How the rows outside the band fade toward the wheel's top and bottom.
  required final WheelFade fade,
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
  /// size), [meridiemStart] into a box wide enough for the band's
  /// magnified labels.
  static const _WheelColumn meridiem = (left: 150, width: 56);

  /// The space before the AM/PM labels in [meridiem].
  static const double meridiemStart = 158 - 150;

  /// The cylinder of a 172 point wheel with rows 32 apart: 16 rows a
  /// turn on a radius of 82.55, its neighbours 31.4, 56.9 and 72.2 points
  /// from the middle (UIKit's 31.3, 56.7 and 71.9).
  ///
  /// The fade is read from lossless screenshots of the wheels on an iPhone
  /// 16 Pro (dark, 07:41): the contrast of each pixel row of the digits
  /// against the platter, native over ours, times the mask that drew ours;
  /// the rows then show 0.33, 0.22 and 0.05 of the band's contrast at 31,
  /// 57 and 72 points out.
  static const geometry = _WheelGeometry(
    cylinder: GlassPickerCylinder(height: 172, row: 32),
    fade: WheelFade([
      (16, 1),
      (22, 0.86),
      (26, 0.855),
      (30, 0.83),
      (34, 0.815),
      (38, 0.81),
      (52, 0.62),
      (55, 0.55),
      (58, 0.455),
      (61, 0.39),
      (70, 0.15),
      (72, 0.1),
      (86, 0),
    ]),
  );
}

/// The layout of the calendar's month and year wheels on an iPhone 16 Pro (the
/// 320 x 332 calendar, fixture ios27-device/date_picker/month-year.json): the
/// picker 288 x 216 at 16 x 76.84 in the platter, the band 288 x 34 across its
/// middle, the month names left-aligned at 54 points from the platter's leading
/// edge in the band (57.95 outside it), the years centered 230 points in.
abstract final class _MonthYearMetrics() {
  static const double height = 216;
  static const double band = 34;

  /// The center of the month wheel's box, from the wheels' leading edge:
  /// the wheel magnifies its band about its box's center, and the band's
  /// month names start at 38 points while the others start at 41.95, so
  /// the center sits where 1 + 2.5 / 21 of that offset lands: 75.13.
  static const double _monthCenter = 75.13;

  /// The month wheel's box, wide enough for the band's "September".
  static const _WheelColumn monthColumn = (left: _monthCenter - 76, width: 152);

  /// The space before the month names in [monthColumn].
  static const double monthStart = 41.95 - (_monthCenter - 76);

  /// The year wheel's box, centered on the years (213.9 points in).
  static const _WheelColumn yearColumn = (left: 213.9 - 40, width: 80);

  /// The cylinder of a 216 point picker, its neighbours 31.4, 58.4, 77.7
  /// and 87.2 points from the middle (the device's 31.3, 58.3, 77.6 and
  /// 87.1); the rows fade as any 216 point picker's.
  static const geometry = _WheelGeometry(
    cylinder: GlassPickerCylinder(height: height, row: 32),
    fade: WheelFade.picker,
  );
}
