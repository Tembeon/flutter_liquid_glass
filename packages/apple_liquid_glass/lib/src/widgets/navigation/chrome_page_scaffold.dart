import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis.dart';
import 'package:apple_liquid_glass/src/foundation/keyboard.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_navigators.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_room.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome_content_scroll.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome_keyboard_bar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/navigation_bar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/navigation_bar_supplements.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/toolbar.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/sheet.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// The background a [GlassPageScaffold] without a background color of its
/// own takes, given by the container it stands in, such as the tinted
/// sidebar of a split view's primary column.
@internal
class GlassPageBackground extends InheritedWidget {
  /// Gives the pages of [child] [color].
  const GlassPageBackground({
    required this.color,
    required super.child,
    super.key,
  });

  /// The pages' background.
  final Color color;

  /// The background around [context], or null for none.
  static Color? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GlassPageBackground>()?.color;

  @override
  bool updateShouldNotify(GlassPageBackground oldWidget) =>
      color != oldWidget.color;
}

/// An iOS 27 page: its content scrolls under a navigation bar at the top
/// and a toolbar at the bottom.
///
/// UIKit: a `UIViewController`'s view with its navigation bar and toolbar.
/// SwiftUI: a view with `navigationTitle` and `toolbar` in a
/// `NavigationStack`. Flutter: `CupertinoPageScaffold`.
///
/// Pass the content as [child], a [GlassNavigationBar] as
/// [navigationBar] and a [GlassToolbar] as [toolbar], both optional. Wrap
/// the content's scroll view in a [GlassContentScroll]: the bars follow
/// that scroll view, and it draws the scroll edge effects under them. Push
/// the page as a `GlassPageRoute` so neighbouring pages share their bars,
/// or give one to each tab of a `GlassTabScaffold`.
///
/// ```dart
/// GlassPageScaffold(
///   navigationBar: const GlassNavigationBar(title: Text('Photos')),
///   toolbar: GlassToolbar(
///     items: [
///       GlassBarButton(
///         icon: const Icon(CupertinoIcons.share),
///         onPressed: () => debugPrint('share'),
///       ),
///     ],
///   ),
///   child: GlassContentScroll(
///     child: ListView(children: const [Text('Album')]),
///   ),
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
/// The bars float over [child]; the media query padding below them grows
/// by their extents, so a `ListView`'s content starts under the navigation
/// bar and can scroll clear of the toolbar (a `CustomScrollView` takes the
/// padding through a `SliverSafeArea`, as under `CupertinoPageScaffold`).
/// A tap on the status bar scrolls the content the bars follow to its top
/// on iOS's measured curve ([ScrollToTopCurve], 1.6 s) and expands a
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
///  * [GlassContentScroll], which marks the page's scroll view.
///  * `GlassTabScaffold`, which holds a page in each tab.
class GlassPageScaffold extends StatefulWidget {
  /// Creates a page.
  const GlassPageScaffold({
    required this.child,
    this.navigationBar,
    this.toolbar,
    this.backgroundColor,
    this.resizeToAvoidBottomInset = true,
    this.hidesTabBar = false,
    super.key,
  });

  /// The bar at the top, below the status bar.
  final PreferredSizeWidget? navigationBar;

  /// The bar at the bottom, such as a [GlassToolbar]; a floating one keeps
  /// its own inset from the screen's bottom edge.
  final PreferredSizeWidget? toolbar;

  /// The page's background; by default the one the page's container gives,
  /// such as the tinted sidebar of a `GlassSplitView`'s primary column, and
  /// [GlassColors.systemBackground] elsewhere.
  final Color? backgroundColor;

  /// The page's content.
  final Widget child;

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
  final bool resizeToAvoidBottomInset;

  /// Whether the floating tab bar over the page fades away while the page
  /// shows, as UIKit's `hidesBottomBarWhenPushed` and
  /// `setTabBarHidden(_:animated:)` hide it; false by default.
  ///
  /// A page shows while it is the top page of its stack in the selected
  /// tab. A page above it, another tab, or the flag going false brings the
  /// bar back. The bar draws over the page's own [toolbar], as UIKit's tab
  /// bar draws over a navigation controller's toolbar, so a page that
  /// selects its content and acts on it with a toolbar hides the bar, as
  /// Photos does. The page's bottom padding gives the bar's room back as
  /// the bar fades, as UIKit's safe area does.
  final bool hidesTabBar;

