import 'dart:math' as math;

import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/foundation/presentation_stack.dart'
    show isOfSamePresentation;
import 'package:apple_liquid_glass/src/motion_laws/tab_bar_hiding_motion.dart';
import 'package:apple_liquid_glass/src/raw/popover.dart' show RawGlassPopover;
import 'package:apple_liquid_glass/src/surfaces/container_slot.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome_content_scroll.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome_safe_area_bar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/top_bar_collapse.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show HitTestResult;
import 'package:flutter/widgets.dart';

/// How a [GlassContentScroll] separates its content where it passes under
/// a bar.
///
/// UIKit: `UIScrollEdgeEffect.Style`. SwiftUI: `ScrollEdgeEffectStyle`.
enum GlassScrollEdgeEffect() {
  /// What UIKit picks for the bar at the edge: hard under a navigation
  /// bar and under a toolbar with something in it that stands on no glass, none
  /// under any other floating toolbar or tab bar, soft under any other
  /// bar or the status bar. In glass that floats over a page, hard behind a
  /// header pinned at its rim.
  automatic,

  /// A light blur over a band reaching [GlassScrollEdgeBand.softReach] past the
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

  @override
  String toString() => 'GlassScrollEdgeEffects($top, $bottom)';
}

/// How a page's scroll edge meets a bar, which picks the edge effect a
/// [GlassContentScroll] draws there when its effect is
/// [GlassScrollEdgeEffect.automatic].
///
/// See also:
///
///  * [GlassScaffoldBar.scrollEdge], the one a bar asks for.
enum GlassBarScrollEdge() {
  /// A navigation bar: a hard edge under it.
  navigation,

  /// A bar floating over the content, as a toolbar or a tab bar: no edge,
  /// the content runs on under the bar's glass to the page's edge.
  floating,

  /// A bar floating over the content with something in it that stands on no
  /// glass, such as a toolbar's text (`GlassBarItem.sharesBackground`): a hard
  /// edge under it, as the content would run through what has no glass.
  floatingBare,

  /// A bar that draws a background of its own over the content, such as a
  /// navigation bar with a `GlassNavigationBarStyle.backgroundBuilder`: no
  /// edge under it, and a hard one behind the section headers pinned at its
  /// far side.
  filled,

  /// Any other bar: a soft edge under it.
  plain,
}

/// Where a bar of a [GlassBarScrollEdge] stands.
@internal
extension GlassBarScrollEdgeInternal on GlassBarScrollEdge {
  /// Whether the bar floats over the content, at the page's bottom edge.
  bool get floats => switch (this) {
    GlassBarScrollEdge.floating || GlassBarScrollEdge.floatingBare => true,
    GlassBarScrollEdge.navigation ||
    GlassBarScrollEdge.filled ||
    GlassBarScrollEdge.plain => false,
  };
}

/// A bar a `GlassPageScaffold` places in its navigation bar or toolbar slot,
/// pads its page by and gives an edge effect.
///
/// `GlassNavigationBar` and `GlassToolbar` are scaffold bars; an app's own
/// bar implements it to take part as they do. A bar that is only a
/// [PreferredSizeWidget] is a [GlassBarScrollEdge.plain] bar its
/// [PreferredSizeWidget.preferredSize] tall.
///
/// [PreferredSizeWidget.preferredSize] stays the bar's size where Flutter's
/// own slots read it, with what the page around it cannot tell (the window's
/// row, a field a container gives the bar) left out.
abstract interface class GlassScaffoldBar() implements PreferredSizeWidget {
  /// How far the bar reaches into the page at [context], from where the page
  /// places it: a top bar from the top of its row, under the status bar; a
  /// [GlassBarScrollEdge.floating] or [GlassBarScrollEdge.floatingBare] bottom
  /// bar from the page's bottom edge; any other bottom bar from the top of the
  /// system's bottom inset.
  ///
  /// The page pads its content by it, and by at least the system's inset.
  double extentOf(BuildContext context);

  /// How the page's scroll edge meets the bar.
  GlassBarScrollEdge get scrollEdge;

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
  required final GlassBarScrollEdge? top,

  /// The distance from the page's top to the top bar's far edge.
  required final double topExtent,

  /// The bar at the bottom, or null for none.
  required final GlassBarScrollEdge? bottom,

  /// The distance from the page's bottom to the bottom bar's far edge.
  required final double bottomExtent,

