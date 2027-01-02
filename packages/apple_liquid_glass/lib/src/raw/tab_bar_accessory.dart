part of 'tab_bar.dart';

/// Where the accessory around a context stands.
@internal
class const TabBarAccessoryScope({
  required super.notifier,
  required super.child,
  super.key,
}) extends InheritedNotifier<ValueNotifier<GlassTabAccessoryPlacement>> {
  /// Tells [child], an accessory, where it stands.
  this;

  /// Where the accessory around [context] stands, or null outside one.
  static GlassTabAccessoryPlacement? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<TabBarAccessoryScope>()
      ?.notifier
      ?.value;
}

/// Where the bottom accessory stands in its box: `expanded` above the
/// bar, `inline` beside the minimized circle and, beside a search tab,
/// `searching` while the search is open.
@internal
typedef TabBarAccessoryPlaces = ({Rect expanded, Rect inline, Rect? searching});

/// The search beside a bar with an accessory: its morph, 0 at rest and 1
/// searching, and whether it is open.
@internal
typedef TabBarAccessorySearch = ({
  ValueListenable<double> morph,
  ValueListenable<bool> open,
});

/// The bottom accessory: its glass goes from above the bar to beside the
/// circle with the bar's glass, and over the search morph to its place
/// above the tab circle; its content stands in the place its glass heads
/// for, switching as the transition starts.
class const _Accessory({
  required final TabBarCollapse body,
  required final TabBarAccessoryPlaces places,
  required final GlassTabBarAccessoryBuilder builder,
  required final GlassTabBarMetrics metrics,
  required final Widget child,
  final TabBarAccessorySearch? search,
}) extends StatefulWidget {
  @override
  State<_Accessory> createState() => _AccessoryState();
}

class _AccessoryState() extends State<_Accessory> {
  late MotionSelection<GlassFrame> _frame = _frameNow();
  late MotionSelection<Rect> _heading = _headingNow();
  final _placement = ValueNotifier(GlassTabAccessoryPlacement.expanded);

  @override
  void initState() {
    super.initState();
    widget.body.minimized.addListener(_placed);
    widget.search?.open.addListener(_placed);
    _placed();
  }

  @override
  void didUpdateWidget(_Accessory oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.body, widget.body)) {
      oldWidget.body.minimized.removeListener(_placed);
      widget.body.minimized.addListener(_placed);
    }
    if (!identical(oldWidget.search?.open, widget.search?.open)) {
      oldWidget.search?.open.removeListener(_placed);
      widget.search?.open.addListener(_placed);
    }
    if (!identical(oldWidget.body, widget.body) ||
        oldWidget.places != widget.places ||
        oldWidget.search != widget.search) {
      _frame = _frameNow();
      _heading = _headingNow();
    }
    _placed();
  }

  @override
  void dispose() {
    widget.body.minimized.removeListener(_placed);
    widget.search?.open.removeListener(_placed);
    _placement.dispose();
    super.dispose();
  }

  MotionSelection<GlassFrame> _frameNow() {
    final body = widget.body;
    final (:expanded, :inline, :searching) = widget.places;
    final search = widget.search;
    double lerp(double a, double b, double t) => a + (b - a) * t;
    return MotionSelection(clock: body.accessoryX.clock, () {
      final x = body.accessoryX.value;
      final y = body.accessoryY.value;
      final rect = Rect.fromLTRB(
        lerp(expanded.left, inline.left, x),
        lerp(expanded.top, inline.top, y),
        lerp(expanded.right, inline.right, x),
        lerp(expanded.bottom, inline.bottom, y),
      );
      final shown = body.accessoryShown.value;
      if (searching == null || search == null) {
        return GlassFrame(rect: rect, opacity: shown);
      }
      return GlassFrame(
        rect: Rect.lerp(rect, searching, search.morph.value),
        opacity: shown,
      );
    });
  }

  MotionSelection<Rect> _headingNow() {
    final (:expanded, :inline, :searching) = widget.places;
    final open = widget.search?.open;
    return MotionSelection(clock: _frame.clock, () {
      if (searching != null && (open?.value ?? false)) return searching;
      return widget.body.minimized.value ? inline : expanded;
    });
  }

  void _placed() {
    final open = widget.search?.open.value ?? false;
    _placement.value = widget.body.minimized.value && !open
        ? GlassTabAccessoryPlacement.inline
        : GlassTabAccessoryPlacement.expanded;
  }

  @override
  Widget build(BuildContext context) => TabBarAccessoryScope(
    notifier: _placement,
    child: Builder(
      builder: (context) => widget.builder(
        context,
        GlassTabBarAccessoryDetails(
          frame: _frame,
          place: _heading,
          placement: _placement,
          metrics: widget.metrics,
          child: widget.child,
        ),
      ),
    ),
  );
}

/// The accessory's places in a bar group of [size]: across the group above
/// the bar, and level with the minimized circle, 14 after it, to the
/// group's trailing end less the circle's inset.
TabBarAccessoryPlaces _accessoryPlaces(
  Size size,
  GlassTabBarMetrics metrics, {
  required bool rtl,
  required bool hasCircle,
}) {
  final g = tabBarGroupGeometry(
    size: size,
    metrics: metrics,
    hasTrailing: hasCircle,
    textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
  );
  return (
    expanded: g.expandedAccessory,
    inline: g.inlineAccessory,
    searching: null,
  );
}
