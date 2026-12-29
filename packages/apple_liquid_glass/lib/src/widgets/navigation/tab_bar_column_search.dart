part of 'tab_bar.dart';

/// The search tab of [bar] beside iPhone Duo's column of bars, over a box as
/// large as the window: a circle at the foot of the column, under the tabs,
/// that turns into a field in the bottom row, up to the column, and with the
/// focus into one over the keyboard with a close button beside it.
///
/// The close button of the cover display ends the search with its page; on the
/// inner one the field falls back into the bottom row and the page stays.
///
/// Measured on the iOS 27.3 simulator: the circle, the field, its close button
/// and what that does, and the rise of the field, which is a tab bar's. NEAR:
/// the circle's way into the field, a tab bar's too, and the places beside a
/// column on the left and with no keyboard on the screen.
@internal
class const GlassTabColumnSearch({
  /// The bar whose [GlassTabBar.trailing] is the search tab.
  required final GlassTabBar bar,

  /// The side of the box the column stands at.
  required final GlassBarColumnSide side,

  /// How far the search tab's circle stands in from that side.
  required final double inset,

  /// The top of the circle.
  required final double top,

  /// How far the search has what rests in the bottom row down from there, up by
  /// [room] once it is open, which it writes.
  required final ValueNotifier<double> lift,
  super.key,
}) extends StatelessWidget {
  /// The search tab of [bar].
  this;

  /// What the field takes of the bottom row's height, the space over it
  /// included.
  ///
  /// NEAR: as over a tab bar's search.
  static const double room = glassColumnWidth + TabBarLayout.accessoryGap;

  @override
  Widget build(BuildContext context) => _BarTraits(
    style: bar.style,
    builder: (context) => _ColumnSearch(
      search: bar.trailing! as GlassTabBarSearch,
      places: _ColumnSearchPlaces(
        side: side,
        inset: inset,
        top: top,
        wide: GlassEnvironment.of(context).isRegularWidth,
      ),
      lift: lift,
    ),
  );
}

class const _ColumnSearch({
  required final GlassTabBarSearch search,
  required final _ColumnSearchPlaces places,
  required final ValueNotifier<double> lift,
}) extends StatefulWidget {
  @override
  State<_ColumnSearch> createState() => _ColumnSearchState();
}

class _ColumnSearchState()
    extends State<_ColumnSearch>
    with SearchLaw, _SearchTabLaw<_ColumnSearch> {
  final _islands = GlassContainerController()..ownChanges();

  @override
  GlassTabBarSearch get _search => widget.search;

  @override
  void initState() {
    super.initState();
    _q.addListener(_tell);
    _tell();
  }

  @override
  void activate() {
    super.activate();
    _tell();
  }

  @override
  void deactivate() {
    widget.lift.value = 0;
    super.deactivate();
  }

  @override
  void dispose() {
    _q.removeListener(_tell);
    super.dispose();
  }

  void _tell() => widget.lift.value = -GlassTabColumnSearch.room * _q.value;

  @override
  Widget build(BuildContext context) {
    final places = widget.places;
    return _hosted(
      fieldHeight: glassColumnWidth,
      onClose: places.wide ? null : widget.search.controller.closeView,
      builder: (context, parts) => Stack(
        fit: StackFit.expand,
        children: [
          GlassContainer(
            controller: _islands,
            child: _circleIn(context, places, parts),
          ),
          if (_motion.isOpen) _fieldIn(places, parts),
        ],
      ),
    );
  }
}

/// The places of a search tab's search beside iPhone Duo's column of bars, at
/// the [side] of the box, whose search tab has its circle [inset] in from there
/// and at [top].
class const _ColumnSearchPlaces({
  required final GlassBarColumnSide side,
  required final double inset,
  required final double top,

  /// Whether the box is regular across, as the inner display is.
  required final bool wide,
}) extends _SearchPlaces {
  // How far in from the side across the column the resting field starts on the
  // cover display, and how far past the middle on the inner one.
  static const double _restingInset = 28;
  static const double _middleGap = 20;

  @override
  _SearchRects at(Size size, {required double keyboard}) {
    const h = glassColumnWidth;
    // As from the side across the column, whichever it is.
    Rect placed(double start, double end, double top) => switch (side) {
      GlassBarColumnSide.left => Rect.fromLTRB(
        size.width - end,
        top,
        size.width - start,
        top + h,
      ),
      GlassBarColumnSide.right => Rect.fromLTRB(start, top, end, top + h),
    };
    const share = SearchTabGeometry.wideFocusedShare;
    final columnEnd = size.width - inset;
    final (start, end) = wide
        ? (size.width * (1 - share) / 2, size.width * (1 + share) / 2)
        : (inset, columnEnd);
    final risen = math.min(
      top,
      size.height - keyboard - SearchTuning.tabKeyboardGap - h,
    );
    return (
      circle: placed(columnEnd - h, columnEnd, top),
      field: placed(
        wide ? size.width / 2 + _middleGap : _restingInset,
        columnEnd,
        top,
      ),
      focusedField: placed(start, end - h - SearchTuning.tabCloseGap, risen),
      close: placed(end - h, end, risen),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is _ColumnSearchPlaces &&
      other.side == side &&
      other.inset == inset &&
      other.top == top &&
      other.wide == wide;

  @override
  int get hashCode => Object.hash(side, inset, top, wide);
}
