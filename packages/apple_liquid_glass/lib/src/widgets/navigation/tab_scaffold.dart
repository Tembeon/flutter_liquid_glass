import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/foundation/direction.dart';
import 'package:apple_liquid_glass/src/foundation/environment.dart';
import 'package:apple_liquid_glass/src/foundation/focus_scopes.dart';
import 'package:apple_liquid_glass/src/foundation/large_text_fit.dart';
import 'package:apple_liquid_glass/src/foundation/media.dart';
import 'package:apple_liquid_glass/src/foundation/misuse.dart';
import 'package:apple_liquid_glass/src/foundation/row_actions.dart';
import 'package:apple_liquid_glass/src/foundation/traits.dart';
import 'package:apple_liquid_glass/src/foundation/transform_between.dart';
import 'package:apple_liquid_glass/src/foundation/unseen_scrolls.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion_laws/bar_column.dart';
import 'package:apple_liquid_glass/src/motion_laws/list_row_animation.dart';
import 'package:apple_liquid_glass/src/motion_laws/tab_bar_hiding_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/tab_sidebar_motion.dart';
import 'package:apple_liquid_glass/src/raw/scoped_repaint_boundary.dart';
import 'package:apple_liquid_glass/src/surfaces/ground.dart';
import 'package:apple_liquid_glass/src/surfaces/press_dim.dart';
import 'package:apple_liquid_glass/src/widgets/controls/badge.dart';
import 'package:apple_liquid_glass/src/widgets/controls/button.dart';
import 'package:apple_liquid_glass/src/widgets/controls/list.dart';
import 'package:apple_liquid_glass/src/widgets/controls/search_field.dart';
import 'package:apple_liquid_glass/src/widgets/controls/search_glyphs.dart';
import 'package:apple_liquid_glass/src/widgets/controls/state_colors.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_navigators.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_room.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome_page_scaffold.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/column_divider.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/floating_tab_bar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/leaving.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/navigation_bar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/navigation_bar_supplements.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/page_route.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/pane.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/reading_parts.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/sidebar_glyph.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/split_view.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/tab_bar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/tab_layout.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/held_ground.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_anchor.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_anchor_semantics.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_entries.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/toast_bars.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

part 'package:apple_liquid_glass/src/widgets/navigation/tab_scaffold.style.g.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/tab_scaffold_column.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/tab_scaffold_keys.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/tab_scaffold_regular.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/tab_scaffold_side.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/tab_scaffold_stack.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/tab_sidebar.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/tab_sidebar_menu.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/tab_sidebar_row.dart';