  /// The page's background, resolved.
  required final Color background,

  /// How far the content scrolls before it passes under the top bar.
  final TopBarCollapse collapse = const TopBarCollapse(),

  /// How much of [topExtent] the system's own bar takes (the status bar
  /// above a navigation bar), or null when all of it is the system's.
  final double? topSystemExtent,

  /// Whether they are the edges of glass that floats over a page rather than a
  /// page's own: where no bar stands, its rim cuts the content
  /// ([GlassChrome.floatsAt]).
  final bool rim = false,
}) {
  /// Describes the edges of a page.
  this;

  /// These edges with a bar [height] tall added at [edge] past the page's
  /// bars, as a [GlassSafeAreaBar] adds it: the extent grows by it, and
  /// the edge takes a plain bar's effect ([GlassBarScrollEdge.plain]) unless a
  /// bar with a hard one is there, which then lies under both.
  ChromeEdges adding(AxisDirection edge, double height) {
    GlassBarScrollEdge withBar(GlassBarScrollEdge? bar) => switch (bar) {
      GlassBarScrollEdge.navigation ||
      GlassBarScrollEdge.floatingBare => GlassBarScrollEdge.navigation,
      GlassBarScrollEdge.floating ||
      GlassBarScrollEdge.filled ||
      GlassBarScrollEdge.plain ||
      null => GlassBarScrollEdge.plain,
    };
    final top = edge == AxisDirection.up;
    return ChromeEdges(
      top: top ? withBar(this.top) : this.top,
      topExtent: top ? topExtent + height : topExtent,
      topSystemExtent: topSystemExtent,
      collapse: collapse,
      bottom: top ? bottom : withBar(bottom),
      bottomExtent: top ? bottomExtent : bottomExtent + height,
      background: background,
      rim: rim,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ChromeEdges &&
      other.top == top &&
      other.topExtent == topExtent &&
      other.topSystemExtent == topSystemExtent &&
      other.collapse == collapse &&
      other.bottom == bottom &&
      other.bottomExtent == bottomExtent &&
      other.background == background &&
      other.rim == rim;

  @override
  int get hashCode => Object.hash(
    top,
    topExtent,
    topSystemExtent,
    collapse,
    bottom,
    bottomExtent,
    background,
    rim,
  );
}

/// The floating tab bar a page hides: it slides away while any page asks.
@internal
final class GlassTabBarHiding({
  required MotionClock clock,

  /// Whether a bar floats there, whose place a page may take; a sidebar has
  /// none to give.
  required final bool floats,

  /// Whether the bar's tabs stand in iPhone Duo's column of bars, where they go
  /// and come as [ColumnTabsHidingMotion] has them.
  final bool inColumn = false,

  /// The navigator the bar stands in, or null without one: a route of it over
  /// a page beside the bar is over the bar too, and does not bring it back.
  final NavigatorState? navigator,
}) {
  /// Creates the hiding of a bar that shows, on [clock].
  this : shown = MotionValue<double>(1, clock: clock);

  /// How far the bar shows, from 0 hidden to 1.
  final MotionValue<double> shown;

  /// Whether the bar takes touches: it does unless it hides or is on its way
  /// to.
  late final ValueListenable<bool> takesTouches = MotionSelection(
    () => shown.target == 1,
    clock: shown.clock,
  );

  /// Whether the bar itself is in front, as the `TickerMode` around it says:
  /// where it is, a page below it that a `TickerMode` mutes is in a tab out of
  /// sight, and where it is not, the page may only be covered with it. The
  /// [ChromeHost] of the bar writes it as it builds, before the pages in it.
  bool inFront = true;

  /// The place of the bar, which the bar and the pages that hide it take in
  /// turns.
  late final SlotTurns turns = SlotTurns(clock: shown.clock, shown: shown);

  /// The place of the bar for the containers of pages, or null where no bar
  /// floats.
  GlassContainerSlot? get slot => floats ? turns.ofPages : null;

  final _askers = <Object>{};
  final _pages = <VoidCallback>[];

  /// Adds a page with the bar, which hears with [pageCame] of each one that
  /// comes after it, until [leave].
  void enter(VoidCallback pageCame) {
    for (final came in List.of(_pages)) {
      came();
    }
    _pages.add(pageCame);
  }

  /// Takes out the page that [enter] added with [pageCame].
  void leave(VoidCallback pageCame) => _pages.remove(pageCame);

  /// Hides the bar while [asker] asks with [hidden] true, or another asker
  /// does; [comes] is whether it asks as it comes or goes, and not as it
  /// stands.
  void ask(Object asker, {required bool hidden, bool comes = true}) {
    final changed = hidden ? _askers.add(asker) : _askers.remove(asker);
    if (!changed) return;
    hide(shown, hidden: _askers.isNotEmpty, comes: comes);
    turns.showOwn(shown: _askers.isEmpty);
  }

  /// Moves [shown], from 0 to 1, to its end for [hidden] as the bar goes there.
  void hide(
    MotionValue<double> shown, {
    required bool hidden,
    required bool comes,
  }) => inColumn
      ? ColumnTabsHidingMotion.hide(shown, hidden: hidden, comes: comes)
      : TabBarHidingMotion.hide(shown, hidden: hidden);
}

/// The place of a floating tab bar, over the bar that stands in it.
@internal
class const TabBarPlace({
  /// The turns the bar and the pages that hide it take there.
  required final SlotTurns turns,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// Stands [child], a floating tab bar, in the place of [turns].
  this;

  /// The turns of the place the bar at [context] stands in, or null for a bar
  /// that floats over no page.
  static SlotTurns? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TabBarPlace>()?.turns;

  @override
  bool updateShouldNotify(TabBarPlace oldWidget) =>
      !identical(turns, oldWidget.turns);
}

/// The scroll view the bars of a chrome follow, the latest shown
/// [GlassContentScroll] to claim it, and what a tap on the status bar does
/// to it.
@internal
final class FollowedScroll() extends ValueNotifier<MotionScroll?> {
  /// Creates a follower of no scroll view.
  this : super(null);

  // The claims of the scroll views that show, the latest last.
  final _shown = <MotionScroll, VoidCallback>{};
  VoidCallback? _toTop;

  /// Follows [scroll], which [toTop] sends to its top on a tap on the status
  /// bar.
  void follow(MotionScroll scroll, VoidCallback toTop) {
    _shown.remove(scroll);
    _shown[scroll] = toTop;
    _lead(scroll, toTop);
  }

  /// Leaves [scroll], which no longer shows, for the latest one that does; with
  /// none it stays, as a covered page keeps its bars.
  void hide(MotionScroll scroll) {
    _shown.remove(scroll);
    if (identical(value, scroll) && _shown.isNotEmpty) _leadLatest();
  }

  /// Leaves [scroll], which is gone, for the latest one that shows, or for
  /// none.
  void release(MotionScroll scroll) {
    _shown.remove(scroll);
    if (identical(value, scroll)) _leadLatest();
  }

  void _leadLatest() {
    final latest = _shown.entries.lastOrNull;
    _lead(latest?.key, latest?.value);
  }

  void _lead(MotionScroll? scroll, VoidCallback? toTop) {
    _toTop = toTop;
    value = scroll;
  }

  /// Sends the followed scroll view to its top.
  void scrollToTop() => _toTop?.call();
}

/// The taps on the status bar under a chrome root, the chrome with no chrome
/// around it: the root observes the binding once for every chrome under it.
///
/// A page registers its status-bar band, and a content scroll outside any
/// page its own box. On a tap, each band in front sends the scroll view its
/// page follows, or the content scroll itself, to its top; the listeners
/// hear the tap first, in its frame, before any scroll moves, and only when
/// one does.
@internal
final class ChromeTaps() extends ChangeNotifier with WidgetsBindingObserver {
  /// Creates the taps of a root.
  this;

  final _bands = <GlobalKey, FollowedScroll>{};

  /// Registers the band whose box [band] keys, for the scroll view
  /// [followed] follows.
  void addBand(GlobalKey band, FollowedScroll followed) =>
      _bands[band] = followed;

  /// Takes back what [addBand] registered.
  void removeBand(GlobalKey band, FollowedScroll followed) {
    if (identical(_bands[band], followed)) _bands.remove(band);
  }

  @override
  void handleStatusBarTap() {
    final front = [
      for (final MapEntry(key: band, value: followed) in _bands.entries)
        if (followed.value != null && _foreground(band)) followed,
    ];
    if (front.isEmpty) return;
    notifyListeners();
    for (final followed in front) {
      followed.scrollToTop();
    }
  }

  // Only a page in front takes the tap: its band is what a touch at the top
  // of the screen hits, above a navigation row that shares the status row.
  static bool _foreground(GlobalKey band) {
    final context = band.currentContext;
    final box = context?.findRenderObject();
    if (context == null || box is! RenderBox || !box.attached || !box.hasSize) {
      return false;
    }
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(
      result,
      box.localToGlobal(
        box.size.topCenter(Offset(0, math.min(1, box.size.height / 2))),
      ),
      View.of(context).viewId,
    );
    return result.path.any((entry) => identical(entry.target, box));
  }
}

/// Builds the [GlassChrome] of a page, a floating tab bar or a tab
/// scaffold: it keeps the scroll view the chrome's bars follow, registers
/// a page's status-bar band with its root, and as a root observes the status
/// bar's taps for every chrome under it.
@internal
class const ChromeHost({
  /// The chrome's edges.
  required final ChromeEdges edges,
  required final Widget child,

  /// The floating tab bar of this chrome, or null for none.
  final GlassTabBarHiding? tabBar,

  /// The room a floating tab bar takes at the bottom of the padding below
  /// the chrome: what the bar adds over the padding around it, or what a page
  /// leaves of it after it gives it back; null to keep the chrome around
  /// this one's.
  final double? tabBarClearance,

  /// How tall the tabs are that stand at the foot of the window's column of
  /// bars, or 0 where a page has them out of the way; null to keep the chrome
  /// around this one's, or, with a [tabBar], for tabs that stand elsewhere.
  final double? columnTabs,

  /// The box a touch on the status bar hits while the chrome's page is in
  /// front, or null for a chrome that is no page.
  final GlobalKey? band,
  super.key,
}) extends StatefulWidget {
  /// Creates the host of a chrome.
  this;

  @override
  State<ChromeHost> createState() => _ChromeHostState();
}

class _ChromeHostState() extends State<ChromeHost> {
  final _followed = FollowedScroll();
  GlassChrome? _outer;
  bool _liesOver = false;
  ChromeTaps? _own;
  ChromeTaps? _taps;
  GlobalKey? _band;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _outer = GlassChrome.maybeOf(context);
    _liesOver = GlassChrome.liesOverAt(context);
    _place();
  }

  @override
  void didUpdateWidget(ChromeHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.band != widget.band) _place();
  }

  // A root keeps taps of its own; a chrome under one registers with its
  // root's.
  void _place() {
    final root = _outer == null;
    final taps = root ? (_own ??= ChromeTaps()) : _outer!.taps;
    final band = widget.band;
    if (identical(taps, _taps) && identical(band, _band)) return;
    if (_band case final old?) _taps?.removeBand(old, _followed);
    if (!identical(taps, _taps)) {
      if (identical(_taps, _own)) {
        _drop();
      } else if (root) {
        WidgetsBinding.instance.addObserver(taps);
      }
    }
    _taps = taps;
    _band = band;
    if (band != null) taps.addBand(band, _followed);
  }

  void _drop() {
    if (_own case final own?) {
      WidgetsBinding.instance.removeObserver(own);
      own.dispose();
      _own = null;
    }
  }

  @override
  void dispose() {
    if (_band case final band?) _taps?.removeBand(band, _followed);
    _drop();
    _followed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    widget.tabBar?.inFront = followsMotion(context);
    return GlassChrome(
      edges: widget.edges,
      active: _followed,
      taps: _taps!,
      band: widget.band,
      outer: _outer,
      liesOver: _liesOver,
      tabBar: widget.tabBar,
      tabBarClearance: widget.tabBarClearance,
      columnTabs: widget.columnTabs,
      child: widget.child,
    );
  }
}

/// The chrome of a page: its edges, and the scroll view its bars follow,
/// the latest onstage [GlassContentScroll] to claim it.
@internal
class const GlassChrome({
  /// The page's edges.
  required final ChromeEdges edges,

  /// The scroll view the bars follow.
  required final FollowedScroll active,

  /// The taps on the status bar under this chrome's root.
  required final ChromeTaps taps,

  /// The page's status-bar band, or null for a chrome that is no page.
  required final GlobalKey? band,

  /// The chrome around this one, such as a tab scaffold's around a page:
  /// its bars follow the same scroll view, unless this one [liesOver] it.
  required final GlassChrome? outer,

  /// Whether this chrome lies over the page of [outer] ([liesOverAt]).
  required final bool liesOver,
  required super.child,

  /// The floating tab bar this chrome is under, or null for none.
  final GlassTabBarHiding? tabBar,

  /// The room a floating tab bar takes at the bottom of the padding below
  /// the chrome, or null to keep the chrome around this one's.
  final double? tabBarClearance,

  /// How tall the tabs at the foot of the window's column of bars are
  /// ([ChromeHost.columnTabs]).
  final double? columnTabs,
  super.key,
}) extends InheritedWidget {
  /// Creates the chrome scope.
  this;

  /// The chromes whose bars follow what scrolls in this one: itself and those
  /// around it, up to one that [liesOver] the page of the next.
  Iterable<GlassChrome> get followers sync* {
    for (
      GlassChrome? at = this;
      at != null;
      at = at.liesOver ? null : at.outer
    ) {
      yield at;
    }
  }

  GlassChrome? get _tabBarChrome {
    for (GlassChrome? at = this; at != null; at = at.outer) {
      if (at.tabBar != null) return at;
    }
    return null;
  }

  /// The floating tab bar of this chrome or of one around it.
  GlassTabBarHiding? get nearestTabBar => _tabBarChrome?.tabBar;

  /// The room a floating tab bar takes at the bottom of the padding below
  /// this chrome, or 0 for none: a page that hid the bar leaves the pages in
  /// it none to give back.
  double get nearestTabBarClearance {
    for (GlassChrome? at = this; at != null; at = at.outer) {
      if (at.tabBarClearance case final clearance?) return clearance;
    }
    return 0;
  }

  /// How tall the tabs at the foot of the window's column of bars are at
  /// [context], 0 for none there; null where the tabs around [context] stand
  /// elsewhere, and its bars in their rows with them.
  static double? columnTabsOf(BuildContext context) {
    for (var at = maybeOf(context); at != null; at = at.outer) {
      if (at.columnTabs case final tabs?) return tabs;
      if (at.tabBar != null) return null;
    }
    return 0;
  }

  /// This chrome with [edges] in place of its own, over [child].
  GlassChrome withEdges(ChromeEdges edges, {required Widget child}) =>
      GlassChrome(
        edges: edges,
        active: active,
        taps: taps,
        band: band,
        outer: outer,
        liesOver: liesOver,
        tabBar: tabBar,
        tabBarClearance: tabBarClearance,
        columnTabs: columnTabs,
        child: child,
      );

  /// The nearest chrome, or null outside a page.
  static GlassChrome? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GlassChrome>();

  /// The chrome whose bars cover and follow what scrolls at [context]: the
  /// nearest, or null where the content [liesOverAt] its page.
  static GlassChrome? maybeOverContentOf(BuildContext context) =>
      liesOverAt(context) ? null : maybeOf(context);

  /// Whether [context] lies over the page of the nearest chrome and is no part
  /// of it: in glass that floats there ([floatsAt]), or in a presentation shown
  /// from the page, such as a sheet on [PresentationLevel.page]. The bars of
  /// the page follow nothing that scrolls in it.
  static bool liesOverAt(BuildContext context) =>
      floatsAt(context) || isPresentedAt(context);

  /// Whether a presentation shown from the page of the nearest chrome holds
  /// [context].
  static bool isPresentedAt(BuildContext context) =>
      maybeOf(context) != null && !isOfSamePresentation<GlassChrome>(context);

  /// Whether [context] lies in glass that floats over the page of the nearest
  /// chrome, such as the list of an app's panel or a popover: the page's bars
  /// lie beside that glass, and its rim is where the content ends.
  ///
  /// It makes no dependency: a widget comes into other glass or leaves it only
  /// as it moves in the tree, which has it read its dependencies again.
  static bool floatsAt(BuildContext context) {
    var floats = false;
    context.visitAncestorElements((element) {
      final widget = element.widget;
      floats =
          widget is GlassSurface ||
          widget is GlassIsland ||
          widget is RawGlassPopover;
      return !floats && widget is! GlassChrome;
    });
    return floats;
  }

  @override
  bool updateShouldNotify(GlassChrome oldWidget) =>
      edges != oldWidget.edges ||
      active != oldWidget.active ||
      taps != oldWidget.taps ||
      outer != oldWidget.outer ||
      liesOver != oldWidget.liesOver ||
      tabBar != oldWidget.tabBar ||
      tabBarClearance != oldWidget.tabBarClearance ||
      columnTabs != oldWidget.columnTabs;
}
