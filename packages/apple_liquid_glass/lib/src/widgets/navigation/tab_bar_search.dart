part of 'tab_bar.dart';

/// The search tab of a [GlassTabBar]: a glass circle at the trailing end that
/// turns into a search field ([GlassTabBar.trailing]).
///
/// UIKit: a `UISearchTab` that `automaticallyActivatesSearch`. SwiftUI:
/// `Tab(role: .search)`.
///
/// The search tab is a glass circle 62 points across at the trailing side,
/// the bar at the leading one, both 21 points from the sides and the bottom;
/// on a wide bar ([GlassTabBar.metricsOf]) a 44 point circle 8 after the
/// bar, the two one group at most 640 wide at the middle. Opening the search
/// (a tap on the circle) turns the bar into the minimized bar's circle, 48
/// points across holding the selected tab's glyph, and the search circle into
/// a search field beside it, on UIKit's liquid morph (damping 0.8, response
/// 0.3); the field takes the focus 0.16 s after the tap and, once the
/// keyboard starts to rise, rises above it with a close button on a
/// critically damped spring of response 0.3, while the tab circle fades
/// under the keyboard. The close
/// button or Escape clears the query and ends the focus; the field falls
/// straight back. A tap on the tab circle closes the search, and the bar
/// turns back, clearing the query; it takes the tap while the morph into the
/// field still runs, which turns around with its velocity, until the close
/// button shows. The search circle takes no tap until the morph back has
/// settled, as UIKit's. The bar lays itself out over the screen's bottom: in
/// a `GlassTabScaffold` it does by itself.
///
/// A bar with it minimizes and carries a [GlassTabBar.bottomAccessory]:
/// minimized, the search circle shrinks to the minimized bar's size at the
/// trailing end, mirroring the bar's circle, and the accessory stands between
/// the two, 14 points from each; a search opened from there leaves the bar's
/// circle in place. While the search is open the scroll does not minimize the
/// bar, and the accessory stands 8 points above the tab circle, from its
/// leading edge to as far inside the group's trailing end, where the keyboard
/// covers it.
///
/// In a `GlassTabScaffold` whose tabs stand in a sidebar the search tab is one
/// row more, and the field stands in the navigation bar of the search page. In
/// iPhone Duo's column of bars the search tab is a circle under the tabs, and
/// the field rises from there (`GlassTabScaffold.search`).
///
/// Fitted to iPhone 16 Pro frames: the springs and delays of the morph and of
/// the focus (search tab bar passport, "Spec"). Measured on the iOS 27.2
/// simulator: the search of a bar with an accessory (search tab bar passport,
/// "Search with bottomAccessory, landscape, and iPad").
@immutable
final class const GlassTabBarSearch({
  /// The search the tab opens and its field edits.
  required final GlassSearchController controller,

  /// The search field, such as a `GlassSearchField` of [controller] with the
  /// app's prompt, focus node or `onSubmitted`, or null for a plain
  /// `GlassSearchField` of [controller]. A `GlassSearchField` given here
  /// takes [controller] as its own.
  ///
  /// The bar gives the focus to the field's first focusable widget when the
  /// search activates and takes it away when the search closes; the field
  /// keeps its own focus node.
  final Widget? field,

  /// Where the search circle writes its states, or null for its own.
  final WidgetStatesController? statesController,

  /// The focus node of the search circle, or null for its own. The circle
  /// takes no focus while the search is open.
  final FocusNode? focusNode,
}) extends GlassTabBarTrailing {
  /// Creates the search tab of [controller].
  this;
}

/// Builds a tab bar's selector under [collapse], hosting [host].
typedef _BarBuilder = Widget Function(
  GlassSelectorCollapse collapse, {
  required TabBarHost host,
});

/// A tab bar and its search tab, laid out over the screen's bottom, with
/// the bottom accessory and the minimizing of the bar it carries under
/// [minimize].
class const _SearchTabBar({
  required final GlassTabBarSearch search,
  required final GlassTabBarMetrics metrics,
  required final _MinimizeFrames minimize,
  required final Widget? accessory,

  /// Whether the app took [accessory] away, and it only fades.
  required final bool accessoryLeaves,
  required final GlassTabBarStyle look,
  required final _BarBuilder bar,
  final GlassTabBarAccessoryBuilder? accessoryBuilder,
}) extends StatefulWidget {
  @override
  State<_SearchTabBar> createState() => _SearchTabBarState();
}

