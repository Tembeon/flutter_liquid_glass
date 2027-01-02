part of 'tab_bar.dart';

/// Builds a tab of a [GlassTabBar] from [details]
/// ([GlassTabBarStyle.itemBuilder]).
typedef GlassTabBarItemBuilder = Widget Function(
  BuildContext context,
  GlassTabBarItemDetails details,
);

/// A tab of a [GlassTabBar] as its [GlassTabBarStyle.itemBuilder] draws it.
///
/// See also:
///
///  * [GlassTabBarStyle.itemBuilder], which gets them.
///  * [GlassTabBarItem], the tab drawn from them by default.
@immutable
final class const GlassTabBarItemDetails({
  /// The tab.
  required final GlassTabDestination destination,

  /// The tab's position in [GlassTabBar.destinations].
  required final int index,

  /// The tab's states: [WidgetState.selected] in the look the lens shows, and
  /// the pressed, hovered, focused and disabled states of its target.
  required final Set<WidgetState> states,

  /// The metrics the bar lays out by.
  required final GlassTabBarMetrics metrics,

  /// The bar's style, its own over the theme's and the defaults, which a
  /// [GlassTabBarItem] draws the tab in.
  final GlassTabBarStyle style = const GlassTabBarStyle(),

  /// How much of the lens lies over the tab, as
  /// [GlassSelectorItemDetails.lensShare] says.
  final ValueListenable<double> lensShare = const AlwaysStoppedAnimation(0),

  /// How far the bar has minimized into its circle: 0 expanded, 1 minimized.
  ///
  /// It changes frame by frame and never builds the tab.
  final ValueListenable<double> minimized = const AlwaysStoppedAnimation(0),

  /// How far a finger has opened the tabs of iPhone Duo's column, as
  /// [GlassSelectorItemDetails.opening] says, or null in a bar, which shows its
  /// titles at all times.
  final ValueListenable<double>? opening,

  /// Whether this is the look that the lens shows, and the circle of a
  /// minimized bar, and not the one that stands in the bar.
  final bool isCopy = false,

  /// What a press of the circle of a [GlassTabDestination.prominent] tab does,
  /// or null where the tab is disabled; null, too, for every other tab, whose
  /// presses the bar answers itself.
  final VoidCallback? onPressed,
}) {
  /// Describes a tab.
  this;
}

/// A tab as a [GlassTabBar] draws it: its glyph over its title, or beside it in
/// a wide bar, with its badge; for a [GlassTabDestination.prominent] tab, the
/// glass circle that holds them, a button of its own.
///
/// A [GlassTabBarStyle.itemBuilder] keeps it where it wants the stock tab, and
/// puts something around it or changes one tab alone:
///
/// ```dart
/// GlassTabBarStyle(
///   itemBuilder: (context, details) {
///     final item = GlassTabBarItem(details: details);
///     if (details.destination.id != 'library') return item;
///     return GlassContextMenu(menuChildren: albums, child: item);
///   },
/// )
/// ```
///
/// It draws in the style of the bar ([GlassTabBarItemDetails.style]), with
/// [style] over it. With a [child] it shows that in place of the glyph, the
/// title and the badge. The glass, the lens, the press, the focus ring and what
/// a screen reader finds stay as they are.
///
/// UIKit: the button of a `UITabBarItem`. SwiftUI: the label of a `Tab`.
/// Flutter: `NavigationDestination`.
///
/// See also:
///
///  * [GlassTabBarItemDetails], what a tab is built from.
///  * `GlassTabSidebarRow`, a tab as a sidebar draws it.
class const GlassTabBarItem({
  /// What the bar's [GlassTabBarStyle.itemBuilder] was given.
  required final GlassTabBarItemDetails details,

  /// The look of this tab, over the bar's.
  final GlassTabBarStyle? style,

  /// What the tab shows, such as an account's picture, in the middle of its
  /// place in the bar or of its circle; null for its glyph, title and badge.
  final Widget? child,
  super.key,
}) extends StatelessWidget {
  /// Draws the tab of [details].
  this;

  @override
  Widget build(BuildContext context) {
    final GlassTabBarItemDetails(
      :destination,
      :metrics,
      :states,
      :minimized,
      :opening,
      :isCopy,
    ) = details;
    if (destination.prominent) {
      return _ProminentCircle(details: details, child: child);
    }
    if (child case final child?) {
      return SizedBox.expand(child: Center(child: child));
    }
    final look = (style?.merge(details.style) ?? details.style).merge(
      GlassTabBar._defaults(context, metrics),
    );
    final color = StateColors(context, states)(look.foregroundColor);
    final selected = states.contains(WidgetState.selected);
    final badge = destination.badge;
    final scale = GlassTextScale.fixed(context, followsBoldText: false).inRow;
    return SizedBox.expand(
      child: Center(
        child: scale.apply(
          _TabItem(
            morph: minimized,
            opening: opening,
            titleGoneAt: isCopy ? TabBarMinimizeMotion.lensGoneAt : null,
            circleBadge: isCopy,
            metrics: metrics,
            children: [
              IconTheme.merge(
                data: IconThemeData(color: color, size: metrics.glyphSize),
                child: destination.glyphOf(selected: selected),
              ),
              GlassTextOfRole(
                style: scale.resolve(
                  look.textStyle!.resolve(states)!.copyWith(color: color),
                ),
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                child: _TabTitle(scale: scale, child: destination.label),
              ),
              ?badge,
            ],
          ),
        ),
      ),
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty('destination', details.destination))
      ..add(DiagnosticsProperty('style', style, defaultValue: null));
  }
}

// A tab in its bar: what its [GlassTabBarStyle.itemBuilder] builds, with the
// ring and the hover wash inside it, taking the drops of the tab.
class const _TabSlot({required final GlassTabBarItemDetails details})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final GlassTabBarItemDetails(:destination, :states, :style) = details;
    return GlassHighlightPaint.held(
      heldStates: states,
      focusColor: style.focusColor,
      hoverColor: style.hoverColor,
      inside: true,
      wash: true,
      child: destination.dropped(
        SizedBox.expand(child: Center(child: details._built(context))),
        borderRadius: const BorderRadius.all(Radius.circular(1000)),
      ),
    );
  }
}

extension on GlassTabBarItemDetails {
  Widget _built(BuildContext context) =>
      style.itemBuilder?.call(context, this) ?? GlassTabBarItem(details: this);

  Widget _circled(BuildContext context) => destination._held(_built(context));
}
