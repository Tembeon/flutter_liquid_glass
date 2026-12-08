import 'package:apple_liquid_glass/kinesis.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome_content_scroll.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome_safe_area_bar.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// How a [GlassContentScroll] separates its content where it passes under
/// a bar.
///
/// UIKit: `UIScrollEdgeEffect.Style`. SwiftUI: `ScrollEdgeEffectStyle`.
enum GlassScrollEdgeEffect() {
  /// What UIKit picks for the bar at the edge: hard under a navigation
  /// bar, none under a floating toolbar or tab bar, soft under any other
  /// bar or the status bar.
  automatic,

  /// A light blur over a band reaching [ScrollEdgeBand.softReach] past the
  /// bar, fading into the background along it.
  soft,

  /// The thin film of a navigation bar: a blur with raised saturation over
  /// the bar's own band and a hairline at its edge.
  hard,

  /// None.
  hidden,
}

/// The edge effects of the top and bottom edges of a [GlassContentScroll].
///
/// SwiftUI: `scrollEdgeEffectStyle(_:for:)`.
///
/// See also:
///
///  * [GlassContentScroll], which takes them.
///  * [GlassScrollEdgeEffect], the effect of one edge.
@immutable
final class const GlassScrollEdgeEffects({
  /// The effect at the top edge.
  final GlassScrollEdgeEffect top = GlassScrollEdgeEffect.automatic,

  /// The effect at the bottom edge.
  final GlassScrollEdgeEffect bottom = GlassScrollEdgeEffect.automatic,
}) {
  /// Creates the effects of both edges.
  this;

  @override
  bool operator ==(Object other) =>
      other is GlassScrollEdgeEffects &&
      other.top == top &&
      other.bottom == bottom;

  @override
  int get hashCode => Object.hash(top, bottom);
}

/// How a page's scroll edge meets a bar, which picks the edge effect a
/// [GlassContentScroll] draws there when its effect is
/// [GlassScrollEdgeEffect.automatic].
///
/// See also:
///
///  * [GlassScaffoldBar.edge], the edge a bar asks for.
enum GlassBarEdge() {
  /// A navigation bar: a hard edge under it.
  navigation,

  /// A bar floating over the content, as a toolbar or a tab bar: no edge,
  /// the content runs on under the bar's glass to the page's edge.
  floating,

  /// Any other bar: a soft edge under it.
  plain,
}

/// A bar a `GlassPageScaffold` places in its navigation bar or toolbar slot,
/// pads its page by and gives an edge effect.
///
/// `GlassNavigationBar` and `GlassToolbar` are scaffold bars; an app's own
/// bar implements it to take part as they do. A bar that is only a
/// [PreferredSizeWidget] is a [GlassBarEdge.plain] bar its
/// [PreferredSizeWidget.preferredSize] tall.
///
/// [PreferredSizeWidget.preferredSize] stays the bar's size where Flutter's
/// own slots read it, with what the page around it cannot tell (the window's
/// row, a field a container gives the bar) left out.
abstract interface class GlassScaffoldBar() implements PreferredSizeWidget {
  /// How far the bar reaches into the page at [context], from where the page
  /// places it: a top bar from the top of its row, under the status bar; a
  /// [GlassBarEdge.floating] bottom bar from the page's bottom edge; any
  /// other bottom bar from the top of the system's bottom inset.
  ///
  /// The page pads its content by it, and by at least the system's inset.
  double extentOf(BuildContext context);

  /// How the page's scroll edge meets the bar.
  GlassBarEdge get edge;

  /// How far the content of a top bar's page at [context] scrolls before it
  /// passes under the bar: what the bar scrolls away first, such as a large
  /// title, and 0 for a bar that scrolls nothing away.
  double scrolledUnderAfterOf(BuildContext context);
}