/// The collapse a search tab bar gives its bar: one unified morph and circle
/// interaction across both scroll-minimized and searching states, so a finger
/// on the collapsed circle lifts it and drags into tab scrubbing either way.
final class _SearchCollapse(
  final SearchTabMotion motion,
  final _MinimizeFrames minimize,
  final VoidCallback onClose,
) implements GlassSelectorCollapse {
  /// How much of the bar shows: it fades as the search types.
  late final MotionSelection<double> fade = motion.select(
    (m) => (1 - m.focus.progress).clamp(0.0, 1.0),
  );

  ValueListenable<GlassFrame>? _body;
  late MotionSelection<GlassFrame> _faded;

  /// The bar's glass at [body], which its container draws, faded by [fade]:
  /// an opacity around the bar fades only what lies on the glass.
  MotionSelection<GlassFrame> faded(ValueListenable<GlassFrame> body) {
    if (identical(body, _body)) return _faded;
    _body = body;
    return _faded = MotionSelection(clock: fade.clock, () {
      final frame = body.value;
      return frame.copyWith(opacity: frame.opacity * fade.value);
    });
  }

  @override
  MotionSelection<double> get morph => minimize.morph;

  @override
  MotionSelection<double>? get press => minimize.press;

  /// Whether the bar runs right to left.
  bool rtl = false;

  /// The record the bar lays out by.
  GlassTabBarMetrics metrics = GlassTabBarMetrics.compact;

  @override
  Rect circleIn(Size size) => tabBarGroupGeometry(
    size: size,
    metrics: metrics,
    hosted: false,
    textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
  ).leadingCircle;

  @override
  bool get takesFinger =>
      motion.isOpen ? motion.tabTakesTaps : minimize.takesFinger;

  @override
  late final Listenable takesFingerChanges = Listenable.merge([
    motion.select((m) => (m.isOpen, m.tabTakesTaps)),
    minimize.minimized,
  ]);

  @override
  void pressDown(double t, double x) {
    if (!takesFinger) return;
    minimize.pressDown(t, x);
  }

  @override
  bool pressMove(double t, double x) {
    if (!minimize.pressMove(t, x)) return false;
    if (motion.isOpen) onClose();
    return true;
  }

  @override
  void pressUp(double t) {
    final open = motion.isOpen && motion.tabTakesTaps;
    minimize.pressUp(t);
    if (open) onClose();
  }

  @override
  void pressCancel(double t) => minimize.pressCancel(t);

  @override
  void activate() {
    if (motion.isOpen) {
      onClose();
    } else {
      minimize.activate();
    }
  }
}

