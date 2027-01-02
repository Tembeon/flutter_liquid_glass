import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/foundation/environment.dart'
    show GlassBarColumnRoom;
import 'package:apple_liquid_glass/src/foundation/heard_in_frame.dart';
import 'package:apple_liquid_glass/src/foundation/theme.dart';
import 'package:apple_liquid_glass/src/motion_laws/row_scroll_motion.dart';
import 'package:apple_liquid_glass/src/raw/sheet.dart';
import 'package:apple_liquid_glass/src/surfaces/container_slot.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_navigators.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_room.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome_content_scroll.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome_keyboard_bar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/lifted_room.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/navigation_bar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/navigation_bar_supplements.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/page_background.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/toolbar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/top_bar_collapse.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/toast_bars.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// An iOS 27 page: its content scrolls under a navigation bar at the top
/// and a toolbar at the bottom.
///
/// UIKit: a `UIViewController`'s view with its navigation bar and toolbar.
/// SwiftUI: a view with `navigationTitle` and `toolbar` in a
/// `NavigationStack`. Flutter: `CupertinoPageScaffold`.
///
/// Pass the content as [child], a [GlassNavigationBar] as
/// [navigationBar] and a [GlassToolbar] as [toolbar], both optional. The bars
/// follow the content's scroll view, the outermost vertical one that passes
/// under them, and the scroll edge effects are drawn over it. Wrap it in a
/// [GlassContentScroll] to choose the effects, how a drag lets the keyboard go
/// or which of several nested scroll views the bars follow. Push the page as a
/// `GlassPageRoute` so neighbouring pages share their bars, or give one to each
/// tab of a `GlassTabScaffold`.
///
/// ```dart
/// GlassPageScaffold(
///   navigationBar: const GlassNavigationBar(title: Text('Photos')),
///   toolbar: GlassToolbar(
///     items: [
///       GlassBarItem(
///         icon: const Icon(CupertinoIcons.share),
///         onPressed: () => debugPrint('share'),
///       ),
///     ],
///   ),
///   child: ListView(children: const [Text('Album')]),
/// )
/// ```
///
/// The page draws no glass of its own: it fills [backgroundColor] on every
/// renderer, and its bars draw their capsules as they say. In a sheet the
/// fill shows as the sheet docks, so the sheet's glass shows through while
/// it floats, as a grouped list's background does in an iOS 27 sheet.
/// The scroll edge effects come from the renderer: the liquid and fake
/// renderers blur the content under a bar before it fades toward the
/// background, and the flat renderer, which also draws when no
/// `GlassScope` is above, fades it without a blur.
///
/// Where the window has iPhone Duo's column of bars, the items with an icon of
/// both bars stand in it and the content keeps clear of it by its side
/// padding: the navigation bar's items from the top, the toolbar's from the
/// bottom, over the tabs of a `GlassTabScaffold`.
///
/// The bars float over [child]; the media query padding below them grows
/// by their extents, so a `ListView`'s content starts under the navigation
/// bar and can scroll clear of the toolbar (a `CustomScrollView` takes the
/// padding through a `SliverSafeArea`, as under `CupertinoPageScaffold`).
/// A tap on the status bar scrolls the content the bars follow to its top
/// on iOS's measured curve ([ScrollToTopCurve]) and expands a
/// minimized tab bar at once. While the on-screen keyboard shows, the
/// content ends at its top ([resizeToAvoidBottomInset]).
///
/// A bar of the app's own, any [PreferredSizeWidget] such as a
/// `PreferredSize`, takes either slot as UIKit's `safeAreaBar` and
/// `UIScrollEdgeElementContainerInteraction` take a custom bar: the content
/// keeps clear of its preferred height, and the edge effect lies under it,
/// soft by default as UIKit's automatic effect is under a bar that is
/// neither a navigation bar nor a floating one.
///
/// Fidelity. Fitted to iOS 27.2 simulator frames: the scroll to the top on a
/// status bar tap (scroll view passport, "Animated scrolls"). Not checked:
/// under a custom bar the hard band reaches the bar's far edge, where UIKit's
/// reaches max(h, 62) at the top and h at the bottom for a bar h tall (bars
/// passport, "Inline title, large title, edge effect").
///
/// See also:
///
///  * [GlassNavigationBar] and [GlassToolbar], its bars.
///  * [GlassScaffoldBar], what it asks of a bar of its own.
///  * [GlassContentScroll], which sets how the page's scroll view scrolls under
///    the bars.
///  * `GlassTabScaffold`, which holds a page in each tab.
class const GlassPageScaffold({
  /// The page's content.
  required final Widget child,

  /// The bar at the top, below the status bar, such as a
  /// [GlassNavigationBar]; the page asks a [GlassScaffoldBar] how far it
  /// reaches and reads any other bar's preferred size.
  final PreferredSizeWidget? navigationBar,

  /// The bar at the bottom, such as a [GlassToolbar]; a floating
  /// [GlassScaffoldBar] stands at the page's bottom edge and keeps its own
  /// inset from it, any other bar stands above the system's bottom inset.
  final PreferredSizeWidget? toolbar,

  /// The page's background; by default the one the page's container gives,
  /// such as the tinted sidebar of a `GlassSplitView`'s primary column or a
  /// sheet's own `GlassSheetStyle.backgroundColor`, and
  /// [GlassColorScheme.background] of the theme elsewhere, systemBackground
  /// where the app sets none.
  ///
  /// [GlassColors.systemGroupedBackground], for a page of cards, gives way to
  /// the theme's background too, as it does in a `GlassListBackground`.
  final Color? backgroundColor,

  /// Whether the content ends at the top of the on-screen keyboard, as under
  /// `CupertinoPageScaffold`, so a focused text field scrolls clear of it; true
  /// by default.
  ///
  /// The navigation bar stays, and a toolbar, a [GlassToolbar] too, and a tab
  /// bar stay at the bottom under the keyboard, as UIKit's do.
  ///
  /// The page reads the keyboard's height in each frame from
  /// [GlassKeyboard.heightOf], so it follows a finger that drags the
  /// keyboard down (`GlassContentScroll.keyboardDismissBehavior`), and takes
  /// the keyboard out of the bottom view inset below it. Set it to false for
  /// content that keeps clear of the keyboard itself, such as a
  /// [GlassKeyboardBar], which then heads where the keyboard comes to rest
  /// as the platform announces it.
  final bool resizeToAvoidBottomInset = true,

  /// Whether the floating tab bar over the page fades away while the page
  /// shows, as UIKit's `hidesBottomBarWhenPushed` and
  /// `setTabBarHidden(_:animated:)` hide it; false by default.
  ///
  /// A `GlassContainer` of the page takes the bar's place with
  /// `GlassTabBar.maybeSlotOf`: the bar then turns into its islands instead,
  /// as a chat's message field and send button.
  ///
  /// A page shows while it is the top page of its stack in the selected
  /// tab. A page above it, another tab, or the flag going false brings the
  /// bar back. The bar draws over the page's own [toolbar], as UIKit's tab
  /// bar draws over a navigation controller's toolbar, so a page that
  /// selects its content and acts on it with a toolbar hides the bar, as
  /// Photos does.
  ///
  /// A page that hides the bar from its first frame, such as one pushed
  /// with it, is laid out without the bar's room, and the pages under it
  /// keep theirs, as UIKit lays out a view controller that
  /// `hidesBottomBarWhenPushed`. A page that starts hiding it while it
  /// shows gives the room back as the bar fades, as
  /// `setTabBarHidden(_:animated:)` moves the safe area.
  final bool hidesTabBar = false,
  super.key,
}) extends StatefulWidget {
  /// Creates a page.
  this;

  @override
  State<GlassPageScaffold> createState() => _GlassPageScaffoldState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        ColorProperty('backgroundColor', backgroundColor, defaultValue: null),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'resizeToAvoidBottomInset',
          resizeToAvoidBottomInset,
          defaultValue: true,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'hidesTabBar',
          hidesTabBar,
          defaultValue: false,
        ),
      );
  }
}