/// An iOS 27 app of tabs: a tab bar over the selected tab's stack of
/// pages, which lays itself out for the width it is given.
///
/// UIKit: `UITabBarController` whose tabs are navigation controllers, with
/// a split view controller for a tab that is a list and its detail.
/// SwiftUI: `TabView` of `NavigationStack`s and `NavigationSplitView`s.
/// Flutter: `CupertinoTabScaffold` with a `CupertinoTabView` per tab.
///
/// ```dart
/// GlassTabScaffold(
///   tabs: [
///     GlassTab(
///       id: 'home',
///       icon: const Icon(CupertinoIcons.house),
///       label: const Text('Home'),
///       builder: (context) => const HomePage(),
///     ),
///     GlassTab(
///       id: 'inbox',
///       icon: const Icon(CupertinoIcons.tray),
///       label: const Text('Inbox'),
///       builder: (context) => const InboxList(),
///       detailPlaceholderBuilder: (context) => const NoMessageSelected(),
///     ),
///   ],
/// )
/// ```
///
/// Each tab is a stack: [GlassTab.builder] builds its root page, and a page
/// opens the next with `GlassTabStack.of(context).push(GlassPage(...))`.
/// Pages are [GlassPage]s, so they slide in or zoom out of a source, share
/// their navigation bar and go back with a swipe from the leading edge. The
/// stacks live in a [GlassTabController], or in the app's own list where a
/// tab is given [GlassTab.pages], above any layout: a page keeps its state
/// when the width changes and the scaffold shows it differently.
///
/// The [layout] policy decides how the tabs stand for the environment and
/// the size ([GlassTabLayoutPolicy.automatic], UIKit's, by default). With
/// the tabs at the bottom ([GlassTabPlacement.bottom]), as on a phone and
/// in a window compact across, they are a tab bar floating over the bottom,
/// as a [GlassFloatingTabBar] floats it: 21 points from the screen's sides
/// and bottom, or the wide bar 20 above the bottom where the window is
/// regular across or short ([GlassTabBar.metricsOf]), with the media query
/// padding of the pages grown to clear it.
///
/// Where the window has iPhone Duo's column of bars, which
/// `GlassScope.barColumnBehavior` turns off, the tabs stand at its foot
/// ([GlassTabPlacement.column]), one under another on a glass of their own 24
/// points above the window's bottom, under the items of the page's bars. They
/// show their glyphs alone, and screen readers hear their titles. They open
/// under a finger that rests on them or goes along them, larger and with their
/// titles, and the tab it is on as it lifts is selected. A
/// [GlassTab.prominent] tab, the [search] tab and the [action] stand in a
/// circle of their own under the others, the [bottomAccessory] lies over the
/// content's bottom beside the column, and the tabs never minimize.
///
/// Where the layout stands a list beside its pages ([GlassTabLayout.list]),
/// a tab with a [GlassTab.detailPlaceholderBuilder] shows its root page as a
/// column beside the page pushed on it, as a [GlassSplitView] lays out its
/// columns; a page pushed from the root takes the place of the one beside
/// it, and a page pushed from that page goes on top of it in the detail
/// column. Elsewhere every tab is one stack of pages. The root's column has
/// a navigator of its own, so a route pushed with `Navigator.of(context)`
/// from it stays in the column, and the split view's sidebar button hides
/// and shows it ([GlassTab.showsListButton]). With [resizable] a hand drags
/// the column's edge within the layout's [GlassTabLayout.listWidth], and
/// past its minimum hides it where the button shows. The column's width
/// and whether it shows stay across a change of layout and a change of tab
/// ([GlassTabController.splitOf]).
///
/// [GlassTab.builder] builds a tab the first time it is selected; a tab
/// left keeps its state, offstage, with its tickers muted, and remembers
/// what had the focus in it, the focus going to the tab shown as
/// `CupertinoTabScaffold` moves it. Selecting the selected tab again calls its
/// [GlassTab.onReselected], or without one takes its pages off, down to the
/// root, as UIKit's tab bar controller does. A scaffold pushed as a
/// page gives the first page of each tab a back button to the page under
/// it. While the search of
/// [search] is open, [searchBuilder]'s page shows instead of the
/// selected tab, kept the same way once built. Every page below reads the
/// search with [GlassSearchController.of], as SwiftUI's `isSearching` and
/// `dismissSearch`.
///
/// The scaffold draws no glass of its own: it fills the background with
/// [backgroundColor] on every renderer. The bar draws as [GlassTabBar]
/// says, as glass on the liquid and fake renderers and flat on the flat
/// renderer and with no `GlassScope` above.
///
/// With the tabs in a sidebar ([GlassTabPlacement.sidebar]), as on an iPad,
/// they are a tab sidebar, 280 points wide by default
/// ([GlassTabLayout.sidebarWidth]), or its button alone where the sidebar
/// hides: the button shows the sidebar, the sidebar's hides it. Where the
/// layout stands the sidebar beside the content
/// ([GlassTabLayout.sidebarBeside]) it shows by itself, and the content
/// gets its width as its leading safe area, a list tab's column running
/// under it, the sidebar's width wider. Elsewhere it covers the content,
/// dimmed, until a tap on the content or its button hides it. It slides out
/// whole past the side of the window and back in, the content's safe area at
/// its edge all the way. Its button goes with it as far as where the first item
/// of the content's navigation bar would stand and stays there alone, the
/// content's bars starting past it as they start past the window buttons, and
/// keeps the content's safe area; a page that hides the tab bar leaves the
/// button in place. [GlassTabController.showsSidebar] keeps what the buttons
/// chose.
///
/// The sidebar stands on the layout's [GlassTabLayout.sidebarPanel]:
/// UIKit's glass to the window's edges by default; part of the window, an
/// opaque fill with a hairline on the content's side
/// ([GlassTabSidebarPanel.flush]); or glass
/// [GlassTabLayout.sidebarMargin] from the window's edges, the content
/// beside it past the margin ([GlassTabSidebarPanel.floating]). A sidebar
/// over the content floats on every panel but UIKit's.
/// [GlassTabSidebarStyle.backgroundColor] fills a flush panel and tints a
/// glass one apart from the button.
///
/// With [resizable], a hand drags the sidebar's edge within the layout's
/// [GlassTabLayout.sidebarWidth], the content keeping its
/// [GlassTabLayout.minContentWidth] beside it. The safe area follows the edge,
/// and what reads it builds in each of those frames, while what fills the
/// window under the sidebar stands still. 50 points past the minimum the
/// sidebar folds into a rail of its tabs' icons [GlassTabLayout.railWidth]
/// wide, which stands beside the content in either layout, and 50 points past
/// the rail the rail hides and leaves its button; the same drag brings them
/// back, the sidebar at the width it had. A layout that does not fold the
/// sidebar or hide it ([GlassTabLayout.sidebarFolds],
/// [GlassTabLayout.sidebarHides]) leaves that form out, and the sidebar's
/// button then folds it into the rail and back. The arrow keys on the edge step
/// it the same way, and a double tap on it brings back the sidebar at its
/// preferred width. [GlassTabController.sidebarWidth] and
/// [GlassTabController.showsSidebarAsRail] keep what the hand chose; the button
/// shows the form chosen last, and [GlassTabController.layoutState] keeps it
/// all across launches. The sidebar stops short of a hinge, or a fold half
/// open, that splits the window from top to bottom.
///
/// An app with a bar or a sidebar of its own has the scaffold draw neither
/// ([GlassTabPlacement.none]) and builds them around the tabs
/// ([chromeBuilder]), in every window or only where its [layout] says so.
///
/// The search tab is a tab of the bar and a row of the
/// sidebar, beside which its page's navigation bar holds the field; the bottom
/// accessory floats in its own glass at the bottom of
/// the content; the action is a circle beside the bar and a row of the
/// sidebar after the tabs, or before them with
/// [GlassTabBarAction.atSidebarStart], its [GlassTabBarAction.semanticLabel]
/// for a title; beside the sidebar's button alone the bar and the action's
/// circle are gone, the search tab and the action reached through the
/// sidebar. [sidebarHeader] stands above the sidebar's rows and
/// [sidebarFooter] at its bottom, under the tabs with
/// [GlassTab.atSidebarEnd], [sidebarTopBackground] fills the band above
/// them, [sidebarStyle] sets the rows' look and [sidebarRowBuilder] draws
/// them an app's own way. The sidebar is a [GlassTabSidebar] and its edge
/// a [GlassColumnDivider], which a shell of an app's own can use.
///
/// In the sidebar the tabs of a [GlassTabGroup] ([GlassTab.group]) stand under
/// a header that hides and shows their rows, and a row or a header with
/// `menuChildren` opens a context menu. [GlassTabController.collapsedGroups] is
/// which groups are collapsed, and [GlassTabController.layoutState] keeps it
/// too. The bar and iPhone Duo's column show the tabs in the order of [tabs],
/// whatever their groups, but for those with [GlassTab.sidebarOnly], which
/// stand in the sidebar alone: while one of them is selected its page shows,
/// and no tab of the bar is marked.
///
/// While the focus is in the scaffold, [GlassToggleSidebarIntent],
/// control-command-S by default ([shortcuts]), shows and hides the list
/// column of the selected tab where its button shows, else the tab sidebar
/// where the layout lets it hide or fold, as its buttons do; a
/// [GlassSelectTabIntent] selects a tab.
///
/// Fidelity. Measured on iOS 27: the bar's 21 point inset (tab bar passport,
/// "Geometry and look"). Measured on the iOS 27.2 simulator: the sidebar on the
/// 11 inch iPad Pro, which a 1210 point wide landscape puts beside the content;
/// the automatic policy stands it beside from 1024 points wide in landscape
/// (tab sidebar passport, "Landscape"; iPad window passport, "Tab sidebar in a
/// window"). Fitted to iOS 27.2 simulator frames: the spring of the content's
/// way out of the sidebar's and back (tab sidebar passport, "A split view in
/// each tab"). NEAR: the search page's bar stacks its field under
/// the titles, where UIKit puts a search button at the bar's end. Not ported:
/// UIKit's bar of the tabs at the top, left out as it takes the content's first
/// row; where UIKit puts one (834 and 1032 point wide portraits) this scaffold
/// keeps the bottom bar, laid out wide. Measured on the iOS 27.2 simulator: the
/// tabs of iPhone Duo's column, their places and sizes, a page that hides them
/// among them (fold passport, "Tabs of navigation controllers" and "Hidden tab
/// bar and minimize"), and on the iOS 27.3 simulator a prominent tab there, in
/// a circle under the others, and the [bottomAccessory] beside it. NEAR: the
/// [action]'s circle, which stands as a prominent tab's.
/// The sidebar has no Edit mode and its rows no swipes. Not ported in the bar:
/// the four tabs and More that UIKit shows in place of more than five. Not
/// measured: the dimming, the press of a row, whether UIKit's tab sidebar
/// resizes, and what UIKit draws where its sidebar's glass meets the window's
/// edges. That the sidebar slides, where UIKit turns its bar of tabs into it,
/// its edge, its rail and their numbers, the flush and floating panels, their
/// margin and the sidebar's button alone are this package's own.
///
/// See also:
///
///  * [GlassTabBar], the bar at the bottom.
///  * [GlassTabs], the tabs as a widget in the scaffold sees them.
///  * [GlassFloatingTabBar], a floating bar over pages an app keeps.
///  * [GlassTabSidebar], the sidebar as a block of its own.
///  * [GlassSplitView], two columns without tabs.
class const GlassTabScaffold({
  /// The tabs, of which two to five stand in a bar: the sidebar alone shows
  /// those with [GlassTab.sidebarOnly].
  required final List<GlassTab> tabs,

  /// The selected tab and the pages on each tab, or null for the
  /// scaffold's own.
  final GlassTabController? controller,

  /// Restores the selected tab of the scaffold's own [controller] under this
  /// id, as a `CupertinoTabScaffold` restores its own, and the state each
  /// tab's root page keeps, by the tab's id, so a reorder of the tabs keeps
  /// it. Null restores nothing.
  ///
  /// The pages pushed on a tab do not come back by themselves: an app that
  /// restores them keeps their list and gives it as [GlassTab.pages].
  ///
  /// A scaffold given a controller is restored by its owner, from the
  /// controller's `selectedTab` and `layoutState`.
  final String? restorationId,

  /// The bar's search tab, or null for a bar without one; a scaffold has a
  /// search or an [action], not both.
  ///
  /// Its field is the search field of the bar's search tab and of the page's
  /// search: the scaffold shows it in one place at a time, in the bar of the
  /// search page beside a tab sidebar, else where the search tab stands.
  ///
  /// Under iPhone Duo's column of tabs the search tab is a circle, whose tap
  /// opens the search page with the field over the keyboard and a close button
  /// after it. On the cover the close button brings back the tab the search was
  /// opened from; on the inner display the page stays with the field at the
  /// bottom beside the column, and a tap on another tab leaves it.
  ///
  /// Measured on the iOS 27.3 simulator, on both displays. NEAR: that content
  /// at the page's bottom clears the resting field, and that the
  /// [bottomAccessory] stands over it, as over a tab bar's.
  final GlassTabBarSearch? search,

  /// Builds the page of the search tab, shown while the search is open.
  ///
  /// The search tab holds the search field. Beside a tab sidebar the page's
  /// [GlassNavigationBar] has one on [search]'s controller under its title when
  /// it has none of its own ([GlassNavigationBar.searchField]).
  ///
  /// The page stands in no tab, so it has no [GlassTabStack]: a result pushed
  /// with [Navigator.push] covers the tabs, and Back returns to the results
  /// as they were scrolled.
  final WidgetBuilder? searchBuilder,

  /// The content of the glass accessory above the bar
  /// ([GlassTabBar.bottomAccessory]), or null.
  final Widget? bottomAccessory,

  /// Customizes the chrome and surface of [bottomAccessory] above the bar and
  /// beside iPhone Duo's column of bars, or null for the default glass capsule
  /// ([GlassTabBar.accessoryBuilder]).
  ///
  /// Beside a tab sidebar, where the accessory is as wide as its content, it
  /// keeps the capsule, on the background of [tabBarStyle].
  final GlassTabBarAccessoryBuilder? accessoryBuilder,

  /// The action of a glass circle beside the bar, and of a row of the
  /// sidebar ([GlassTabBarAction]), or null.
  final GlassTabBarAction? action,

  /// What stands above the rows of the tab sidebar, such as the app's
  /// name ([GlassTabSidebar.header]), or null.
  final Widget? sidebarHeader,

  /// What fills the band at the top of the tab sidebar, under its button,
  /// such as an app's area that drags its window
  /// ([GlassTabSidebar.topBackground]), or null.
  final Widget? sidebarTopBackground,

  /// The icon of the button that shows and hides the tab sidebar
  /// ([GlassTabSidebar.toggleIcon]), or null for the system's sidebar symbol.
  ///
  /// The button that shows a list tab's column has an icon of its own.
  final Widget? sidebarToggleIcon,

  /// What stands at the bottom of the tab sidebar, such as the account
  /// ([GlassTabSidebar.footer]), or null.
  final Widget? sidebarFooter,

  /// Draws the rows of the tab sidebar an app's own way
  /// ([GlassTabSidebar.rowBuilder]), or null for [GlassTabSidebarRow]s.
  final GlassTabSidebarRowBuilder? sidebarRowBuilder,

  /// The look of the tab sidebar's rows ([GlassTabSidebar.style]), over the
  /// theme's [GlassTabSidebarStyle].
  final GlassTabSidebarStyle? sidebarStyle,

  /// When the bar minimizes as the content under it scrolls
  /// ([GlassTabBar.minimizeBehavior]); tabs in iPhone Duo's column never do.
  final GlassTabBarMinimizeBehavior minimizeBehavior =
      GlassTabBarMinimizeBehavior.never,

  /// The bar's look, over the theme's and the bar's defaults.
  final GlassTabBarStyle? tabBarStyle,

  /// What accessibility reads for the bar as a whole.
  final String? tabBarSemanticLabel,

  /// Where the bar writes its states, or null for its own
  /// ([GlassTabBar.statesController]).
  final WidgetStatesController? tabBarStatesController,

  /// The bar's focus node, or null for its own ([GlassTabBar.focusNode]).
  ///
  /// The scaffold takes no autofocus for its bar: the page of the tab shown
  /// takes the focus as its route comes in. An app gives the bar the focus
  /// through this node.
  final FocusNode? tabBarFocusNode,

  /// The background behind the tabs; the background of
  /// [GlassTheme.colorsOf], systemBackground, by default.
  final Color? backgroundColor,

  /// Whether a hand resizes the tab sidebar and a list tab's column by
  /// their edges: the sidebar folds into a rail of icons past its minimum
  /// and hides past the rail as the layout allows
  /// ([GlassTabController.sidebarWidth],
  /// [GlassTabController.showsSidebarAsRail]), the column hides past its
  /// minimum where its button shows
  /// ([GlassTabController.splitOf]).
  final bool resizable = true,

  /// Decides where the tabs stand and how a list tab shows its list for
  /// the environment and the scaffold's size.
  final GlassTabLayoutPolicy layout = const GlassTabLayoutPolicy.automatic(),

  /// Builds an app's own bar, sidebar or both around the tabs, `child`, where
  /// the [layout] leaves the scaffold's out ([GlassTabLayout.none]); null
  /// leaves the tabs alone there, and any other layout does not call it.
  ///
  /// It places `child` once. Every tab keeps its state and its pages as the
  /// layout moves between this and the scaffold's own bar and sidebar.
  /// [GlassTabs.of] gives what it builds the tabs, the selected one and the
  /// controller, whose `showsSidebar`, `sidebarWidth` and `collapsedGroups` a
  /// sidebar of the app's can go by. The [search]'s page has its field in its
  /// navigation bar, as beside a tab sidebar; the [action] and the
  /// [bottomAccessory] are the app's to draw.
  ///
  /// What stands around the tabs tells them so: a [GlassPane] gives a column
  /// of the window its safe area and its window buttons, and a
  /// [GlassFloatingTabBar] floats a bar whose height the pages clear.
  ///
  /// ```dart
  /// GlassTabScaffold(
  ///   layout: GlassTabLayoutPolicy.custom(
  ///     (environment, size) => size.width < 668
  ///         ? const GlassTabLayout.bottom()
  ///         : const GlassTabLayout.none(),
  ///   ),
  ///   chromeBuilder: (context, child) => Row(
  ///     children: [
  ///       const SizedBox(
  ///         width: 240,
  ///         child: GlassPane(right: false, child: AlbumsPanel()),
  ///       ),
  ///       Expanded(child: GlassPane(left: false, child: child)),
  ///     ],
  ///   ),
  ///   tabs: tabs,
  /// )
  /// ```
  final Widget Function(BuildContext context, Widget child)? chromeBuilder,

  /// The keys the scaffold binds while the focus is in it, or null for the
  /// platform's ([GlassToggleSidebarIntent.defaultShortcutsFor]
  /// `defaultTargetPlatform`): control-command-S to
  /// [GlassToggleSidebarIntent] on iOS and macOS, none elsewhere.
  ///
  /// A desktop app adds [GlassSelectTabIntent.numberShortcutsFor]; an empty map
  /// binds none.
  final Map<ShortcutActivator, Intent>? shortcuts,
  super.key,
}) extends StatefulWidget {
  /// Creates an app of [tabs].
  this
    : assert(
        search == null || action == null,
        'A GlassTabScaffold has a search or an action, not both: each is '
        'the circle beside the tabs.',
      );

  /// The layout the nearest [GlassTabScaffold] chose for its size, as its
  /// [layout] resolved it, or null outside a scaffold: where the tabs stand
  /// and how a list tab shows its list, for a page that lays itself out
  /// by the same answer.
  static GlassTabLayout? maybeLayoutOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_LayoutScope>()?.layout;

  @override
  State<GlassTabScaffold> createState() => _GlassTabScaffoldState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(IterableProperty<GlassTab>('tabs', tabs))
      ..add(
        DiagnosticsProperty<GlassTabController>(
          'controller',
          controller,
          defaultValue: null,
        ),
      )
      ..add(StringProperty('restorationId', restorationId, defaultValue: null))
      ..add(
        DiagnosticsProperty<GlassTabBarSearch>(
          'search',
          search,
          defaultValue: null,
        ),
      )
      ..add(
        ObjectFlagProperty<WidgetBuilder>.has('searchBuilder', searchBuilder),
      )
      ..add(
        ObjectFlagProperty<GlassTabBarAccessoryBuilder>.has(
          'accessoryBuilder',
          accessoryBuilder,
        ),
      )
      ..add(ObjectFlagProperty.has('chromeBuilder', chromeBuilder))
      ..add(
        DiagnosticsProperty<GlassTabBarAction>(
          'action',
          action,
          defaultValue: null,
        ),
      )
      ..add(
        ObjectFlagProperty<GlassTabSidebarRowBuilder>.has(
          'sidebarRowBuilder',
          sidebarRowBuilder,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassTabSidebarStyle>(
          'sidebarStyle',
          sidebarStyle,
          defaultValue: null,
        ),
      )
      ..add(
        EnumProperty<GlassTabBarMinimizeBehavior>(
          'minimizeBehavior',
          minimizeBehavior,
          defaultValue: GlassTabBarMinimizeBehavior.never,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassTabBarStyle>(
          'tabBarStyle',
          tabBarStyle,
          defaultValue: null,
        ),
      )
      ..add(
        StringProperty(
          'tabBarSemanticLabel',
          tabBarSemanticLabel,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<WidgetStatesController>(
          'tabBarStatesController',
          tabBarStatesController,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<FocusNode>(
          'tabBarFocusNode',
          tabBarFocusNode,
          defaultValue: null,
        ),
      )
      ..add(
        ColorProperty('backgroundColor', backgroundColor, defaultValue: null),
      )
      ..add(
        DiagnosticsProperty<bool>('resizable', resizable, defaultValue: true),
      )
      ..add(
        DiagnosticsProperty<GlassTabLayoutPolicy>(
          'layout',
          layout,
          defaultValue: const GlassTabLayoutPolicy.automatic(),
        ),
      )
      ..add(
        DiagnosticsProperty<Map<ShortcutActivator, Intent>>(
          'shortcuts',
          shortcuts,
          defaultValue: null,
        ),
      );
  }
}

class const _LayoutScope({
  required final GlassTabLayout layout,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_LayoutScope oldWidget) => layout != oldWidget.layout;
}

// What the scaffold's own chrome on a regular width (its glass and the
// sidebar button) draws with when the app sets nothing: the tab bar's
// unselected glyph color and no tint.
const _barDefaults = GlassTabBarStyle(
  foregroundColor: WidgetStatePropertyAll(TabBarLook.unselected),
);

// An app's chrome around the tabs, in which it finds them and its shortcuts.
class const _OwnChrome({
  required final Widget Function(BuildContext context, Widget child)? builder,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => builder?.call(context, child) ?? child;
}

/// Gives the bars of [child] what the bar around the scaffold supplements,
/// and the back button of the page the scaffold is pushed as, unless a
/// container on that page gives the way back of it already. What is presented
/// over the page, a sheet or a cover, has no page to go back to.
///
/// It alone depends on the route: whatever is pushed over the scaffold
/// changes the route's status, which builds this again and not the tabs.
class const _RouteBack({
  required final VoidCallback onLeave,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final place = GlassBarPlace.inPageOf(context);
    final (:trailing, :beforeBack, :back, :places) = GlassBarSupplement.giftsOf(
      context,
      place: place,
    );
    final route = ModalRoute.of(context);
    final pushed = switch (route) {
      PageRoute<Object?>(
        fullscreenDialog: false,
        impliesAppBarDismissal: true,
      ) =>
        !identical(back?.value.from?.route, route),
      _ => false,
    };
    return GlassBarSupplement(
      trailing: pushed ? null : trailing,
      beforeBack: beforeBack,
      back: pushed
          ? GlassBarGift(
              GlassWayBack(onLeave, from: GlassPageBarLink.maybeOf(context)),
            ).at(place)
          : back,
      places: places,
      child: child,
    );
  }
}

/// The widget a tab holds in its inset, and what it was made of.
typedef _TabContents = ({
  GlassSplitViewMode list,
  GlassWidthRange listWidth,
  List<GlassPage<Object?>> pages,
  Widget child,
});

// What the scaffold has of a tab, or of its search, from the first time it is
// shown until its tab goes.
class _HeldTab(
  String name,

  /// Called when what is in it takes the focus while it is hidden.
  VoidCallback onTakenHidden,
) {
  final _TabFocus focus = _TabFocus('GlassTabScaffold $name', onTakenHidden);
  final GlobalKey rootKey = GlobalKey(debugLabel: name);
  final GlobalKey<NavigatorState> stackKey = GlobalKey(
    debugLabel: '$name stack',
  );

  /// Whether it was ever shown, and so is built.
  bool built = false;

  /// The root page, or the search's page, as the scaffold's widget builds it:
  /// the scaffold shows another tab or lays itself out anew around the same
  /// widgets, so their pages are not built again.
  Widget? page;

  /// What it holds in its inset, its stack of pages or its split view, and
  /// what that was made of besides the scaffold's widget: a change of tab
  /// builds none of them again, neither those it shows and hides nor the
  /// others.
  _TabContents? contents;

  /// The scaffold's widget is another one.
  void renew() {
    page = null;
    contents = null;
  }
}

class _GlassTabScaffoldState()
    extends State<GlassTabScaffold>
    with RestorationMixin<GlassTabScaffold> {
  GlassTabController? _own;
  final _restoredTab = RestorableStringN(null);
  bool _restoresTab = false;

  @override
  String? get restorationId => widget.restorationId;

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    if (widget.controller != null) return;
    registerForRestoration(_restoredTab, 'selectedTab');
    _restoresTab = true;
    if (_restoredTab.value case final tab?
        when tab != _controller.selectedTab) {
      _controller.selectedTab = tab;
    }
  }

  late List<String> _ids;
  // What each tab holds, by its id.
  final _held = <String, _HeldTab>{};
  late final _heldSearch = _HeldTab('search', _focusTakenHidden);
  final _results = _ResultsFocus();
  // How deep the page of each route stands.
  final _placed = RoutePlaces<int>();
  // The keyed pages a navigator shows for a keyless page the controller
  // holds, one for each time the page stands in its stack, so that each page
  // pushed is a route of its own, as each push is.
  final _identified = Expando<List<GlassPage<Object?>>>();
  final _content = GlobalKey(debugLabel: 'GlassTabScaffold tabs');
  bool? _beside;
  bool _searching = false;
  (int, bool)? _shown;
  VoidCallback? _toggle;
  late final _toggleAction = CallbackAction<GlassToggleSidebarIntent>(
    onInvoke: (_) {
      _toggle?.call();
      return null;
    },
  );
  late final _selectAction = _SelectTab(this);

  GlassTabController get _controller =>
      widget.controller ??
      (_own ??= GlassTabController(initialTab: widget.tabs.firstOrNull?.id));

  @override
  void initState() {
    super.initState();
    _ids = _identitiesOf(widget.tabs);
    _controller
      ..addListener(_changed)
      .._remembersSidebar = widget.layout.remembersSidebar
      .._appOwned = _appOwnedOf(widget.tabs);
    widget.search?.controller.addListener(_searchChanged);
    _searching = widget.search?.controller.isOpen ?? false;
  }

  @override
  void didUpdateWidget(GlassTabScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    for (final held in _allHeld) {
      held.renew();
    }
    final oldController = oldWidget.controller ?? _own;
    if (!identical(oldController, _controller)) {
      oldController?.removeListener(_changed);
      _controller.addListener(_changed);
    }
    if (widget.controller != null && _own != null) {
      _own!.dispose();
      _own = null;
    }
    final old = oldWidget.search?.controller;
    final search = widget.search?.controller;
    if (!identical(old, search)) {
      old?.removeListener(_searchChanged);
      search?.addListener(_searchChanged);
      _searching = search?.isOpen ?? false;
    }
    _controller
      .._remembersSidebar = widget.layout.remembersSidebar
      .._appOwned = _appOwnedOf(widget.tabs);
    final ids = _identitiesOf(widget.tabs);
    if (!listEquals(ids, _ids)) _retab(ids);
  }

  // Lets go of what the tabs that went held, here and in the controller.
  void _retab(List<String> ids) {
    final live = ids.toSet();
    _controller._drop(_ids.where((id) => !live.contains(id)));
    _ids = ids;
    final gone = [
      for (final id in _held.keys.where((id) => !live.contains(id)).toList())
        _held.remove(id)!,
    ];
    if (gone.isNotEmpty) {
      // After the frame: the scopes of the tabs that went are held by their
      // focus scopes until these unmount in it.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final held in gone) {
          held.focus.dispose();
        }
      });
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_changed);
    _own?.dispose();
    _restoredTab.dispose();
    widget.search?.controller.removeListener(_searchChanged);
    for (final held in _allHeld) {
      held.focus.dispose();
    }
    _results.dispose();
    super.dispose();
  }

  void _changed() {
    if (widget.controller == null && _restoresTab) {
      _restoredTab.value = _controller.selectedTab;
    }
    setState(() {});
  }

  void _leave() => Navigator.maybeOf(context)?.maybePop();

  void _searchChanged() {
    final open = widget.search?.controller.isOpen ?? false;
    if (open == _searching) return;
    setState(() => _searching = open);
  }

  // Selects the tab at [index] as a tap on it does, or reselects it where it
  // is the controller's, or shown for a controller that selects none.
  void _select(int index) {
    final tab = widget.tabs[index];
    final controller = _controller;
    final selected = controller.selectedTab ?? widget.tabs[_selectedIndex()].id;
    if (tab.id != selected) {
      controller.selectedTab = tab.id;
    } else if (tab.onReselected case final reselect?) {
      reselect();
    } else {
      _popToRoot(tab.id);
    }
  }

  // The tabs where the search is one of them, the last: in a sidebar and in
  // iPhone Duo's column.
  List<GlassTabDestination> _listed(BuildContext context) => [
    ...widget.tabs,
    if (widget.search != null)
      GlassTabDestination(
        icon: const GlassSearchIcon(),
        label: Text(GlassLocalizations.of(context).searchLabel),
      ),
  ];

  // Selects the tab at [index] of [_listed] as a tap on it does.
  void _selectListed(int index) {
    final search = widget.search?.controller;
    if (index == widget.tabs.length) {
      search?.openView();
    } else if (search?.isOpen ?? false) {
      _show(widget.tabs[index].id);
    } else {
      _select(index);
    }
  }

  GlassTab? _tabOf(String id) {
    for (final tab in widget.tabs) {
      if (tab.id == id) return tab;
    }
    return null;
  }

  // The pages above the root of the tab [id]: its app's, or the
  // controller's.
  List<GlassPage<Object?>> _pagesOf(String id) =>
      _tabOf(id)?.pages ?? _controller.pagesOf(id);

  void _pushAbove(String id, int depth, GlassPage<Object?> page) {
    assert(
      _tabOf(id)?.pages == null,
      "GlassTabStack.push on the tab '$id', whose app owns its pages: add "
      'the page to the GlassTab.pages of that tab instead.',
    );
    _controller._pushAbove(id, depth, page);
  }

  // Keeps the pages of the tab [id] up to [depth], the root being 0: the
  // controller drops the rest, or the app hears of each, top first.
  void _popTo(String id, int depth) {
    final tab = _tabOf(id);
    if (tab?.pages case final pages?) {
      for (var i = pages.length - 1; i >= depth; i--) {
        tellApp(() => tab!.onDidRemovePage!(pages[i]));
      }
      return;
    }
    final pages = _controller.pagesOf(id);
    if (pages.length > depth) {
      _controller.setPages(id, pages.sublist(0, depth));
    }
  }

  // Takes everything off the tab [id] down to its root: its pages, and the
  // routes the app pushed right on the root by `Navigator.push`, which are in
  // no list of pages. The ones pushed on a page go with that page.
  void _popToRoot(String id) {
    final popped = _popRoutesOnRoot(id);
    _popTo(id, 0);
    if (popped) return;
    // After the frame: the navigator has let the pages above those routes go.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) _popRoutesOnRoot(id);
    }, debugLabel: 'GlassTabScaffold.popToRoot');
  }

  // Pops the routes the app pushed right on the root of the tab [id], unless a
  // page lies above it: whether none does.
  bool _popRoutesOnRoot(String id) {
    final root = _held[id]?.rootKey.currentContext;
    final navigator = root == null ? null : Navigator.maybeOf(root);
    if (navigator == null || navigator.widget.pages.length > 1) return false;
    navigator.popUntil((route) => route.isFirst);
    return true;
  }

  // The pages the navigators of [tab] show above its root: its app's as
  // they are, or the controller's, each keyless one under a key of its own.
  List<GlassPage<Object?>> _navigatorPages(GlassTab tab) {
    if (tab.pages case final pages?) {
      assert(
        pages.toSet().length == pages.length,
        "The pages of the tab '${tab.id}' hold one page twice: give each "
        'place in the stack a page of its own.',
      );
      return pages;
    }
    final repeats = Map<GlassPage<Object?>, int>.identity();
    GlassPage<Object?> identified(GlassPage<Object?> page) {
      final repeat = repeats[page] = (repeats[page] ?? -1) + 1;
      final made = _identified[page] ??= [];
      while (made.length <= repeat) {
        made.add(page.keyed(_PageIdentity(page, made.length)));
      }
      return made[repeat];
    }

    return [
      for (final page in _controller.pagesOf(tab.id))
        if (page.key == null) identified(page) else page,
    ];
  }

  // Gives [tab]'s stack to the child of a page it shows, or showed while its
  // route is on its way out; other pages pass as they are.
  Widget _wrapPage(
    BuildContext context,
    GlassTab tab,
    List<GlassPage<Object?>> shown,
    GlassPage<Object?> page,
    Widget child,
  ) {
    final depth = _placed.of(context, shown, page, (at) => at + 1);
    if (depth == null) return child;
    return _GlassTabStackScope(
      stack: GlassTabStack._(this, tab.id, depth),
      child: child,
    );
  }

  // Shows the tab [id], closing the search over it, without the reselect of
  // a tap on the tab selected.
  void _show(String id) {
    final search = widget.search?.controller;
    if (search?.isOpen ?? false) search!.closeView();
    _controller.selectedTab = id;
  }

  // The tab [intent] names, or null where the scaffold has none.
  GlassTab? _tabFor(GlassSelectTabIntent intent) {
    final tabs = widget.tabs;
    if (intent.position case final at?) {
      return at >= 0 && at < tabs.length ? tabs[at] : null;
    }
    for (final tab in tabs) {
      if (tab.id == intent.tab) return tab;
    }
    return null;
  }

  // The position of the tab shown: the controller's, else the first that
  // can be selected; -1 without tabs.
  int _selectedIndex() {
    final tabs = widget.tabs;
    final selected = _controller.selectedTab;
    final at = tabs.indexWhere((tab) => tab.id == selected);
    if (at >= 0 || tabs.isEmpty) return at;
    return math.max(tabs.indexWhere((tab) => tab.enabled), 0);
  }

  _TabFocus? _focusOfShown() => switch (_shown) {
    null => null,
    (_, true) => _heldSearch.focus,
    (final index, _) => index < 0 ? null : _heldOf(_ids[index]).focus,
  };

  // Moves the focus left in a tab or the search no longer shown to the tab
  // shown, as CupertinoTabScaffold does, so the keys reach the tab on
  // screen: also the one the field of a search let go of as it closed, which
  // is on the page around the tabs. The search keeps the focus its field takes.
  void _focusShown() {
    if (!mounted) return;
    // Not a field that went with its search in this frame, nor what went with
    // its tab, but what that left the focus to.
    final manager = FocusManager.instance..applyFocusChangesIfNeeded();
    final focus = manager.primaryFocus;
    final shown = _focusOfShown();
    if (shown == null) return;
    final hidden = [
      for (final held in _allHeld)
        if (!identical(held.focus, shown)) held.focus,
    ];
    if (focus != null &&
        (shown.ancestors.contains(focus) ||
            hidden.any(
              (node) =>
                  identical(focus, node) || focus.ancestors.contains(node),
            ))) {
      shown.take();
    }
    for (final node in hidden) {
      node.turn(shows: false);
    }
  }

  _HeldTab _heldOf(String id) =>
      _held[id] ??= _HeldTab('tab $id', _focusTakenHidden);

  Iterable<_HeldTab> get _allHeld => [..._held.values, _heldSearch];

  // Something in a hidden tab took the focus by itself, as a menu that closes
  // gives it back to where it opened from: it goes on to the tab shown.
  void _focusTakenHidden() {
    if (mounted) _focusOfShown()?.take();
  }

  // Whether the list of the tab at [index] shows beside its pages in
  // [layout] until a hand or code shows or hides it: always without its
  // button.
  bool _listByDefault(int index, GlassTabLayout layout) => glassSplitShown(
    layout.list,
    showsPrimary: null,
    showsSidebarButton: widget.tabs[index].showsListButton,
  ).$2;

  // Whether the tab at [index] stands its list beside its pages in
  // [layout] rather than in one stack.
  bool _split(int index, GlassTabLayout layout) =>
      layout.list != GlassSplitViewMode.stacked &&
      widget.tabs[index].detailPlaceholderBuilder != null;

  // What the sidebar button of the list column of the tab at [index] does
  // in [layout], or null where the tab shows no column with a button.
  VoidCallback? _listToggle(int index, GlassTabLayout layout) {
    if (!_split(index, layout) || !widget.tabs[index].showsListButton) {
      return null;
    }
    final split = _controller.splitOf(_ids[index]);
    return () => split.isShowing(GlassSplitViewColumn.primary)
        ? split.hide(GlassSplitViewColumn.primary)
        : split.show(GlassSplitViewColumn.primary);
  }

  // [child] with the intents the scaffold handles: [toggle] for
  // [GlassToggleSidebarIntent] where something can toggle, and the tabs.
  Widget _keys({required VoidCallback? toggle, required Widget child}) {
    _toggle = toggle;
    return InputCommands(
      shortcuts:
          widget.shortcuts ??
          GlassToggleSidebarIntent.defaultShortcutsFor(defaultTargetPlatform),
      actions: {
        if (toggle != null) GlassToggleSidebarIntent: _toggleAction,
        GlassSelectTabIntent: _selectAction,
      },
      child: child,
    );
  }

  // [child], what [held] holds, in the stack of the tabs: where it is not
  // [shown] it stays as it is, out of sight, and takes no part in anything.
  Widget _keptTab(
    _HeldTab held, {
    required Key key,
    required bool shown,
    required Widget child,
  }) => Offstage(
    key: key,
    offstage: !shown,
    child: TickerMode(
      enabled: shown,
      child: UnseenScrolls(
        child: GlassTabShown(
          shown: shown,
          child: GlassHiddenSubtree(
            hidden: !shown,
            child: FocusScope(
              node: held.focus,
              child: UnseenInsets(child: child),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _contents(
    int index, {
    required GlassTabLayout layout,
  }) {
    final id = _ids[index];
    final pages = _navigatorPages(widget.tabs[index]);
    final held = _heldOf(id);
    final kept = held.contents;
    final contents =
        kept != null &&
            kept.list == layout.list &&
            kept.listWidth == layout.listWidth &&
            listEquals(kept.pages, pages)
        ? kept
        : held.contents = (
            list: layout.list,
            listWidth: layout.listWidth,
            // A copy: the app may change its own list.
            pages: [...pages],
            child: _contentsOf(index, pages, layout: layout),
          );
    return contents.child;
  }

  Widget _contentsOf(
    int index,
    List<GlassPage<Object?>> entries, {
    required GlassTabLayout layout,
  }) {
    final tab = widget.tabs[index];
    final id = _ids[index];
    final controller = _controller;
    final held = _heldOf(id);
    final root = held.page ??= GlassMovableSubtree(
      key: held.rootKey,
      child: _GlassTabStackScope(
        stack: GlassTabStack._(this, id, 0),
        child: Builder(builder: tab.builder),
      ),
    );
    void removed(Page<Object?> page) {
      // The navigator lacks the page now, and hears of the same pages again
      // where the app puts it back before a frame.
      held.contents = null;
      if (tab.onDidRemovePage case final heard?) {
        // In the middle of the stack's pop, which would leave the navigator
        // locked if an app's error broke it off.
        tellApp(() => heard(page as GlassPage<Object?>));
        // The controller's pages may have changed since the navigator heard of
        // them.
      } else if (_navigatorPages(tab).indexOf(page as GlassPage<Object?>)
          case final at when at >= 0) {
        controller.setPages(id, [...controller.pagesOf(id)]..removeAt(at));
      }
    }

    Widget wrapped(Widget child) => GlassPageWrap(
      wrap: (context, page, child) =>
          _wrapPage(context, tab, entries, page, child),
      child: child,
    );

    final placeholder = tab.detailPlaceholderBuilder;
    if (placeholder == null) {
      return _Beside(
        child: wrapped(
          GlassNestedNavigator(
            navigator: held.stackKey,
            restorationScopeId: 'tab:$id',
            pages: [
              GlassPage<void>(
                key: _rootKey,
                restorationId: 'root',
                child: root,
              ),
              ...entries,
            ],
            onDidRemovePage: removed,
          ),
        ),
      );
    }
    return wrapped(
      _TabInset(
        builder: (inset, detail) => GlassSplitView(
          controller: controller.splitOf(id),
          mode: layout.list,
          primaryWidth: layout.listWidth,
          leadingInset: inset,
          resizable: widget.resizable,
          shortcuts: const {},
          showsSidebarButton: tab.showsListButton,
          restorationScopeId: 'tab:$id',
          primary: root,
          secondary: detail!,
          secondaryPages: entries,
          onDidRemoveSecondaryPage: removed,
        ),
        child: GlassPageScaffold(
          navigationBar: const GlassNavigationBar(),
          child: Builder(builder: placeholder),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.tabs.length;
    final selected = _selectedIndex();
    final searchBuilder = widget.searchBuilder;
    final searching = _searching && searchBuilder != null;
    if (selected >= 0 && !searching) _heldOf(_ids[selected]).built = true;
    if (searching) _heldSearch.built = true;
    final shown = (selected, searching);
    if (shown != _shown) {
      final first = _shown == null;
      _shown = shown;
      _focusOfShown()?.turn(shows: true);
      if (!first) {
        // After the frame: a tab built in this frame attaches its focus
        // scope in it, and where the focus lies draws nothing.
        WidgetsBinding.instance.addPostFrameCallback((_) => _focusShown());
      }
    }
    final background = GlassDynamicColor.resolve(
      widget.backgroundColor ?? GlassTheme.colorsOf(context).background,
      context,
    );
    assert(
      widget.search?.field is! GlassSearchField ||
          identical(
            (widget.search!.field! as GlassSearchField).controller,
            widget.search!.controller,
          ),
      "The GlassSearchField of a tab scaffold's search has another "
      'controller than the search: give both the same '
      'GlassSearchController.',
    );
    GlassTabBar bar({
      required List<GlassTabDestination> tabs,
      required int selected,
      required ValueChanged<int> onSelected,
      required GlassTabBarTrailing? trailing,
    }) => GlassTabBar(
      destinations: tabs,
      selectedIndex: selected < 0 ? null : selected,
      onDestinationSelected: onSelected,
      style: widget.tabBarStyle,
      statesController: widget.tabBarStatesController,
      focusNode: widget.tabBarFocusNode,
      semanticLabel: widget.tabBarSemanticLabel,
      minimizeBehavior: widget.minimizeBehavior,
      bottomAccessory: widget.bottomAccessory,
      accessoryBuilder: widget.accessoryBuilder,
      trailing: trailing,
    );
    Widget tabs({
      required GlassTabLayout layout,
      required bool pageSearch,
    }) => _RouteBack(
      onLeave: _leave,
      // The tabs move between the layouts, whose nodes around them differ.
      child: GlassMovableSubtree(
        key: _content,
        child: UnmanagedRestorationScope(
          bucket: bucket,
          child: Stack(
            fit: StackFit.expand,
            children: [
              for (var i = 0; i < count; i++)
                if (_held[_ids[i]] case final held? when held.built)
                  _keptTab(
                    held,
                    key: _TabKey(_ids[i]),
                    shown: !searching && i == selected,
                    child: _contents(i, layout: layout),
                  ),
              if (_heldSearch.built && searchBuilder != null)
                _keptTab(
                  _heldSearch,
                  key: const ValueKey('search'),
                  shown: searching,
                  child: _Beside(
                    child: GlassSearchSupplement(
                      field: switch (widget.search) {
                        final search? when pageSearch =>
                          search.field ??
                              GlassSearchField(controller: search.controller),
                        _ => null,
                      },
                      child: Focus.withExternalFocusNode(
                        focusNode: _results,
                        includeSemantics: false,
                        child: _heldSearch.page ??= Builder(
                          builder: searchBuilder,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    final scaffold = GlassGround(
      color: background,
      child: RepaintBoundary(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            final column = BarRoom.columnOf(
              context,
              tabs: 0,
              box: GlassBarColumnScope.maybeOf(context)?.box,
            );
            final layout = switch (widget.layout.resolve(
              GlassEnvironment.of(context),
              size,
            )) {
              GlassTabLayout(
                placement: GlassTabPlacement.column,
                :final list,
                :final listWidth,
              )
                  when column == null =>
                GlassTabLayout.bottom(list: list, listWidth: listWidth),
              final layout => layout,
            };
            final list = searching || selected < 0
                ? null
                : _listToggle(selected, layout);
            return _LayoutScope(
              layout: layout,
              child: switch (layout.placement) {
                GlassTabPlacement.bottom => _keys(
                  toggle: list,
                  child: GlassFloatingTabBar(
                    tabBar: bar(
                      tabs: widget.tabs,
                      selected: selected,
                      onSelected: _select,
                      trailing: widget.search ?? widget.action,
                    ),
                    backgroundColor: background,
                    child: tabs(layout: layout, pageSearch: false),
                  ),
                ),
                GlassTabPlacement.column => _keys(
                  toggle: list,
                  child: _ColumnChrome(
                    bar: bar(
                      tabs: widget.tabs,
                      selected: selected,
                      onSelected: _selectListed,
                      trailing: widget.search ?? widget.action,
                    ),
                    column: column!,
                    background: background,
                    child: tabs(layout: layout, pageSearch: false),
                  ),
                ),
                GlassTabPlacement.sidebar => _regular(
                  size: size,
                  layout: layout,
                  selected: selected,
                  searching: searching,
                  background: background,
                  listToggle: list,
                  tabs: tabs,
                ),
                GlassTabPlacement.none => _keys(
                  toggle: list,
                  child: _OwnChrome(
                    builder: widget.chromeBuilder,
                    child: tabs(layout: layout, pageSearch: true),
                  ),
                ),
              },
            );
          },
        ),
      ),
    );
    return _GlassTabsScope(
      tabs: GlassTabs._(
        this,
        List.unmodifiable(widget.tabs),
        searching || selected < 0 ? null : widget.tabs[selected],
      ),
      child: GlassSearchScope(
        controller: widget.search?.controller,
        child: scaffold,
      ),
    );
  }

  Widget _regular({
    required Size size,
    required GlassTabLayout layout,
    required int selected,
    required bool searching,
    required Color background,
    required VoidCallback? listToggle,
    required Widget Function({
      required GlassTabLayout layout,
      required bool pageSearch,
    })
    tabs,
  }) {
    final controller = _controller;
    final beside = layout.sidebarBeside;
    if (_beside != null &&
        _beside != beside &&
        !widget.layout.remembersSidebar) {
      controller._forgetSidebar();
    }
    _beside = beside;
    final panel = layout.sidebarPanel;
    final margin =
        panel == GlassTabSidebarPanel.floating ||
            (panel == GlassTabSidebarPanel.flush && !beside)
        ? layout.sidebarMargin
        : 0.0;
    final range = layout.sidebarWidth;
    final band = GlassInsets.verticalBandOf(context);
    final widest = math.max(
      range.min,
      math.min(
        range.max,
        size.width - layout.minContentWidth - 2 * margin,
      ),
    );
    final maxWidth = band == null
        ? widest
        : math.min(
            widest,
            (Directionality.of(context) == TextDirection.ltr
                    ? band.left
                    : size.width - band.right) -
                2 * margin,
          );
    final minWidth = math.min(range.min, maxWidth);
    _Side sideNow() {
      final rail = layout.sidebarFolds && controller.showsSidebarAsRail;
      return (
        shown:
            !layout.sidebarHides ||
            (controller.showsSidebar ?? (beside || rail)),
        rail: rail,
        width: (controller.sidebarWidth ?? range.preferredIn(size.width)).clamp(
          minWidth,
          maxWidth,
        ),
      );
    }

    final side = sideNow();
    final (:shown, :rail, width: _) = side;
    final count = widget.tabs.length;
    final quiet =
        !searching &&
        selected >= 0 &&
        _split(selected, layout) &&
        (controller.splitOf(_ids[selected]).showsPrimary ??
            _listByDefault(selected, layout));
    final strings = GlassLocalizations.of(context);
    final sideToggle = layout.sidebarHides
        ? (
            onPressed: () => controller.showsSidebar = false,
            semanticLabel: strings.hideSidebarLabel,
          )
        : layout.sidebarFolds
        ? (
            onPressed: () => controller._showSidebar(rail: !rail),
            semanticLabel: rail
                ? strings.showSidebarLabel
                : strings.hideSidebarLabel,
          )
        : null;
    return _keys(
      toggle:
          listToggle ??
          (shown
              ? sideToggle?.onPressed
              : () => controller.showsSidebar = true),
      child: _RegularChrome(
        size: size,
        items: _listed(context),
        selected: searching ? count : (selected < 0 ? null : selected),
        onSelected: _selectListed,
        beside: beside,
        side: side,
        onSidebar: (value) => controller.showsSidebar = value,
        onRail: (value) => controller._showSidebar(rail: value),
        toggle: sideToggle,
        minSidebarWidth: minWidth,
        maxSidebarWidth: maxWidth,
        railWidth: layout.railWidth,
        sideNow: sideNow,
        hides: layout.sidebarHides,
        folds: layout.sidebarFolds,
        onSidebarWidth: (value) => controller.sidebarWidth = value,
        onSidebarReset: controller._resetSidebar,
        resizable: widget.resizable,
        margin: margin,
        opaque: panel == GlassTabSidebarPanel.flush && beside,
        quiet: quiet,
        look: GlassTheme.resolveStyle(
          context,
          widget.tabBarStyle,
          _barDefaults,
        ),
        semanticLabel: widget.tabBarSemanticLabel,
        accessory: widget.bottomAccessory,
        action: widget.action,
        header: widget.sidebarHeader,
        footer: widget.sidebarFooter,
        topBackground: widget.sidebarTopBackground,
        toggleIcon: widget.sidebarToggleIcon,
        rowBuilder: widget.sidebarRowBuilder,
        collapsedGroups: controller.collapsedGroups,
        onCollapsedGroups: (value) => controller.collapsedGroups = value,
        sidebarStyle: widget.sidebarStyle,
        background: background,
        child: tabs(layout: layout, pageSearch: true),
      ),
    );
  }
}

// The key of a tab's place among the tabs, which no key of the app's tabs
// equals.
class const _TabKey(super.value) extends ValueKey<String>;

List<String> _identitiesOf(List<GlassTab> tabs) {
  final ids = [for (final tab in tabs) tab.id];
  assert(
    debugCheckDistinct(
      ids,
      owner: 'GlassTabScaffold',
      whose: 'tabs',
      called: 'id',
      because:
          'A tab is known by its id, under which its pages are kept and a '
          'GlassTabController selects it.',
    ),
    'the ids of the tabs differ',
  );
  return ids;
}

Set<String> _appOwnedOf(List<GlassTab> tabs) => {
  for (final tab in tabs)
    if (tab.pages != null) tab.id,
};

// The key of a tab's root page in its navigator.
const _rootKey = ValueKey<Object>(#glassTabRoot);

// The key of a keyless page the controller holds, the [repeat]th time it
// stands in its stack (a const page pushed twice is one object), which makes
// it a route of its own.
@immutable
class const _PageIdentity(
  final GlassPage<Object?> page,
  final int repeat,
) extends LocalKey {
  @override
  bool operator ==(Object other) =>
      other is _PageIdentity &&
      identical(other.page, page) &&
      other.repeat == repeat;

  @override
  int get hashCode => Object.hash(identityHashCode(page), repeat);
}