  @override
  State<GlassPageScaffold> createState() => _GlassPageScaffoldState();
}

class _GlassPageScaffoldState extends State<GlassPageScaffold>
    with WidgetsBindingObserver {
  final _active = ValueNotifier<MotionScroll?>(null);
  final _statusBar = GlobalKey();
  final _lift = ValueNotifier<double>(0);
  final _searching = ValueNotifier<double>(0);
  GlassTabBarHiding? _tabBar;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _askTabBar();
  }

  @override
  void didUpdateWidget(GlassPageScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.hidesTabBar != oldWidget.hidesTabBar) _askTabBar();
  }

  void _askTabBar() {
    final tabBar = GlassChrome.maybeOf(context)?.nearestTabBar;
    if (!identical(tabBar, _tabBar)) {
      _tabBar?.ask(this, hidden: false);
      _tabBar = tabBar;
    }
    tabBar?.ask(
      this,
      hidden:
          widget.hidesTabBar &&
          GlassTabShown.of(context) &&
          (ModalRoute.of(context)?.isCurrent ?? true),
    );
  }

  @override
  void dispose() {
    _tabBar?.ask(this, hidden: false);
    WidgetsBinding.instance.removeObserver(this);
    _active.dispose();
    _lift.dispose();
    _searching.dispose();
    super.dispose();
  }

  @override
  void handleStatusBarTap() {
    final scroll = _active.value;
    if (scroll == null || !_foreground()) return;
    _tabBar?.onScrollToTop?.call();
    if (scrollToTopCallbacks[scroll] case final custom?) return custom();
    final position = scroll.position;
    if (position == null || !position.hasPixels) return;
    position
        .animateTo(
          position.axisDirection == AxisDirection.up
              ? position.maxScrollExtent
              : position.minScrollExtent,
          duration: Duration(
            microseconds:
                (ScrollToTopCurve.duration * Duration.microsecondsPerSecond)
                    .round(),
          ),
          curve: const ScrollToTopCurve(),
        )
        .ignore();
  }

  // Only the page in front takes the tap: its status bar is what a touch
  // at the top of the screen hits, above a navigation row that shares the
  // status row.
  bool _foreground() {
    final box = _statusBar.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return false;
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

  static ChromeBar _kind(PreferredSizeWidget? bar) => switch (bar) {
    null => ChromeBar.none,
    GlassNavigationBar() => ChromeBar.navigation,
    GlassToolbar() => ChromeBar.floating,
    _ => ChromeBar.custom,
  };

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final given = widget.navigationBar;
    final field = given is GlassNavigationBar && given.searchField == null
        ? GlassSearchSupplement.fieldOf(context)
        : null;
    final navigationBar = given is GlassNavigationBar && field != null
        ? given.withSearchField(field)
        : given;
    final toolbar = widget.toolbar;
    final rowTop = BarRoom.rowTopOf(context);
    final top = switch (navigationBar) {
      null => media.padding.top,
      GlassNavigationBar(:final scrolledUnderAfter) => math.max(
        media.padding.top,
        rowTop + GlassNavigationBar.heightOf(context) + scrolledUnderAfter,
      ),
      _ => math.max(
        media.padding.top,
        rowTop + navigationBar.preferredSize.height,
      ),
    };
    final bottomBar = _kind(toolbar);
    final floating = bottomBar == ChromeBar.floating;
    final keyboard = widget.resizeToAvoidBottomInset
        ? GlassKeyboard.heightOf(context)
        : 0.0;
    final toolbarTop =
        BarRoom.bottomOf(context, inset: GlassToolbar.bottomInsetOf(context)) +
        GlassToolbar.heightOf(context);
    final below = switch (toolbar) {
      null => math.max<double>(0, media.padding.bottom - keyboard),
      _ when floating => math.max<double>(
        0,
        math.max(media.padding.bottom, toolbarTop) - keyboard,
      ),
      _ => math.max<double>(
        0,
        media.padding.bottom + toolbar.preferredSize.height - keyboard,
      ),
    };
    final background = GlassDynamicColor.resolve(
      widget.backgroundColor ??
          GlassPageBackground.maybeOf(context) ??
          GlassColors.systemBackground,
      context,
    );
    final outer = GlassChrome.maybeOf(context);
    // In a sheet that becomes a capsule a floating toolbar takes the
    // capsule, as Maps' search field is its collapsed card: the page's
    // navigation bar slides up and its content down out of it, and the
    // toolbar settles centred in it.
    final capsule = floating ? GlassSheetInternal.capsuleOf(context) : null;
    final edges = ChromeEdges(
      top: _kind(navigationBar),
      topExtent: top,
      topSystemExtent: media.padding.top,
      scrolledUnderAfter: switch (navigationBar) {
        GlassNavigationBar(:final scrolledUnderAfter) => scrolledUnderAfter,
        _ => 0,
      },
      bottom: below <= 0
          ? ChromeBar.none
          : toolbar == null
          ? outer?.edges.bottom ?? ChromeBar.none
          : bottomBar,
      bottomExtent: below,
      background: background,
    );
    return GlassChrome(
      edges: edges,
      active: _active,
      outer: outer,
      child: GlassVibrantFill(
        color: background,
        child: Stack(
          fit: StackFit.expand,
          children: [
            MotionTransition(
              translateY: _lift,
              child: Padding(
                padding: EdgeInsets.only(bottom: keyboard),
                child: MediaQuery(
                  data: media.copyWith(
                    padding: media.padding.copyWith(top: top, bottom: below),
                    viewInsets: widget.resizeToAvoidBottomInset
                        ? media.viewInsets.copyWith(bottom: 0)
                        : media.viewInsets,
                  ),
                  child: GlassKeyboardInternal.restingIn(
                    context,
                    restHeight: widget.resizeToAvoidBottomInset
                        ? 0
                        : GlassKeyboard.of(context).restHeight,
                    child: Semantics(
                      container: true,
                      sortKey: const OrdinalSortKey(1),
                      child: capsule == null
                          ? widget.child
                          : MotionTransition(
                              translateY: capsule.contentShift,
                              child: widget.child,
                            ),
                    ),
                  ),
                ),
              ),
            ),
            // Under the bars: a navigation row in the status row, as on the
            // iPhone Duo, takes its own taps.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: media.padding.top,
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
                child: PageLift(
                  lift: _lift,
                  searching: _searching,
                  child: Semantics(
                    container: true,
                    sortKey: const OrdinalSortKey(0),
                    child: capsule == null
                        ? navigationBar
                        : MotionTransition(
                            translateY: capsule.barShift,
                            child: navigationBar,
                          ),
                  ),
                ),
              ),
            if (toolbar != null)
              Positioned(
                left: 0,
                right: 0,
                bottom: floating ? 0 : media.padding.bottom,
                child: PageLift(
                  lift: _lift,
                  searching: _searching,
                  child: Semantics(
                    container: true,
                    sortKey: const OrdinalSortKey(2),
                    child: capsule == null
                        ? toolbar
                        : MotionTransition(
                            translateY: capsule.toolbarDrop,
                            child: toolbar,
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
class PageLift extends InheritedWidget {
  /// Provides [lift] to the navigation bar below.
  const PageLift({
    required this.lift,
    required this.searching,
    required super.child,
    super.key,
  });

  /// The page's offset, 0 at rest and negative while lifted.
  final ValueNotifier<double> lift;

  /// How far the toolbar's search has come into focus, 0 to 1: written by
  /// the toolbar's search, followed by the navigation bar, which rises out
  /// of the way with the page.
  final ValueNotifier<double> searching;

  /// The lift around [context], or null.
  static ValueNotifier<double>? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<PageLift>()?.lift;

  /// The toolbar search's focus around [context], or null.
  static ValueNotifier<double>? searchingOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<PageLift>()?.searching;

  @override
  bool updateShouldNotify(PageLift oldWidget) =>
      lift != oldWidget.lift || searching != oldWidget.searching;
}
