import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:apple_liquid_glass/src/foundation/keyboard.dart';
import 'package:apple_liquid_glass/src/foundation/media.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_room.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/keyboard_seat.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/navigation_bar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/pinned_headers.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/toolbar.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/sheet.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

part 'package:apple_liquid_glass/src/widgets/navigation/chrome_content_scroll.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/chrome_keyboard_bar.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/chrome_page_scaffold.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/chrome_safe_area_bar.dart';

/// How a [GlassContentScroll] separates its content where it passes under
/// a bar.
///
/// UIKit: `UIScrollEdgeEffect.Style`. SwiftUI: `ScrollEdgeEffectStyle`.
enum GlassScrollEdgeEffect {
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
@immutable
final class GlassScrollEdgeEffects {
  /// Creates the effects of both edges.
  const GlassScrollEdgeEffects({
    this.top = GlassScrollEdgeEffect.automatic,
    this.bottom = GlassScrollEdgeEffect.automatic,
  });

  /// The effect at the top edge.
  final GlassScrollEdgeEffect top;

  /// The effect at the bottom edge.
  final GlassScrollEdgeEffect bottom;

  @override
  bool operator ==(Object other) =>
      other is GlassScrollEdgeEffects &&
      other.top == top &&
      other.bottom == bottom;

  @override
  int get hashCode => Object.hash(top, bottom);
}

/// The kind of bar at an edge of a page, which picks the automatic edge
/// effect.
@internal
enum ChromeBar {
  /// No bar.
  none,

  /// A navigation bar.
  navigation,

  /// A floating toolbar or tab bar.
  floating,

  /// Any other bar.
  custom,
}

/// What a page's chrome tells the scroll views and bars under it.
@internal
@immutable
final class ChromeEdges {
  /// Describes the edges of a page.
  const ChromeEdges({
    required this.top,
    required this.topExtent,
    required this.scrolledUnderAfter,
    required this.bottom,
    required this.bottomExtent,
    required this.background,
    this.topSystemExtent,
  });

  /// The bar at the top.
  final ChromeBar top;

  /// The distance from the page's top to the top bar's far edge.
  final double topExtent;

  /// How much of [topExtent] the system's own bar takes (the status bar
  /// above a navigation bar), or null when all of it is the system's.
  final double? topSystemExtent;

  /// How far the content scrolls before it passes under the top bar.
  final double scrolledUnderAfter;

  /// The bar at the bottom.
  final ChromeBar bottom;

  /// The distance from the page's bottom to the bottom bar's far edge.
  final double bottomExtent;

  /// The page's background, resolved.
  final Color background;

  /// These edges with a bar [height] tall added at [edge] past the page's
  /// bars, as a [GlassSafeAreaBar] adds it: the extent grows by it, and
  /// the edge takes a custom bar's effect unless a navigation bar's is
  /// there.
  ChromeEdges adding(AxisDirection edge, double height) {
    ChromeBar withBar(ChromeBar bar) =>
        bar == ChromeBar.navigation ? bar : ChromeBar.custom;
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
final class GlassTabBarHiding {
  /// Creates the hiding of a bar that shows, on [clock].
  GlassTabBarHiding({required MotionClock clock})
    : shown = MotionValue<double>(1, clock: clock);

  /// How far the bar shows, from 0 hidden to 1.
  final MotionValue<double> shown;

  final _askers = <Object>{};

  /// Hides the bar while [asker] asks with [hidden] true, or another asker
  /// does.
  void ask(Object asker, {required bool hidden}) {
    final changed = hidden ? _askers.add(asker) : _askers.remove(asker);
    if (changed) TabBarHidingMotion.hide(shown, hidden: _askers.isNotEmpty);
  }

  /// What the bar does when the status bar is tapped to scroll its content
  /// to the top: a minimized bar expands in the tap's frame, as iOS 27's
  /// does while the content is still far from its top. Set by the bar.
  VoidCallback? onScrollToTop;
}

/// The chrome of a page: its edges, and the scroll view its bars follow,
/// the latest onstage [GlassContentScroll] to claim it.
@internal
class GlassChrome extends InheritedWidget {
  /// Creates the chrome scope.
  const GlassChrome({
    required this.edges,
    required this.active,
    required this.outer,
    required super.child,
    this.tabBar,
    super.key,
  });

  /// The page's edges.
  final ChromeEdges edges;

  /// The scroll view the bars follow, or null for none.
  final ValueNotifier<MotionScroll?> active;

  /// The chrome around this one, such as a tab scaffold's around a page:
  /// its bars follow the same scroll view.
  final GlassChrome? outer;

  /// The floating tab bar this chrome is under, or null for none.
  final GlassTabBarHiding? tabBar;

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
