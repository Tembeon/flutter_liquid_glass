part of 'tab_bar.dart';

/// A glass circle at the trailing end of a [GlassTabBar] that runs an
/// action, where a search tab's circle stands ([GlassTabBar.trailing]).
///
/// The circle is a glass button, 62 points across, 44 beside a wide bar:
/// Space and Enter press it, and it shows the focus ring and the hover on its
/// glass. A tab sidebar shows the same action as a row of its own.
///
/// [GlassTabBarAction.prominent] is the main action of an app: its circle's
/// glass is tinted, and its row in a sidebar stands on a pill of the same
/// color.
///
/// ```dart
/// GlassTabScaffold(
///   action: GlassTabBarAction.prominent(
///     icon: const Icon(CupertinoIcons.paperplane_fill),
///     semanticLabel: 'Send',
///     onPressed: send,
///   ),
///   tabs: tabs,
/// )
/// ```
///
/// UIKit has no public counterpart; the nearest is `UISearchTab`'s circle.
/// Measured: the circle's place and size, a search tab's (search tab bar
/// passport, "Spec"). Not measured: UIKit has no such circle, so its glyph's
/// size and color are a tab's, and a prominent one's colors are those of a
/// prominent glass button (`GlassButton.prominent`).
///
/// See also:
///
///  * [GlassTabBarSearch], a search tab's circle in the same place.
///  * [GlassTabDestination.prominent], a tab in the same place.
///  * `GlassTabSidebar.action`, the action's row in a sidebar.
@immutable
final class GlassTabBarAction extends GlassTabBarTrailing {
  /// Creates an action showing [icon] that calls [onPressed].
  const GlassTabBarAction({
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    this.atSidebarStart = false,
    this.zoomSource,
    this.statesController,
    this.focusNode,
  }) : prominent = false,
       tint = null;

  /// Creates an action on glass tinted with [tint], else the theme's primary
  /// color, its glyph in the color that reads on it.
  const GlassTabBarAction.prominent({
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    this.tint,
    this.atSidebarStart = false,
    this.zoomSource,
    this.statesController,
    this.focusNode,
  }) : prominent = true;

  /// The circle's glyph, a tab's size (24 points, 20 beside a wide bar) and
  /// in the label color by default, or on a [prominent] action the color that
  /// reads on its tint.
  ///
  /// Measured on the iOS 27.2 simulator: the 20 of a wide bar (tab bar
  /// passport, "Landscape on the iPhone"). NEAR, ours: the 24, not
  /// measured.
  final Widget icon;

  /// What accessibility reads for the circle.
  final String semanticLabel;

  /// Called when the circle is pressed; null disables it.
  final VoidCallback? onPressed;

  /// Whether the action stands out: the circle on tinted glass and the
  /// sidebar's row on a pill of the same color; [GlassTabBarAction.prominent]
  /// makes one.
  final bool prominent;

  /// The color of a [prominent] action's glass and of its row's pill, or null
  /// for the theme's primary color.
  ///
  /// A disabled one turns [GlassColors.systemGray4] whatever this is, as a
  /// prominent glass button does.
  final Color? tint;

  /// Whether a tab sidebar stands the action's row first, above the tabs, as a
  /// compose row stands; false stands it after the tabs.
  ///
  /// A tab bar keeps the action in its circle.
  final bool atSidebarStart;

  /// The source a sheet or a `GlassPageRoute` grows out of and goes back into:
  /// the circle, or the sidebar's row where that shows; null for none.
  ///
  /// A sheet grows out of the circle's glass as out of a `GlassButton`'s, in
  /// one body with it, and out of the row, which has no glass of its own, as
  /// out of a card.
  final MotionSource? zoomSource;

  /// Where the circle, or the sidebar's row, writes its states, or null for
  /// its own.
  ///
  /// The bar's circle and the sidebar's row never show at once, so one
  /// controller serves both.
  final WidgetStatesController? statesController;

  /// The focus node of the circle, or of the sidebar's row, or null for its
  /// own.
  final FocusNode? focusNode;
}

/// The colors of an action, the same in a bar's circle and a sidebar's row.
@internal
extension GlassTabBarActionLook on GlassTabBarAction {
  /// What a prominent action stands on, or null for a plain one.
  Color? fillIn(BuildContext context) => switch (this) {
    GlassTabBarAction(prominent: false) => null,
    GlassTabBarAction(onPressed: null) => GlassDynamicColor.resolve(
      disabledProminentTint,
      context,
    ),
    _ => GlassTheme.tintOf(context, color: tint),
  };

  /// What the action's glyph and title are drawn in, or null for the colors of
  /// the place it stands in.
  Color? contentIn(BuildContext context) => onPressed == null
      ? GlassTheme.colorsOf(context).tertiaryLabel
      : switch (fillIn(context)) {
          final fill? => GlassTheme.contentColorOf(context)(fill),
          null => null,
        };

  /// Shows [button], the circle or the row that runs the action, as its
  /// [zoomSource], if any. The button keeps its state as the source comes and
  /// goes.
  Widget asSource(Widget button) => KeptChild(
    around: (button) => switch (zoomSource) {
      final source? => GlassZoomSource(
        source: source,
        borderRadius: const BorderRadius.all(Radius.circular(1000)),
        child: button,
      ),
      null => button,
    },
    child: button,
  );
}

/// The islands of a tab bar.
enum _BarIsland() {
  tabs,
  circle,
}

