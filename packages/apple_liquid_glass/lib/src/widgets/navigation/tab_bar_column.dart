part of 'tab_bar.dart';

/// The tabs of [bar] as iPhone Duo's column of bars has them at its foot: one
/// under another on a glass of their own, in the bar's look and with its
/// motion, each a glyph alone until a finger opens them, and under them the
/// circle of a prominent tab or of a [GlassTabBarAction], or the room for a
/// search tab's, which [GlassTabColumnSearch] draws there. While that search is
/// open none of the tabs is selected.
///
/// The bar never minimizes.
///
/// Measured on the iOS 27.3 simulator: the tabs, their glyphs and badges at
/// rest, the titles of the open ones, and a prominent tab's circle. NEAR: a
/// badge and the size of the glyph once a finger has opened the tabs, which are
/// a compact bar's, a badge of a column read from right to left and one on a
/// circle, and the action's circle, which UIKit has none of and which takes a
/// prominent tab's place.
@internal
class const GlassTabColumn({
  /// The bar whose tabs the column has.
  required final GlassTabBar bar,
  super.key,
}) extends StatelessWidget {
  /// The tabs of [bar], for the foot of the column.
  this;

  static const _layout = TabColumnSelectorLayout();

  /// The space between the tabs and the circle under them.
  static final double _gap = GlassBarMetrics.toolbar.groupGap;

  /// How tall the tabs of [bar] and the circle under them are.
  static double heightOf(GlassTabBar bar) {
    final _SplitTabs(:tabs, :prominent) = bar._split();
    return _layout.heightOf(tabs.length) +
        (prominent != null || bar.trailing != null
            ? _gap + glassColumnWidth
            : 0);
  }

  // A tab's button, as a compact bar has it around its middle, the title a
  // little higher, and the badge as far below its top.
  static final GlassTabBarMetrics _metrics = () {
    const compact = GlassTabBarMetrics.compact;
    final height = TabColumnSelectorLayout.button.height;
    final lower = (height - compact.height) / 2;
    return compact.copyWith(
      height: height,
      glyphCenter: compact.glyphCenter + lower,
      titleBottom: compact.titleBottom + lower - 0.75,
      badgeDrop: compact.badgeDrop - TabBarLayout.buttonInset,
      circleSize: glassColumnWidth,
    );
  }();

  @override
  Widget build(BuildContext context) => _BarTraits(
    style: bar.style,
    builder: (context) {
      final metrics = _metrics;
      final look = GlassTheme.resolveStyle(
        context,
        bar.style,
        GlassTabBar._defaults(context, metrics),
      );
      final (:tabs, :places, :selected, :onSelected, :prominent) = bar._split();
      final searches = switch (bar.trailing) {
        GlassTabBarSearch(:final controller) => controller.isOpen,
        _ => false,
      };
      final circle = switch (bar.trailing) {
        final GlassTabBarAction action => _ActionCircle(
          action: action,
          metrics: metrics,
        ),
        GlassTabBarSearch() => const SizedBox.shrink(),
        _ when prominent != null => GlassTabBar._circleOf(
          prominent,
          look: look,
          metrics: metrics,
        ),
        _ => null,
      };
      return Column(
        mainAxisSize: MainAxisSize.min,
        spacing: _gap,
        children: [
          bar._selector(
            context,
            layout: _layout,
            tabs: tabs,
            selected: searches ? null : selected,
            onSelected: onSelected,
            look: look,
            contentOf: (item) => _TabSlot(
              details: GlassTabBarItemDetails(
                destination: tabs[item.index],
                index: places[item.index],
                states: item.states,
                metrics: metrics,
                style: look,
                lensShare: item.lensShare,
                opening: item.opening,
                isCopy: item.isCopy,
              ),
            ),
          ),
          if (circle != null)
            SizedBox.square(dimension: metrics.circleSize, child: circle),
        ],
      );
    },
  );
}

/// Whether the tabs and the circles under them show what stands on their glass,
/// or the glass alone, as iPhone Duo's column has it while a page that hides
/// them comes.
@internal
class const TabContentShown({
  /// Whether it shows.
  required final ValueListenable<bool> shown,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// Shows what stands on the glass of the tabs in [child] while [shown] is
  /// true.
  this;

  /// [content] of the glass at [context], shown as the scope around it says.
  static Widget around(BuildContext context, Widget content) =>
      switch (context.dependOnInheritedWidgetOfExactType<TabContentShown>()) {
        TabContentShown(:final shown) => MotionVisibility(
          visible: shown,
          child: content,
        ),
        null => content,
      };

  @override
  bool updateShouldNotify(TabContentShown oldWidget) =>
      !identical(shown, oldWidget.shown);
}

/// The bottom accessory of [bar] beside iPhone Duo's column of bars,
/// [TabBarLayout.accessoryHeight] tall: its glass as wide as its content, in
/// the middle of its box, which content that takes all the room fills.
///
/// Measured on the iOS 27.3 simulator. NEAR: a glass of the app's own
/// ([GlassTabBar.accessoryBuilder]), which has the whole box.
@internal
class const GlassTabColumnAccessory({
  /// The bar whose [GlassTabBar.bottomAccessory] it is.
  required final GlassTabBar bar,
  super.key,
}) extends StatelessWidget {
  /// The accessory of [bar].
  this;

  @override
  Widget build(BuildContext context) => _BarTraits(
    style: bar.style,
    builder: (context) {
      final content = _accessoryContent(context, bar.bottomAccessory!);
      if (bar.accessoryBuilder case final builder?) {
        return LayoutBuilder(
          builder: (context, constraints) => builder(
            context,
            GlassTabBarAccessoryDetails(
              frame: StillGlassFrame(
                GlassFrame(rect: Offset.zero & constraints.biggest),
              ),
              placement: _expanded,
              child: content,
            ),
          ),
        );
      }
      return Align(
        child: SizedBox(
          height: TabBarLayout.accessoryHeight,
          child: GlassSurface(
            role: GlassRole.bar,
            glass: _accessoryGlass(
              context,
              GlassTheme.givenStyle(context, bar.style),
            ),
            child: Padding(
              padding: GlassTabBar.metricsOf(
                context,
                style: bar.style,
              ).accessoryPadding,
              child: content,
            ),
          ),
        ),
      );
    },
  );
}

final _expanded = ValueNotifier(GlassTabAccessoryPlacement.expanded);