/// What a page's chrome tells the scroll views and bars under it.
@internal
@immutable
final class const ChromeEdges({
  /// The bar at the top, or null for none.
  required final GlassBarEdge? top,

  /// The distance from the page's top to the top bar's far edge.
  required final double topExtent,

  /// How far the content scrolls before it passes under the top bar.
  required final double scrolledUnderAfter,

  /// The bar at the bottom, or null for none.
  required final GlassBarEdge? bottom,

  /// The distance from the page's bottom to the bottom bar's far edge.
  required final double bottomExtent,

  /// The page's background, resolved.
  required final Color background,

  /// How much of [topExtent] the system's own bar takes (the status bar
  /// above a navigation bar), or null when all of it is the system's.
  final double? topSystemExtent,
}) {
  /// Describes the edges of a page.
  this;

  /// These edges with a bar [height] tall added at [edge] past the page's
  /// bars, as a [GlassSafeAreaBar] adds it: the extent grows by it, and
  /// the edge takes a plain bar's effect ([GlassBarEdge.plain]) unless a
  /// navigation bar's is there.
  ChromeEdges adding(AxisDirection edge, double height) {
    GlassBarEdge withBar(GlassBarEdge? bar) => bar == GlassBarEdge.navigation
        ? GlassBarEdge.navigation
        : GlassBarEdge.plain;
    final top = edge == AxisDirection.up;
    return ChromeEdges(
      top: top ? withBar(this.top) : this.top,
      topExtent: top ? topExtent + height : topExtent,
      topSystemExtent: topSystemExtent,
      scrolledUnderAfter: scrolledUnderAfter,
      bottom: top ? bottom : withBar(bottom),
      bottomExtent: top ? bottomExtent : bottomExtent + height,
      background: background,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ChromeEdges &&
      other.top == top &&
      other.topExtent == topExtent &&
      other.topSystemExtent == topSystemExtent &&
      other.scrolledUnderAfter == scrolledUnderAfter &&
      other.bottom == bottom &&
      other.bottomExtent == bottomExtent &&
      other.background == background;

  @override
  int get hashCode => Object.hash(
    top,
    topExtent,
    topSystemExtent,
    scrolledUnderAfter,
    bottom,
    bottomExtent,
    background,
  );
}

/// The floating tab bar a page hides: it slides away while any page asks.
@internal
final class GlassTabBarHiding({required MotionClock clock}) {
  /// Creates the hiding of a bar that shows, on [clock].
  this : shown = MotionValue<double>(1, clock: clock);

  /// How far the bar shows, from 0 hidden to 1.
  final MotionValue<double> shown;

  final _askers = <Object>{};

  /// Hides the bar while [asker] asks with [hidden] true, or another asker
  /// does.
  void ask(Object asker, {required bool hidden}) {
    final changed = hidden ? _askers.add(asker) : _askers.remove(asker);
    if (changed) TabBarHidingMotion.hide(shown, hidden: _askers.isNotEmpty);
  }

  /// What the bar does when the status bar is tapped to scroll its content to
  /// the top: a minimized bar expands in the tap's frame, as iOS 27's does
  /// while the content is still far from its top.
  ///
  /// Set by the bar.
  VoidCallback? onScrollToTop;
}

/// The chrome of a page: its edges, and the scroll view its bars follow,
/// the latest onstage [GlassContentScroll] to claim it.
@internal
class const GlassChrome({
  /// The page's edges.
  required final ChromeEdges edges,

  /// The scroll view the bars follow, or null for none.
  required final ValueNotifier<MotionScroll?> active,

  /// The chrome around this one, such as a tab scaffold's around a page:
  /// its bars follow the same scroll view.
  required final GlassChrome? outer,
  required super.child,

  /// The floating tab bar this chrome is under, or null for none.
  final GlassTabBarHiding? tabBar,
  super.key,
}) extends InheritedWidget {
  /// Creates the chrome scope.
  this;

  /// The floating tab bar of this chrome or of one around it.
  GlassTabBarHiding? get nearestTabBar {
    for (GlassChrome? at = this; at != null; at = at.outer) {
      if (at.tabBar case final tabBar?) return tabBar;
    }
    return null;
  }

  /// The nearest chrome, or null outside a page.
  static GlassChrome? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GlassChrome>();

  @override
  bool updateShouldNotify(GlassChrome oldWidget) =>
      edges != oldWidget.edges ||
      active != oldWidget.active ||
      outer != oldWidget.outer ||
      tabBar != oldWidget.tabBar;
}