/// A part of a tab bar that is no island of its own: it fades while the bar's
/// islands turn into those of a page that hides the bar.
class const _BesideIslands({required final Widget child})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => switch (TabBarPlace.maybeOf(context)) {
    null => child,
    final turns => MotionTransition(
      opacity: turns.besideOpacity,
      child: child,
    ),
  };
}

/// The tabs and the circle in one glass container, or the tabs alone where no
/// page turns their islands into its own.
class const _BarIslands({
  required final bool hasCircle,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_BarIslands> createState() => _BarIslandsState();
}

class _BarIslandsState() extends State<_BarIslands> {
  final _islands = GlassContainerController()..ownChanges();

  @override
  Widget build(BuildContext context) {
    final slot = TabBarPlace.maybeOf(context)?.own;
    if (!widget.hasCircle && slot == null) return widget.child;
    return GlassContainer(
      controller: _islands,
      slot: slot,
      spacing: TabBarLayout.circleGap,
      child: widget.child,
    );
  }
}

/// An action's glass circle: a glass button with the action's glyph.
class const _ActionCircle({
  required final GlassTabBarAction action,
  required final GlassTabBarMetrics metrics,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GlassLargeContentViewer(
    title: action.semanticLabel,
    icon: action.icon,
    enabled: action.onPressed != null,
    child: action.asSource(
      RawGlassButton(
        onPressed: action.onPressed,
        semanticLabel: action.semanticLabel,
        statesController: action.statesController,
        focusNode: action.focusNode,
        builder: (context, details) => GlassIsland.live(
          id: _BarIsland.circle,
          glass: Glass.regular(tint: action.fillIn(context)),
          frame: details.body,
          statesListenable: details.statesListenable,
          child: TabContentShown.around(context, details.label),
        ),
        child: Builder(
          builder: (context) => IconTheme.merge(
            data: IconThemeData(
              size: metrics.glyphSize,
              color:
                  action.contentIn(context) ??
                  GlassTheme.colorsOf(context).label,
            ),
            child: Center(child: action.icon),
          ),
        ),
      ),
    ),
  );
}

/// A prominent tab's glass circle: a glass button with the tab's glyph,
/// tinted while the tab is selected and in the label color otherwise, on
/// the search circle's glass, as UIKit 27.2 draws it.
class const _ProminentCircle({
  required final GlassTabBarItemDetails details,

  /// What stands in the circle in place of the glyph and the badge, or null.
  required final Widget? child,
}) extends StatelessWidget {
  // A disabled tab draws as an enabled one, as UIKit draws a disabled
  // item (tab bar passport, "Disabled item"): only its taps stop.
  @override
  Widget build(BuildContext context) {
    final GlassTabBarItemDetails(:destination, :metrics, :states) = details;
    final selected = states.contains(WidgetState.selected);
    final badge = destination.badge;
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        value: destination.valueAt(context),
        child: RawGlassButton(
          onPressed: details.onPressed,
          semanticLabel: destination.reading,
          builder: (context, details) => GlassIsland.live(
            id: _BarIsland.circle,
            role: GlassRole.bar,
            frame: details.body,
            statesListenable: details.statesListenable,
            child: TabContentShown.around(context, details.label),
          ),
          child: Builder(
            builder: (context) => IconTheme.merge(
              data: IconThemeData(
                size: metrics.glyphSize,
                color: selected
                    ? GlassTheme.tintOf(context)
                    : GlassTheme.colorsOf(context).label,
              ),
              child:
                  child ??
                  CustomMultiChildLayout(
                    delegate: _CircleBadgeLayout(
                      metrics: metrics,
                      rtl: Directionality.of(context) == TextDirection.rtl,
                    ),
                    children: [
                      LayoutId(
                        id: _CirclePart.glyph,
                        child: destination.glyphOf(selected: selected),
                      ),
                      if (badge != null)
                        LayoutId(
                          id: _CirclePart.badge,
                          child: ExcludeSemantics(child: badge),
                        ),
                    ],
                  ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _CirclePart() {
  glyph,
  badge,
}

/// The prominent circle's glyph in its middle and the destination's badge
/// where UIKit puts the minimized circle's: its top
/// [GlassTabBarMetrics.circleBadgeDrop] below the circle's top, its trailing
/// edge [GlassTabBarMetrics.circleBadgeOverhang] past the circle's.
///
/// NEAR: not measured on the prominent circle, which takes the minimized
/// circle's place.
class _CircleBadgeLayout({
  required final GlassTabBarMetrics metrics,
  required final bool rtl,
}) extends MultiChildLayoutDelegate {
  @override
  void performLayout(Size size) {
    final glyph = layoutChild(_CirclePart.glyph, BoxConstraints.loose(size));
    final at = Alignment.center.alongOffset(size - glyph as Offset);
    positionChild(_CirclePart.glyph, at);
    if (!hasChild(_CirclePart.badge)) return;
    final badge = layoutChild(_CirclePart.badge, const BoxConstraints());
    positionChild(
      _CirclePart.badge,
      Offset(
        rtl
            ? -metrics.circleBadgeOverhang
            : size.width + metrics.circleBadgeOverhang - badge.width,
        metrics.circleBadgeDrop,
      ),
    );
  }

  @override
  bool shouldRelayout(_CircleBadgeLayout oldDelegate) =>
      rtl != oldDelegate.rtl || metrics != oldDelegate.metrics;
}