class _SearchTabBarState()
    extends State<_SearchTabBar>
    with SearchLaw, _SearchTabLaw<_SearchTabBar> {
  // The bar fades over the field while the search types: drawn, but no
  // finger or screen reader reaches its tabs until the circle takes taps.
  late final _barTakesInput = _motion.select(
    (m) => !m.isOpen || m.tabTakesTaps,
  );
  late final _open = _motion.select((m) => m.isOpen);
  late final _collapse = _SearchCollapse(_motion, widget.minimize, () {
    widget.search.controller.closeView();
  });

  final _islands = GlassContainerController()..ownChanges();

  @override
  GlassTabBarSearch get _search => widget.search;

  @override
  Widget build(BuildContext context) {
    final rtl = context.isRightToLeft;
    _collapse
      ..rtl = rtl
      ..metrics = widget.metrics;
    final open = _motion.isOpen;
    final metrics = widget.metrics;
    final bottomInset = BarRoom.bottomOf(context, inset: metrics.bottomInset);
    final minimize = widget.minimize;
    final accessory = widget.accessory;
    final places = _BarSearchPlaces(
      minimized: minimize.searchCircleMorph,
      rtl: rtl,
      metrics: metrics,
      bottomInset: bottomInset,
    );
    return _hosted(
      fieldHeight: metrics.searchFieldHeight,
      builder: (context, parts) => SizedBox.expand(
        child: ScopedRepaintBoundary(
          builder: (context, constraints) => MotionTransition(
            scale: minimize.hint,
            alignment: _groupCenter(constraints.biggest.height, bottomInset),
            child: Stack(
              children: [
                if (accessory != null)
                  Positioned.fill(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final g = searchTabLayout(
                          size: constraints.biggest,
                          barWidth: 0,
                          textDirection: rtl
                              ? TextDirection.rtl
                              : TextDirection.ltr,
                          metrics: metrics,
                          bottomInset: bottomInset,
                        );
                        return _BesideIslands(
                          child: Leaving(
                            leaving: widget.accessoryLeaves,
                            child: _Accessory(
                              body: minimize,
                              places: (
                                expanded: g.accessory,
                                inline: g.inlineAccessory,
                                searching: g.searchingAccessory,
                              ),
                              search: (morph: _q, open: _open),
                              look: widget.look,
                              builder: widget.accessoryBuilder,
                              child: accessory,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                Positioned.fill(
                  // Holds the bar, and the open field after it, in place as
                  // an accessory comes or goes before them.
                  key: const ValueKey(_SearchSlot.bar),
                  child: GlassContainer(
                    controller: _islands,
                    slot: open ? null : TabBarPlace.maybeOf(context)?.own,
                    spacing: TabBarLayout.circleGap,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: CustomMultiChildLayout(
                            delegate: _SearchBarStaticLayout(
                              rtl: rtl,
                              metrics: metrics,
                              bottomInset: bottomInset,
                              onGroup: (width) =>
                                  minimize.motion.extent = width,
                            ),
                            children: [
                              LayoutId(
                                id: _SearchSlot.bar,
                                child: MotionTransition(
                                  opacity: _collapse.fade,
                                  child: MotionVisibility(
                                    visible: _barTakesInput,
                                    maintainPaint: true,
                                    child: widget.bar(
                                      _collapse,
                                      host: TabBarHost.circle,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Positioned.fill(
                          child: _circleIn(context, places, parts),
                        ),
                      ],
                    ),
                  ),
                ),
                if (open) Positioned.fill(child: _fieldIn(places, parts)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // The middle of the bar group, the accessory above the bar included, in a
  // box [height] tall whose bottom the group stands over: where the hint
  // scales it about.
  Alignment _groupCenter(double height, double bottomInset) {
    final metrics = widget.metrics;
    final bottom = height - bottomInset;
    final group = GlassTabBar.groupHeight(
      metrics,
      accessory: widget.accessory != null,
    );
    if (height <= 0) return Alignment.center;
    return Alignment(0, (bottom - group / 2) / height * 2 - 1);
  }
}

/// Places the tab bar once when viewport or metrics change, never relayouting
/// it on animation frames of search or minimize.
class _SearchBarStaticLayout({
  required final bool rtl,
  required final GlassTabBarMetrics metrics,
  required final double bottomInset,
  required final ValueChanged<double> onGroup,
}) extends MultiChildLayoutDelegate {
  @override
  void performLayout(Size size) {
    final group = SearchTabGeometry.groupIn(size.width, metrics).width;
    onGroup(group);
    final room = group - metrics.circleSize - TabBarLayout.circleGap;
    final bar = layoutChild(
      _SearchSlot.bar,
      BoxConstraints.loose(Size(math.max(0, room), size.height)),
    );
    final g = searchTabLayout(
      size: size,
      barWidth: bar.width,
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      metrics: metrics,
      bottomInset: bottomInset,
    );
    positionChild(_SearchSlot.bar, g.bar.topLeft);
  }

  @override
  bool shouldRelayout(_SearchBarStaticLayout oldDelegate) =>
      rtl != oldDelegate.rtl ||
      metrics != oldDelegate.metrics ||
      bottomInset != oldDelegate.bottomInset;
}

/// The places of [searchTabLayout], whose circle goes to the minimized bar's
/// size with [minimized].
class const _BarSearchPlaces({
  required final ValueListenable<double> minimized,
  required final bool rtl,
  required final GlassTabBarMetrics metrics,
  required final double bottomInset,
}) extends _SearchPlaces {
  @override
  Listenable get changes => minimized.inFrame;

  @override
  _SearchRects at(Size size, {required double keyboard}) {
    final g = searchTabLayout(
      size: size,
      barWidth: 0,
      keyboard: keyboard,
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      metrics: metrics,
      bottomInset: bottomInset,
    );
    return (
      circle: Rect.lerp(g.search, g.minimizedSearch, minimized.value)!,
      field: g.field,
      focusedField: g.focusedField,
      close: g.close,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is _BarSearchPlaces &&
      identical(other.minimized, minimized) &&
      other.rtl == rtl &&
      other.metrics == metrics &&
      other.bottomInset == bottomInset;

  @override
  int get hashCode => Object.hash(minimized, rtl, metrics, bottomInset);
}