class _GlassPageScaffoldState() extends State<GlassPageScaffold> {
  final _statusBar = GlobalKey();
  final _lift = PageRise();
  final _searching = ValueNotifier<double>(0);
  final _rowAway = ValueNotifier<double>(0);
  final _rowEdge = ValueNotifier<RowEdge>((presence: 1, strength: 1));
  GlassTabBarHiding? _tabBar;
  // How much of the tab bar's room the page keeps, 1 to 0: it moves only when
  // the flag changes on a page already built.
  late final _barRoom = MotionValue<double>(
    widget.hidesTabBar ? 0 : 1,
    clock: MotionClockScope.of(context),
  )..addListener(_barRoomMoved);
  double _clearance = 0;

  void _barRoomMoved() {
    if (_clearance > 0) setState(() {});
  }

  // What a sheet becoming a capsule moves, kept while its capsule and the
  // toolbar's stand hold: the page rebuilds on every keyboard frame.
  _CapsuleShifts? _shifts;

  // The shifts of [capsule] for a toolbar whose items reach [extent] above
  // the bottom and stand [room] above it: the band they take, centred in
  // the capsule.
  _CapsuleShifts _shiftsOf(
    GlassSheetCapsule capsule, {
    required double extent,
    required double room,
  }) {
    if (_shifts case final shifts?
        when identical(shifts.capsule, capsule) &&
            shifts.extent == extent &&
            shifts.room == room) {
      return shifts;
    }
    return _shifts = (
      capsule: capsule,
      extent: extent,
      room: room,
      bar: _CapsuleShift(capsule, (share, height) => -height * share),
      content: _CapsuleShift(capsule, (share, height) => height * share),
      toolbar: _CapsuleShift(
        capsule,
        (share, height) => (extent + room - height) / 2 * share,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _askTabBar();
  }

  @override
  void didUpdateWidget(GlassPageScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.hidesTabBar != oldWidget.hidesTabBar) {
      _askTabBar(comes: false);
      final hidden = widget.hidesTabBar;
      if (_tabBar case final tabBar?) {
        tabBar.hide(_barRoom, hidden: hidden, comes: false);
      } else {
        TabBarHidingMotion.hide(_barRoom, hidden: hidden);
      }
    }
  }

  final _content = GlobalKey();

  // The row that heard of the page's bar.
  GlassBarRow? _row;

  // The bar builds after the content, whose own bars would have the page's back
  // button until they hear of it.
  void _tellRow() {
    final row = widget.navigationBar is GlassNavigationBar
        ? GlassPageBarLink.rowOf(context)
        : null;
    if (!identical(row, _row)) _row?.leaves(this);
    _row = row?..stand(this, GlassBarRow.page);
  }

  // The page's route, and whether the page asks for the bar to hide while it
  // stays.
  ModalRoute<Object?>? _route;
  bool _hidesTabBar = false;

  // Whether the tab the page is in shows, and whether the page draws: a tab
  // an app keeps itself says that it is out of sight with a TickerMode.
  bool _tabShown = true;
  bool _follows = true;

  void _askTabBar({bool comes = true}) {
    final tabBar = GlassChrome.maybeOf(context)?.nearestTabBar;
    if (!identical(tabBar, _tabBar)) {
      _leaveTabBar();
      _tabBar = tabBar;
      tabBar?.enter(_askAgain);
    }
    final route = ModalRoute.of(context);
    if (!identical(route, _route)) {
      _route?.animation?.removeStatusListener(_routeMoved);
      _route = route;
      route?.animation?.addStatusListener(_routeMoved);
    }
    if (widget.hidesTabBar) {
      _tabShown = GlassTabShown.of(context);
      _follows = followsMotion(context);
    }
    _askAgain(comes: comes);
  }

  // A page that takes the place of a menu over this one, or comes over a
  // dialog there, leaves this page's build alone, and may come while this
  // page is out of the tree on its way to another place in it.
  void _askAgain({bool comes = true}) {
    final route = _route;
    _hidesTabBar =
        widget.hidesTabBar &&
        _tabShown &&
        (_follows || !(_tabBar?.inFront ?? true)) &&
        (route == null ||
            identical(route.navigator, _tabBar?.navigator) ||
            !_isCovered(route));
    _tellTabBar(comes: comes);
  }

  // Whether a page covers the page of [route]. A dialog or a menu over it
  // leaves it showing, unless they stand over a page that hides it whole.
  bool _isCovered(ModalRoute<Object?> route) {
    if (route.isCurrent) return false;
    Route<Object?>? top;
    route.navigator?.popUntil((present) {
      top = present;
      return true;
    });
    return !_follows || top is PageRoute;
  }

  // A pop leaves the popped page's build alone: its route's animation tells
  // of it before the frame it starts in.
  void _routeMoved(AnimationStatus _) => _tellTabBar();

  void _tellTabBar({bool comes = true}) => _tabBar?.ask(
    this,
    hidden: _hidesTabBar && !routeLeaves(_route),
    comes: comes,
  );

  void _leaveTabBar() => _tabBar
    ?..ask(this, hidden: false)
    ..leave(_askAgain);

  @override
  void dispose() {
    _route?.animation?.removeStatusListener(_routeMoved);
    _leaveTabBar();
    _row?.leaves(this);
    _barRoom.removeListener(_barRoomMoved);
    _lift.dispose();
    _searching.dispose();
    _rowAway.dispose();
    _rowEdge.dispose();
    super.dispose();
  }

  GlassBarScrollEdge? _scrollEdgeOf(
    PreferredSizeWidget? bar, [
    BarColumn? column,
  ]) => switch (bar) {
    null => null,
    GlassNavigationBar() => bar.scrollEdgeAt(context),
    GlassToolbar() => bar.scrollEdgeBeside(context, column),
    GlassScaffoldBar(:final scrollEdge) => scrollEdge,
    _ => GlassBarScrollEdge.plain,
  };

  double _extent(PreferredSizeWidget bar, BarColumn? column) => switch (bar) {
    GlassToolbar() => bar.extentBeside(context, column),
    GlassScaffoldBar() => bar.extentOf(context),
    _ => bar.preferredSize.height,
  };

  @override
  Widget build(BuildContext context) {
    _tellRow();
    final outer = GlassChrome.maybeOf(context);
    final given = MediaQuery.of(context);
    _clearance = outer?.nearestTabBarClearance ?? 0;
    final givenBack = _clearance * (1 - _barRoom.value.clamp(0.0, 1.0));
    final media = givenBack <= 0
        ? given
        : given.copyWith(
            padding: given.padding.copyWith(
              bottom: math.max(0, given.padding.bottom - givenBack),
            ),
          );
    final navigationBar = widget.navigationBar;
    final toolbar = widget.toolbar;
    final column = GlassPageBarLink.columnOf(
      context,
      hidesTabBar: widget.hidesTabBar,
    );
    final over = GlassEnvironment.of(context).barColumn.hasRoom ? column : null;
    final rowTop = BarRoom.rowTopOf(context);
    final top = switch (navigationBar) {
      null => media.padding.top,
      _ => math.max(media.padding.top, rowTop + _extent(navigationBar, column)),
    };
    final bottomBar = _scrollEdgeOf(toolbar, column);
    final floating = bottomBar?.floats ?? false;
    final keyboard = widget.resizeToAvoidBottomInset
        ? GlassKeyboard.heightOf(context)
        : 0.0;
    final toolbarExtent = toolbar == null ? 0.0 : _extent(toolbar, column);
    final below = switch (toolbar) {
      null => math.max<double>(0, media.padding.bottom - keyboard),
      _ when floating => math.max<double>(
        0,
        math.max(media.padding.bottom, toolbarExtent) - keyboard,
      ),
      _ => math.max<double>(
        0,
        media.padding.bottom + toolbarExtent - keyboard,
      ),
    };
    final background = GlassDynamicColor.resolve(
      switch (widget.backgroundColor) {
        final color? => glassPageColorOf(context, color),
        null =>
          GlassPageBackground.maybeOf(context) ??
              GlassTheme.colorsOf(context).background,
      },
      context,
    );
    // In a sheet that becomes a capsule a floating toolbar takes the
    // capsule, as Maps' search field is its collapsed card: the page's
    // navigation bar slides up and its content down out of it, and the
    // toolbar settles centred in it. One whose items all stand in the window's
    // column leaves the capsule to the bar's title (iOS 27.3 simulator).
    final sheet = floating && toolbarExtent > 0
        ? GlassSheet.maybeCapsuleOf(context)
        : null;
    final capsule = sheet == null
        ? null
        : _shiftsOf(
            sheet,
            extent: toolbar is GlassToolbar
                ? toolbar.itemsExtentBeside(context, column)
                : toolbarExtent,
            room: BarRoom.bottomOf(
              context,
              inset: GlassToolbar.bottomInsetOf(context),
            ),
          );
    // The key keeps the content's state as a toolbar comes or goes.
    final content = KeyedSubtree(
      key: _content,
      child: PageContentScroll(child: widget.child),
    );
    final edges = ChromeEdges(
      top: _scrollEdgeOf(navigationBar),
      topExtent: top,
      topSystemExtent: media.padding.top,
      collapse: switch (navigationBar) {
        GlassNavigationBar() when column != null => TopBarCollapse(
          extent: navigationBar.scrolledUnderAfterOf(context),
          row: GlassNavigationBar.heightOf(context),
          rowAway: _rowAway,
          rowEdge: _rowEdge,
        ),
        GlassScaffoldBar() => TopBarCollapse(
          extent: navigationBar.scrolledUnderAfterOf(context),
        ),
        _ => const TopBarCollapse(),
      },
      bottom: below <= 0
          ? null
          : toolbar == null
          ? outer?.edges.bottom
          : bottomBar,
      bottomExtent: below,
      background: background,
    );
    return ChromeHost(
      edges: edges,
      band: _statusBar,
      // The flag's end, not the moving share: a page in this one that hides
      // the bar gives back only what this one keeps.
      tabBarClearance: widget.hidesTabBar ? 0 : _clearance,
      columnTabs: widget.hidesTabBar && column != null ? 0 : null,
      child: GlassVibrantFill(
        color: background,
        child: Stack(
          fit: StackFit.expand,
          children: [
            MotionTransition(
              translateY: _lift,
              child: LiftedRoom(
                lift: _lift,
                child: Padding(
                  padding: EdgeInsets.only(bottom: keyboard),
                  child: GlassKeyboardInsets(
                    data: media.copyWith(
                      padding: media.padding.copyWith(top: top, bottom: below),
                    ),
                    height: widget.resizeToAvoidBottomInset
                        ? 0
                        : media.viewInsets.bottom,
                    restHeight: widget.resizeToAvoidBottomInset
                        ? 0
                        : GlassKeyboard.of(context).restHeight,
                    child: Semantics(
                      container: true,
                      explicitChildNodes: true,
                      sortKey: const OrdinalSortKey(1),
                      child: capsule == null
                          ? content
                          : MotionTransition(
                              translateY: capsule.content,
                              child: content,
                            ),
                    ),
                  ),
                ),
              ),
            ),
            // Under the bars: a navigation row in the status row, as on the
            // iPhone Duo, takes its own taps. The Duo's column has the status
            // bar at its top.
            Positioned(
              top: 0,
              left: over?.side == GlassBarColumnSide.right ? null : 0,
              right: over?.side == GlassBarColumnSide.left ? null : 0,
              width: over?.width,
              height: over?.room.top ?? media.padding.top,
              child: MetaData(
                key: _statusBar,
                behavior: HitTestBehavior.opaque,
                child: const SizedBox.expand(),
              ),
            ),
            if (navigationBar != null)
              Positioned(
                top: rowTop,
                left: 0,
                right: 0,
                child: ClearOfToasts(
                  edge: AxisDirection.up,
                  extent:
                      _extent(navigationBar, column) - edges.collapse.atStart,
                  child: PageLift(
                    lift: _lift,
                    searching: _searching,
                    rowAway: _rowAway,
                    rowEdge: _rowEdge,
                    child: Semantics(
                      container: true,
                      explicitChildNodes: true,
                      sortKey: const OrdinalSortKey(0),
                      child: capsule == null
                          ? navigationBar
                          : MotionTransition(
                              translateY: capsule.bar,
                              child: navigationBar,
                            ),
                    ),
                  ),
                ),
              ),
            if (toolbar != null)
              Positioned(
                left: 0,
                right: 0,
                bottom: floating ? 0 : media.padding.bottom,
                child: ClearOfToasts(
                  edge: AxisDirection.down,
                  child: PageLift(
                    lift: _lift,
                    searching: _searching,
                    rowAway: _rowAway,
                    rowEdge: _rowEdge,
                    child: Semantics(
                      container: true,
                      explicitChildNodes: true,
                      sortKey: const OrdinalSortKey(2),
                      child: capsule == null
                          ? toolbar
                          : MotionTransition(
                              translateY: capsule.toolbar,
                              child: toolbar,
                            ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// How far a page moves up while its stacked search shows: written by the
/// navigation bar's search, followed by the page's content, its bar and the
/// shared bar's capsules.
@internal
class const PageLift({
  /// How far the page is up.
  required final PageRise lift,

  /// How far the toolbar's search has come into focus, 0 to 1: written by
  /// the toolbar's search, followed by the navigation bar, which rises out
  /// of the way with the page.
  required final ValueNotifier<double> searching,

  /// How far the content has the navigation bar's row away, up to its height
  /// ([TopBarCollapse.rowAway]): written by the bar.
  required final ValueNotifier<double> rowAway,

  /// The edge effect under that row as it comes back
  /// ([TopBarCollapse.rowEdge]): written by the bar.
  required final ValueNotifier<RowEdge> rowEdge,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// Provides [lift] to the navigation bar below.
  this;

  /// The lift around [context], or null.
  static PageRise? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<PageLift>()?.lift;

  /// The toolbar search's focus around [context], or null.
  static ValueNotifier<double>? searchingOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<PageLift>()?.searching;

  /// What the page around [context] hears of its bar's row, or null.
  static ({ValueNotifier<double> away, ValueNotifier<RowEdge> edge})? rowOf(
    BuildContext context,
  ) => switch (context.getInheritedWidgetOfExactType<PageLift>()) {
    PageLift(:final rowAway, :final rowEdge) => (away: rowAway, edge: rowEdge),
    null => null,
  };

  @override
  bool updateShouldNotify(PageLift oldWidget) =>
      lift != oldWidget.lift ||
      searching != oldWidget.searching ||
      rowAway != oldWidget.rowAway ||
      rowEdge != oldWidget.rowEdge;
}

typedef _CapsuleShifts = ({
  GlassSheetCapsule capsule,
  double extent,
  double room,
  _CapsuleShift bar,
  _CapsuleShift content,
  _CapsuleShift toolbar,
});

// One shift a sheet's capsule makes in the page, worked out on read.
final class _CapsuleShift(
  final GlassSheetCapsule _capsule,
  final double Function(double share, double height) _at,
) extends HeardThrough implements ValueListenable<double> {
  @override
  double get value => _at(_capsule.share, _capsule.height);

  @override
  Iterable<Listenable> get sources => [_capsule];
}
