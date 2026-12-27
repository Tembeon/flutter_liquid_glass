part of 'tab_bar.dart';

/// The tabs of [bar] as iPhone Duo's column of bars has them at its foot: one
/// under another on a glass of their own, in the bar's look and with its
/// motion, and the circle of a [GlassTabBarAction] above them.
///
/// Every tab stands on that glass, a prominent one with the others (NEAR: no
/// reading has one in the column), and the bar never minimizes.
///
/// Measured on the iOS 27.2 simulator (fold passport, "Tabs of navigation
/// controllers" and "Hidden tab bar and minimize"). NEAR: where a tab's glyph,
/// title and badge stand in its button, how wide a title may be and the size of
/// the glyph, which are a compact bar's, and the action's circle, which UIKit
/// has none of.
@internal
class const GlassTabColumn({
  /// The bar whose tabs the column has.
  required final GlassTabBar bar,

  /// Whether a tab's title shows under its glyph, as on the Duo's inner
  /// display; its cover shows the glyphs alone.
  required final bool titled,
  super.key,
}) extends StatelessWidget {
  /// The tabs of [bar], for the foot of the column.
  this;

  static const _layout = TabColumnSelectorLayout();

  /// The space between the tabs and the action's circle.
  static final double _gap = GlassBarMetrics.toolbar.groupGap;

  /// How tall the tabs of [bar] and the circle of its action are.
  static double heightOf(GlassTabBar bar) =>
      _layout.heightOf(bar.destinations.length) +
      (bar.trailing is GlassTabBarAction ? _gap + glassColumnWidth : 0);

  // A tab's button, as a compact bar has it around the middle of the button:
  // without its title the glyph takes that middle.
  static GlassTabBarMetrics _metrics({required bool titled}) {
    const compact = GlassTabBarMetrics.compact;
    final height = TabColumnSelectorLayout.button.height;
    final lower = (height - compact.height) / 2;
    final glyphCenter = titled ? compact.glyphCenter + lower : height / 2;
    return compact.copyWith(
      height: height,
      glyphCenter: glyphCenter,
      titleBottom: compact.titleBottom + lower,
      badgeDrop: compact.badgeDrop + glyphCenter - compact.glyphCenter,
      circleSize: glassColumnWidth,
    );
  }

  @override
  Widget build(BuildContext context) => _BarTraits(
    style: bar.style,
    builder: (context) {
      final metrics = _metrics(titled: titled);
      final look = GlassTheme.resolveStyle(
        context,
        bar.style,
        bar._defaults(context, metrics),
      );
      final tabs = bar._selector(
        context,
        layout: _layout,
        tabs: bar.destinations,
        selected: bar.selectedIndex,
        onSelected: bar.onDestinationSelected,
        look: look,
        contentOf: (item) => _TabContent(
          destination: bar.destinations[item.index],
          metrics: metrics,
          look: look,
          states: item.states,
          circled: false,
          morph: null,
          titled: titled,
          narrow: true,
        ),
      );
      return switch (bar.trailing) {
        final GlassTabBarAction action => Column(
          mainAxisSize: MainAxisSize.min,
          spacing: _gap,
          children: [
            SizedBox.square(
              dimension: metrics.circleSize,
              child: _ActionCircle(action: action, metrics: metrics),
            ),
            tabs,
          ],
        ),
        _ => tabs,
      };
    },
  );
}

/// The bottom accessory of [bar] beside iPhone Duo's column of bars: its glass
/// as large as its box, [TabBarLayout.accessoryHeight] tall.
///
/// NEAR: no reading has an accessory beside the column.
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
      final tint = GlassTheme.givenStyle(
        context,
        bar.style,
      )?.backgroundColor?.resolve(const {});
      return GlassSurface(
        role: GlassRole.bar,
        glass: Glass.regular(
          tint: tint == null ? null : GlassDynamicColor.resolve(tint, context),
        ),
        child: Padding(
          padding: GlassTabBar.metricsOf(
            context,
            style: bar.style,
          ).accessoryPadding,
          child: content,
        ),
      );
    },
  );
}

final _expanded = ValueNotifier(GlassTabAccessoryPlacement.expanded);
