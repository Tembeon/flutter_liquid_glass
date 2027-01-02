import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/foundation/media.dart';
import 'package:apple_liquid_glass/src/foundation/row_actions.dart';
import 'package:apple_liquid_glass/src/foundation/traits.dart';
import 'package:apple_liquid_glass/src/foundation/typography.dart';
import 'package:apple_liquid_glass/src/motion_laws/row_scroll_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/row_search_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/search_motion.dart';
import 'package:apple_liquid_glass/src/raw/scroll_from_top.dart';
import 'package:apple_liquid_glass/src/surfaces/highlight.dart';
import 'package:apple_liquid_glass/src/widgets/controls/search_field.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_background.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_entry.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_navigators.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_parts.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_room.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome_content_scroll.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome_page_scaffold.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/lifted_room.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/navigation_bar_row_search.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/navigation_bar_search.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/navigation_bar_style.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/navigation_bar_supplements.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/search_host.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_anchor.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show MouseTrackerAnnotation;
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/motion/widgets.dart' show MotionNamespace;

part 'package:apple_liquid_glass/src/widgets/navigation/navigation_bar_title.dart';

/// Where a [GlassNavigationBar] has its [GlassNavigationBar.searchField].
///
/// UIKit: `UINavigationItem.SearchBarPlacement`. SwiftUI:
/// `SearchFieldPlacement.NavigationBarDrawerDisplayMode`. Flutter: none.
enum GlassNavigationSearchPlacement() {
  /// Under the titles, and in the row beside iPhone Duo's column of bars on
  /// the inner display.
  automatic,

  /// Under the titles everywhere.
  stacked,
}

/// An iOS 27 navigation bar: a title and glass capsules of buttons at the
/// top of a page, with an optional large title.
///
/// UIKit: `UINavigationBar` with a `UINavigationItem`. SwiftUI: the bar of
/// a `NavigationStack`. Flutter: `CupertinoNavigationBar`,
/// `CupertinoSliverNavigationBar`.
///
/// Pass a [title] or a [largeTitle], and bar items such as `GlassBarItem`
/// in [leading] and [trailing]; icons side by side share a capsule. A page
/// pushed as a `GlassPageRoute` gets a back button by itself. Put the bar
/// in a [GlassPageScaffold] as its `navigationBar`: the large title and the
/// scroll edge effect follow the page's scroll view. [searchField] stacks a
/// [GlassSearchField] under the titles.
///
/// ```dart
/// GlassPageScaffold(
///   navigationBar: GlassNavigationBar(
///     largeTitle: const Text('Inbox'),
///     trailing: [
///       GlassBarItem(
///         icon: const Icon(CupertinoIcons.square_pencil),
///         onPressed: () => debugPrint('compose'),
///       ),
///     ],
///   ),
///   child: ListView(children: const [Text('No mail')]),
/// )
/// ```
///
/// The capsules are `GlassSurface`s in one `GlassGroup`. The liquid
/// renderer draws them as liquid glass in one shared layer, so capsules
/// that come close flow together; the fake renderer does the same with
/// blurred and lit glass; the flat renderer, which also draws when no
/// `GlassScope` is above, draws each as a translucent fill with a hairline
/// rim and a soft shadow. The bar puts no glass behind its titles: the
/// page's scroll edge effect separates the content there.
///
/// The bar is a row 54 points tall under the status bar: [leading] and
/// [trailing] capsules 16 points in from the sides, centered 22 points
/// below the status bar, and [title] centered on the bar when it fits
/// between them, else from the leading side, truncated. The window sets
/// the row ([heightOf], [sideInsetOf]): 20 points in from the sides in a
/// window at least 414 points wide; on an iPad, regular across, the same row
/// with its capsules 10 points in, in each column of a split view; on
/// iPhone Duo a row 58 points tall of 48 point capsules 20 points in, its
/// sheets and split columns included, whose title stands at the leading side in
/// a box compact across. With a [largeTitle] the bar is 52 points taller, and
/// up to 73 where the text size setting makes the title 60 points instead of
/// 34: the large title sits under the row and scrolls away with the content of
/// the page's scroll view, after which the inline title rises in, 0.45 s in and
/// 0.7 s out, from 15 points below and blurred; a jump of the content switches
/// it at once. A finger's release that leaves the large title partly away
/// springs to the nearer end. A phone held sideways has the inline title alone,
/// and no large one.
///
/// Where the window has iPhone Duo's column of bars, which
/// `GlassScope.barColumnBehavior` turns off, the items with an icon stand down
/// it, the back button first, then [leading] and [trailing], in a group of
/// their own each under the status cluster. The row keeps the titles at its
/// leading end, 20 points in, a [largeTitle] on it at 28 points, and the items
/// with text and an app's own before the column; it goes away with the content,
/// 58 points of it, fading on its way, and the column stays. It comes back as
/// the content is scrolled back, wherever in it that is, and let go on its way
/// it goes on by itself. Where the column has no room for all its items, an
/// ellipsis button ends the trailing group, and its menu takes the toolbar's
/// items first, then the trailing ones by their `visibilityPriority`, and the
/// leading ones only where nothing else is left to go.
///
/// Where the bar's items leave the title no room, it truncates, down to
/// 75 points for a title wider than that, and then goes, as iOS 27's bar
/// decides. When [trailing] has no room beside [leading] even then, the
/// trailing items go into an overflow menu: an ellipsis button at the
/// trailing end, in the last capsule beside icons and content of the app's
/// own or alone beside labels, keeps its place first, and the items come back
/// by their `visibilityPriority`, then from the leading side, until one would
/// not fit; it and the rest are the menu's rows, in that order, each its title
/// and icon, a submenu for an item with a menu. Where [leading] has no
/// room beside the ellipsis button alone, all its items go into the same
/// menu, before the trailing ones, which go with them: room one side frees
/// is not handed to the other. The back button stays. A title with a
/// [titleMenu] keeps its room until the trailing side is the ellipsis
/// button alone, then gives it up before the leading items go; once it
/// has none left, the ellipsis shows and its menu heads the overflow menu
/// as a section of its own.
///
/// The pages of one navigator pushed as `GlassPageRoute`s share one bar,
/// as UIKit's navigation controller does: on a push, a pop and an edge
/// swipe its glass stays in place and the capsules change into the next
/// page's, each side into itself, groups growing out of a capsule of
/// their side or appearing in place with a swell, items travelling,
/// timed from the push or pop call; during a swipe the capsules the page
/// below also has lean halfway toward their places there at most. The
/// titles belong to the page and move with it. A page with a glass page
/// below gets a back button, named after that page's title, as the first
/// leading capsule; [leading] replaces it, or follows it with
/// [leadingSupplementsBackButton], and [automaticallyImplyLeading] false
/// removes it. Elsewhere, the bar draws its capsules for its page
/// alone.
///
/// The bar draws in its page's traits: light or dark, contrast and the rest
/// as a `GlassTraitsOverride` or a `MediaQuery` around the page sets them, and
/// in the theme and with the renderer of a [GlassTheme] and a
/// `GlassRendererScope` around it. The shared bar takes those of the page a
/// push or a pop heads to as it starts; its language and its reading direction
/// are the navigator's. [GlassNavigationBarStyle.brightness] gives the bar an
/// appearance of its own.
///
/// Fidelity. Measured on iOS 27: the row's layout, which matches within 1 point
/// (bars passport, "Metrics"). Fitted to iPhone 16 Pro frames: the inline
/// title's timing and the capsules' change on a push and a pop (bars passport,
/// "Inline title, large title, edge effect" and "Per-segment transitions").
/// Measured on the iOS 27.2 simulator: the overflow, the title's 75 points and
/// the iPad's and the Duo's rows (bars passport, "Inline title room" and
/// "Overflow, styles, title menu, back modes"; fold passport, "Tabs of
/// navigation controllers"). The overflow counts each glyph's own width, as
/// UIKit does, so seven 22 point icons fit where seven SF Symbols of 25.67
/// points do not. Measured on that simulator too: the items in the Duo's
/// column, what the row keeps beside it and how many of them stay beside its
/// ellipsis (fold passport, "The vertical bar column" and "Vertical bar
/// knobs"). NEAR there: a subtitle, a title menu and a title item beside the
/// column, the edge effect under a row that came back, and the leading items
/// going into the menu. Measured on the iOS 27.3 simulator: which of a
/// toolbar's items stay there, where the ellipsis and the menus stand, and the
/// height of the large title's area at every text size. NEAR, not confirmed on
/// the iOS 27.2 simulator: the leading side's overflow; a title menu's section
/// in the overflow menu; a lone trailing item going into the menu once the
/// ellipsis shows; a title with a menu counting its circle in its width,
/// heading the menu once its room runs out short of going whole, keeping its
/// room under a large title at rest, and cut at a room narrower than its
/// circle. NEAR, not measured on the iPad or the Duo: an iPad's large title and
/// stacked search field, kept 16 points in; an iPad's sheets and popovers, kept
/// on the compact bar; the Duo's inline title line, kept on its capsules'
/// centers, its icons' spacing by their glyphs, and its search tab's bar
/// shrinking to 54 while active. Not ported: UIKit's center item groups; the
/// bar sliding away in 0.2 s as a page hides it, where it goes at once here
/// with the scaffold's `navigationBar`; and iOS 27's
/// `navigationBarMinimization`, which shrinks the bar as the content scrolls.
///
/// See also:
///
///  * [GlassPageScaffold], the page that holds it.
///  * `GlassToolbar`, the bar at the bottom.
///  * [GlassNavigationBarStyle], its look.
///  * `GlassPageRoute`, whose pages share one bar.
class const GlassNavigationBar({
  /// The capsules at the leading edge; when not empty they replace the
  /// back button (UIKit `leftBarButtonItems`).
  final List<GlassBarEntry> leading = const [],

  /// The inline title; [largeTitle] when null.
  final Widget? title,

  /// The line under the inline title, or null for none (UIKit
  /// `UINavigationItem.subtitle`): the title turns 15 points semibold over the
  /// subtitle in 12 points regular secondary label, the two lines touching and
  /// centered as one block where the title alone stands.
  ///
  /// It goes with the inline title, so under a [largeTitle] it shows once the
  /// large title has scrolled away; [largeSubtitle] is the line under the large
  /// title. Not ported: where the block does not fit centered it stands at the
  /// leading side with its lines centered on each other, where UIKit aligns
  /// them leading.
  ///
  /// Measured on the iOS 27.2 simulator (bars passport, "Static layout and the
  /// 27.x API").
  final Widget? subtitle,

  /// The menu the inline title opens, or null for none (UIKit
  /// `titleMenuProvider`, SwiftUI `toolbarTitleMenu`).
  ///
  /// A 20 point circle of secondarySystemFill, its ink 17.67 across, with a
  /// chevron down of 8.67 by 5 in the secondary label color stands 6 points
  /// after the title, larger as the title grows, 25 points at the third
  /// accessibility text size, the two centered as one block, and a tap on
  /// either opens a [GlassMenuAnchor] menu of these entries. Under a
  /// [largeTitle] it opens from the inline title once the large title has
  /// scrolled away. Once the bar leaves the title no room, the entries head the
  /// bar's overflow menu. Not ported: a menu from the large title at rest.
  ///
  /// Measured on the iOS 27.2 simulator (bars passport, "Title menu glyph,
  /// selected item, badge, bare item").
  final List<GlassMenuEntry>? titleMenu,

  /// A capsule in the row in place of the inline title, or null for none:
  /// a [GlassBarItem.custom] for content of the app's own, such as a
  /// portrait beside a name or a field, or a button with a label, a tap and a
  /// menu, whose press lifts the capsule.
  ///
  /// The capsule fills the room between the leading and the trailing
  /// capsules, [GlassBarMetrics.groupGap] from each, or as much of it as
  /// [titleItemWidth] says, and fuses with them on liquid glass; its content
  /// is laid out as wide as the capsule stands in each frame, so while the
  /// capsule changes its width, what stands at an end of it stays at that end,
  /// and what stands in the middle stays in the middle. It has to fit every
  /// width on the way, so a row needs something in it that gives way, an
  /// [Expanded] or a [Flexible]; content with a width of its own goes with
  /// [GlassTitleItemWidth.fitted]. As the bar narrows, the trailing buttons and
  /// then the leading ones go into the overflow menu before the capsule narrows
  /// below [GlassBarMetrics.titleItemMinWidth]. Its identity is the item's:
  /// under one key it morphs into the next page's title item, what it shows
  /// dissolving into what that shows, and into an island of that key in
  /// [maybeNamespaceOf]. [title] still names the page for the back button of a
  /// page above; [titleMenu] and [largeTitleInBar] do not go with it.
  ///
  /// Fidelity. This package's: UIKit's `titleView` sizes itself, draws no
  /// glass, and goes with its page on a push, where nothing of it turns into
  /// the next page's. The room the capsule fills, the order it gives room up in
  /// and what its content does as it changes its width are not captured.
  final GlassBarItem? titleItem,

  /// How wide the capsule of the [titleItem] stands: the room between the
  /// bar's other capsules by default, or what its content needs, each up to a
  /// width of the app's.
  final GlassTitleItemWidth titleItemWidth = const GlassTitleItemWidth.fill(),

  /// The large title under the row, or null for an inline title only.
  ///
  /// Where a phone is compact up and down, held sideways or in half its
  /// screen, the inline title stands in for it, as on iOS.
  final Widget? largeTitle,

  /// Whether the [largeTitle] stands in the row itself, as UIKit's
  /// `largeTitleDisplayMode = .inline` draws it: 34 points bold from the
  /// leading side, past the leading items, its top 11.67 below the row's, with
  /// no large title area under the row and nothing that scrolls away; at the
  /// accessibility text sizes it grows to 38 points at most.
  ///
  /// [largeSubtitle] and [titleMenu] do not show with it. Where it stands past
  /// a back button or leading items is this package's choice, not measured.
  ///
  /// Measured on the iOS 27.2 simulator, on a root page (bars passport,
  /// "Overflow, styles, title menu, back modes").
  final bool largeTitleInBar = false,

  /// The line under the [largeTitle], or null for none (UIKit
  /// `UINavigationItem.largeSubtitle`): 11 points medium in the secondary label
  /// color, its top 38.33 below the large title's; the bar grows by 19.33
  /// points more. NEAR at another text size: the two lines grow and keep their
  /// gaps.
  ///
  /// Measured on the iOS 27.2 simulator (bars passport, "Static layout and the
  /// 27.x API").
  final Widget? largeSubtitle,

  /// The capsules at the trailing edge (UIKit `rightBarButtonItems`).
  final List<GlassBarEntry> trailing = const [],

  /// Whether the page gets a back button when [leading] is empty and a
  /// glass page lies below (UIKit `hidesBackButton` false).
  final bool automaticallyImplyLeading = true,

  /// Whether [leading] stands after the back button, in capsules of its
  /// own, rather than in its place (UIKit
  /// `leftItemsSupplementBackButton`, false by default).
  final bool leadingSupplementsBackButton = false,

  /// The back button's name for the page below, shown beside its chevron
  /// in the [GlassBackButtonDisplayMode.title] mode, where it is at most 250
  /// points wide; without it the chevron shows alone and assistive technology
  /// reads the page below's title.
  final String? previousPageTitle,

  /// How the back button names the page below.
  final GlassBackButtonDisplayMode backButtonDisplayMode =
      GlassBackButtonDisplayMode.title,

  /// What the hint under the back button says while a mouse rests on it, as
  /// [GlassBarButton.tooltip] is an item's; null for no hint. Assistive
  /// technology reads it after the button's name.
  final String? backButtonTooltip,

  /// A [GlassSearchField] stacked under the titles, or in the row where
  /// [searchPlacement] has it there; null for none.
  ///
  /// UIKit: `UINavigationItem.searchController` with the stacked placement.
  /// SwiftUI: `searchable` in a `NavigationStack`. Flutter:
  /// `CupertinoSliverNavigationBar.search`.
  ///
  /// At rest the field is 44 points tall on a plain fill, 16 points from the
  /// sides and 10 above the content. Scrolling the content first folds the
  /// field away, its height shrinking with the scroll, its text gone by a fifth
  /// of the way and its fill fading out between 80 and 95 percent of it, then
  /// the large title goes. Focusing the field presents the search on one spring
  /// (damping 0.8, response 0.34): the page, the large title and the field rise
  /// until the field sits under the status bar, the field narrows for a close
  /// button that slides in 40 points from the side, and its plain fill turns to
  /// glass on a critically damped spring of response 0.32. The large title, the
  /// inline title and the bar's capsules fade in time while this happens, the
  /// capsules and the inline title where they stand; nothing is cut. The close
  /// button clears the field and ends the search; the page comes back down.
  /// A [GlassSearchField] whose controller is a [GlassSearchController] opens
  /// and closes the search as the controller asks, and the controller hears
  /// the search open and end, as a toolbar's search item does. The field a
  /// tab scaffold gives its search page beside the sidebar rests as the page
  /// opens and activates on a tap, as UIKit's sidebar search tab does: its
  /// controller says that the page shows, and closing it only ends the
  /// search.
  ///
  /// On iPhone Duo the field and its close button are 48 points tall. Beside
  /// its column of bars, on the inner display, the field stands in the row: at
  /// its trailing end, 240 points wide, before which the title and the items
  /// left in the row end. The search widens it to 280 and grows the close
  /// button after it, both swelling on the way as the bar's capsules do, and
  /// the large title in the row takes the inline title's size. The row stands
  /// while the search is active, and else goes away with the content. On the
  /// cover, and everywhere with [GlassNavigationSearchPlacement.stacked], the
  /// field stays under the titles. The field keeps its text, its focus and its
  /// search on the way between the two as the phone folds.
  ///
  /// NEAR: a field folded away by a scroll presents from where it rests, and
  /// the rise is not shortened.
  ///
  /// Measured on the iOS 27.0 simulator: the field at rest and presented
  /// (search passport, "Stacked field"). Fitted to iPhone 16 Pro frames: the
  /// springs of the presentation (search passport, "Stacked lift with bar
  /// buttons"). NEAR, ours: the fold of the field under a scroll, not measured.
  /// Measured on the iOS 27.3 simulator, on iPhone Duo beside the column: where
  /// the field rests and stands in a search on both displays, how it goes from
  /// one to the other in the row, and that an active search stays over scrolled
  /// content. NEAR: how a search in the row ends, taken for the way it starts
  /// turned around, the way of the title between its two sizes, and 48 points
  /// with the phone's bars along the edges or in a sheet.
  final Widget? searchField,

  /// Where [searchField] stands beside iPhone Duo's column of bars.
  ///
  /// UIKit: `UINavigationItem.preferredSearchBarPlacement`.
  final GlassNavigationSearchPlacement searchPlacement =
      GlassNavigationSearchPlacement.automatic,

  /// The look, over the theme's.
  final GlassNavigationBarStyle? style,
  super.key,
}) extends StatefulWidget implements GlassScaffoldBar {
  /// Creates a navigation bar.
  this
    : assert(
        titleItem == null || (titleMenu == null && !largeTitleInBar),
        'A title item stands in place of the title menu and of a large title '
        'in the row.',
      );

  /// A style from plain values. [foregroundColor] colors the titles and the
  /// items with an action, as an app bar's does; the other item values go
  /// to [GlassBarItem.styleFrom].
  static GlassNavigationBarStyle styleFrom({
    Brightness? brightness,
    Color? backgroundColor,
    GlassBarBackgroundBuilder? backgroundBuilder,
    Color? foregroundColor,
    Color? disabledForegroundColor,
    Color? prominentColor,
    Color? prominentForegroundColor,
    TextStyle? titleTextStyle,
    TextStyle? largeTitleTextStyle,
    TextStyle? itemTextStyle,
    GlassBarItemBuilder? itemBuilder,
    ContentTransition? itemTransition,
    Glass? glass,
    GlassBarCapsuleBuilder? capsuleBuilder,
    GlassBarMetrics? metrics,
  }) => GlassNavigationBarStyle(
    brightness: brightness,
    backgroundColor: backgroundColor,
    backgroundBuilder: backgroundBuilder,
    foregroundColor: foregroundColor,
    titleTextStyle: titleTextStyle,
    largeTitleTextStyle: largeTitleTextStyle,
    itemStyle: GlassBarItem.styleFrom(
      foregroundColor: foregroundColor,
      disabledForegroundColor: disabledForegroundColor,
      prominentColor: prominentColor,
      prominentForegroundColor: prominentForegroundColor,
      textStyle: itemTextStyle,
      builder: itemBuilder,
      transition: itemTransition,
    ),
    glass: glass,
    capsuleBuilder: capsuleBuilder,
    metrics: metrics,
  );

  /// The namespace in which the bars of the page [context] lies in give
  /// each item that stands alone in its capsule the identity of its key (a
  /// `ValueKey`'s value), or null outside a glass page route: a
  /// `GlassIsland` of the page under that id flies into the capsule when
  /// the item comes in the build the island leaves, and out of it the
  /// other way, its glass drawn by the bar while it flies to the bar.
  ///
  /// ```dart
  /// GlassIsland(
  ///   id: #compose,
  ///   namespace: GlassNavigationBar.maybeNamespaceOf(context),
  ///   child: card,
  /// )
  /// ```
  ///
  /// Once the card leaves, in the navigation bar:
  ///
  /// ```dart
  /// GlassBarItem(key: const ValueKey(#compose), icon: compose)
  /// ```
  ///
  /// Capsules move between the bar's own pages by the bar's law and never
  /// fly as identities; an item that shares its capsule with others takes
  /// no part.
  static MotionNamespace? maybeNamespaceOf(BuildContext context) =>
      GlassPageBarLink.maybeOf(context)?.host.namespace;

  /// The height of the row under the status bar in the window of [context]:
  /// 54 on an iPhone and an iPad, and 58 on iPhone Duo, whose bar has 48
  /// point capsules.
  ///
  /// Measured (bars passport, "Metrics"; fold passport, "Tabs of navigation
  /// controllers").
  static double heightOf(BuildContext context) =>
      BarRoom.navigationSizeOf(context).height;

  /// The geometry of the capsules and buttons of a navigation bar at
  /// [context]: the theme's [GlassNavigationBarStyle.metrics], else the
  /// window's, [GlassBarMetrics.navigation] and on iPhone Duo
  /// [GlassBarMetrics.tallNavigation].
  static GlassBarMetrics metricsOf(
    BuildContext context, {
    GlassNavigationBarStyle? style,
  }) =>
      style?.metrics ??
      GlassTheme.styleOf<GlassNavigationBarStyle>(context)?.metrics ??
      BarRoom.navigationSizeOf(context).metrics;

  /// The space between the sides of the box of [context] and a bar's outer
  /// items: 16 on a 402 point iPhone, 20 in a box from 414 points without a
  /// safe area at both its sides, such as the 440 point iPhone Pro Max, and on
  /// iPhone Duo; 10 in an iPad's window regular across, in each of its columns.
  ///
  /// Measured (bars passport, "Metrics" and "In an iPad window").
  static double sideInsetOf(BuildContext context) =>
      BarRoom.navigationInsetOf(context);

  /// How far in from the sides of the box of [context] a navigation bar's outer
  /// items stand on its row: [sideInsetOf] from the box's sides, past a side's
  /// safe area but 24 points of it, past a tab sidebar over the box, past the
  /// window buttons whose line runs through the row, and clear of what the
  /// hardware covers beside it.
  ///
  /// An app's own control on the row stands inside it to line up with the bar's
  /// items, after the window buttons on the same gap.
  static EdgeInsets itemPaddingOf(BuildContext context) {
    final sides = BarRoom.navigationRowOf(context).sides;
    return EdgeInsets.only(left: sides.left, right: sides.right);
  }

  // The height of the large title's area under the row at [scale] on a screen
  // of [pixelRatio], or at the default text size, where it is whole points.
  double _largeAt([GlassTextScale? scale, double pixelRatio = 1]) =>
      largeTitle == null || largeTitleInBar
      ? 0
      : largeSubtitle == null
      ? _Metrics.largeTitleHeightAt(scale, pixelRatio)
      : _Metrics.subtitledLargeTitleHeightAt(scale);

  // The height of that area in the window of [context].
  double _largeIn(BuildContext context) =>
      _hasLarge(context) && !_standsBesideColumn(context)
      ? _largeAt(
          GlassTextScale.of(context),
          GlassTraitsInternal.viewPixelRatioAt(context),
        )
      : 0;

  // Whether the row at [context] stands beside iPhone Duo's column, which has
  // the bar's buttons: it is left with the titles, a large one among them, and
  // goes away with the content.
  static bool _standsBesideColumn(BuildContext context) =>
      GlassPageBarLink.columnOf(context) != null;

  // Whether the large title stands in the window of [context], in its area or
  // in the row: a phone held sideways has the inline title in its place, as
  // UIKit's bar does.
  //
  // Measured on the iOS 27.2 simulator (bars passport, "Landscape on the
  // iPhone"). NEAR, not measured: one [largeTitleInBar], which takes no height
  // and stays.
  bool _hasLarge(BuildContext context) {
    if (largeTitle == null) return false;
    if (largeTitleInBar) return true;
    final environment = GlassEnvironment.of(context);
    return environment.formFactor != GlassFormFactor.phone ||
        environment.isRegularHeight;
  }

  // Whether the bar's own field stands in its row at [context].
  bool _searchesInRow(BuildContext context) =>
      searchField != null &&
      searchPlacement == GlassNavigationSearchPlacement.automatic &&
      _standsBesideColumn(context) &&
      GlassEnvironment.of(context).isRegularWidth;

  // The field the bar stacks at [context]: its own, else the one a container
  // gives its pages.
  Widget? _fieldOf(BuildContext context) => _searchesInRow(context)
      ? null
      : searchField ?? GlassSearchSupplement.maybeOf(context)?.field;

  /// The bar's height with an iPhone's or an iPad's row, its own
  /// [searchField] and the default text size; a [GlassPageScaffold] asks
  /// [extentOf], which reads the window's row, a field the page's container
  /// gives and the text size.
  @override
  Size get preferredSize => Size.fromHeight(
    navigationRowHeight +
        _largeAt() +
        (searchField == null ? 0 : StackedSearchMetrics.regular.addedHeight),
  );

  /// The window's row ([heightOf]), and the large title and the search field
  /// under it.
  @override
  double extentOf(BuildContext context) =>
      heightOf(context) + _underRowAt(context);

  // What the bar has under its row at [context], which it scrolls away first.
  double _underRowAt(BuildContext context) =>
      _largeIn(context) +
      (_fieldOf(context) == null
          ? 0
          : StackedSearchMetrics.of(context).addedHeight);

  /// [GlassBarScrollEdge.navigation], or [GlassBarScrollEdge.filled] where
  /// [style] draws the bar's background
  /// ([GlassNavigationBarStyle.backgroundBuilder]); a [GlassPageScaffold] reads
  /// the theme's style too.
  @override
  GlassBarScrollEdge get scrollEdge => _scrollEdgeIn(style);

  static GlassBarScrollEdge _scrollEdgeIn(GlassNavigationBarStyle? style) =>
      style?.backgroundBuilder == null
      ? GlassBarScrollEdge.navigation
      : GlassBarScrollEdge.filled;

  /// The large title and the search field the bar scrolls away first: its
  /// [searchField], or the one a container gives the pages under it, such as
  /// a tab scaffold's search page beside its tab sidebar. Beside iPhone Duo's
  /// column of bars the row goes after them.
  @override
  double scrolledUnderAfterOf(BuildContext context) =>
      _underRowAt(context) +
      (_standsBesideColumn(context) ? heightOf(context) : 0);

  @override
  State<GlassNavigationBar> createState() => _GlassNavigationBarState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        IterableProperty<GlassBarEntry>(
          'leading',
          leading,
          defaultValue: const <GlassBarEntry>[],
        ),
      )
      ..add(
        IterableProperty<GlassMenuEntry>(
          'titleMenu',
          titleMenu,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassBarItem>(
          'titleItem',
          titleItem,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassTitleItemWidth>(
          'titleItemWidth',
          titleItemWidth,
          defaultValue: const GlassTitleItemWidth.fill(),
        ),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'largeTitleInBar',
          largeTitleInBar,
          defaultValue: false,
        ),
      )
      ..add(
        IterableProperty<GlassBarEntry>(
          'trailing',
          trailing,
          defaultValue: const <GlassBarEntry>[],
        ),
      )
      ..add(
        EnumProperty<GlassNavigationSearchPlacement>(
          'searchPlacement',
          searchPlacement,
          defaultValue: GlassNavigationSearchPlacement.automatic,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'automaticallyImplyLeading',
          automaticallyImplyLeading,
          defaultValue: true,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'leadingSupplementsBackButton',
          leadingSupplementsBackButton,
          defaultValue: false,
        ),
      )
      ..add(
        StringProperty(
          'previousPageTitle',
          previousPageTitle,
          defaultValue: null,
        ),
      )
      ..add(
        EnumProperty<GlassBackButtonDisplayMode>(
          'backButtonDisplayMode',
          backButtonDisplayMode,
          defaultValue: GlassBackButtonDisplayMode.title,
        ),
      )
      ..add(
        StringProperty(
          'backButtonTooltip',
          backButtonTooltip,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<GlassNavigationBarStyle>(
          'style',
          style,
          defaultValue: null,
        ),
      );
  }
}

/// What a page asks its navigation bar with the theme at hand.
@internal
extension GlassNavigationBarInternal on GlassNavigationBar {
  /// [GlassNavigationBar.scrollEdge] with the theme's style at [context] under
  /// the bar's own.
  GlassBarScrollEdge scrollEdgeAt(BuildContext context) =>
      GlassNavigationBar._scrollEdgeIn(GlassTheme.givenStyle(context, style));
}

class _GlassNavigationBarState() extends State<GlassNavigationBar> {
  late final MotionClock _clock;
  // Whether the bar has its large title in this window.
  late bool _large;

  late final _title = PartPresence.inlineTitle(
    shown: !_large,
    clock: _clock,
  );

  final _lineStart = _TitleLine();
  late final _titleLook = MotionSelection(
    () => PartPresence.inlineTitlePose(
      _title.progressListenable.value,
      _title.traits,
    ),
    clock: _clock,
  );
  ValueListenable<MotionScroll?>? _active;
  MotionScroll? _scroll;
  MotionSelection<ScrollMetrics?>? _metrics;
  MotionSelection<({double by, MotionScrollPhase phase})>? _scrolledBy;
  MotionScrollPhase _scrollPhase = MotionScrollPhase.idle;
  (double, double)? _scrollEnds;
  late final _offset = MotionSignal<double>(0, clock: _clock);
  MotionSelection<double>? _away;
  double? _awayDelay;
  // The field the last build stacked.
  Widget? _field;
  bool _laidOut = false;
  late final _bar = GlassBarClient(this);

  // The rows of bars beside each other that the bar stands in.
  List<GlassBarRow> _rows = const [];
  late final _fade = MotionValue<double>(
    1,
    converter: MotionConverter.opacity,
    clock: _clock,
  );
  // The toolbar's search has the bar out of the way: the row, the large
  // title and the page rise by the bar's height, the large title gone by
  // half the way and the items fading with the rise; a cancel stands the
  // bar back at once and fades the items and the inline title in from there,
  // and a search that opens again meanwhile has them out from where they
  // stand.
  ValueNotifier<double>? _searching;
  PageRise? _pageLift;
  ({ValueNotifier<double> away, ValueNotifier<RowEdge> edge})? _pageRow;
  final _rowRise = ValueNotifier<double>(0);

  // How much of the row shows on its way, which ends with a part of the row
  // still in the window.
  final _rowShown = ValueNotifier<double>(1);

  // The blur of the title in the row on its way.
  final _rowBlur = ValueNotifier<double>(0);
  late final _rowScroll = RowScrollMotion(clock: _clock);
  late final _rowMoves = _rowScroll.select(
    (motion) => (motion.away, motion.edge),
  );

  // How far the search stacked under the row lifts the page: the lift is that
  // of the search that lifts it farther, as one may go while the other is open.
  late final _fieldLift = ValueNotifier<double>(0)..addListener(_rise);

  // How far the search in the row beside the column is active, and whether the
  // field stands there.
  late final _rowSearched = ValueNotifier<double>(0)..addListener(_rise);
  bool _searchesInRow = false;

  // Whether the bar's search is active, wherever its field stands, which keeps
  // its state on the way from one place to the other.
  bool _searchActive = false;
  GlassSearchController? _searchedIn;
  final _searchField = GlobalKey(debugLabel: 'GlassNavigationBar search');

  // What the field under the row takes, and the scale of the large title in the
  // row as a search there has it at an inline title's size.
  StackedSearchMetrics _stackedSearch = StackedSearchMetrics.regular;
  final _titleScale = ValueNotifier<double>(1);
  double _inlineShare = 1;

  // The height of the row in the bar's window ([GlassNavigationBar.heightOf]).
  double _rowHeight = navigationRowHeight;

  // Whether the row goes away with the content, with the window's column beside
  // it.
  bool _besideColumn = false;

  // Whether an inline title of text stands at the leading end of the row
  // wherever it fits: beside the window's column, and where all titles do
  // ([BarRoom.titlesLeadIn]).
  bool _titleLeads = false;

  // The height of the large title's area at the page's text size, and whether
  // it and [_large] have been read.
  double _largeHeight = 0;
  bool _sized = false;
  late final _searchedBy = MotionSignal<double>(0, clock: _clock);
  bool _risen = false;
  // When a search let the page down last. A toolbar that moves in the tree, or
  // gives way to another one with an open search, has it up again at that time,
  // and the page then goes on as it was.
  double? _letDownAt;
  // The items' fade as the search set out.
  double _itemsFrom = 1;
  late final _itemsFade = MotionValue<double>(
    1,
    converter: MotionConverter.opacity,
    clock: _clock,
  );
  late final _itemsShown = MotionSelection<double>(
    () => _fade.value * _itemsFade.value,
    clock: _clock,
  );
  late final _largeShown = MotionSelection<double>(
    () => _fade.value * (1 - 2 * _searchedBy.value).clamp(0.0, 1.0),
    clock: _clock,
  );

  late final _aside = GlassBarAside(
    opacity: _itemsShown,
    rise: _rowRise,
    shown: _rowShown,
  );

  @override
  void initState() {
    super.initState();
    _clock = MotionClockScope.of(context);
    _rowMoves.addRenderListener(_rise);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bar.resolve(context, aside: _aside);
    final places = GlassBarSupplement.maybeOf(context)?.places;
    final page = GlassPageBarLink.rowOf(context);
    final rows = [
      ?page,
      for (final place in places ?? <GlassBarPlace>[]) place.row,
    ];
    _leave(except: rows);
    page?.stand(this, GlassBarRow.page);
    _rows = rows;
    _rowHeight = GlassNavigationBar.heightOf(context);
    _stackedSearch = StackedSearchMetrics.of(context);
    final besideColumn = GlassNavigationBar._standsBesideColumn(context);
    final joins = besideColumn && !_besideColumn;
    _besideColumn = besideColumn;
    _titleLeads = _besideColumn || BarRoom.titlesLeadIn(context);
    _sizeLarge();
    _pageLift = PageLift.maybeOf(context);
    _pageRow = PageLift.rowOf(context);
    final searching = PageLift.searchingOf(context);
    if (!identical(searching, _searching)) {
      _searching?.removeListener(_searched);
      _searching = searching?..addListener(_searched);
      // A bar that comes during the search is out of the way at once.
      if ((searching?.value ?? 0) > 0) _searched();
    }
    _rise();
    final active = GlassContentScroll.maybeFollowedOf(context);
    if (identical(active, _active)) {
      if (joins) _placeRow();
      return;
    }
    _active?.removeListener(_follow);
    _active = active;
    active?.addListener(_follow);
    _follow();
  }

  void _leave({List<GlassBarRow> except = const []}) {
    for (final row in _rows) {
      if (!except.contains(row)) row.leaves(this);
    }
  }

  @override
  void didUpdateWidget(GlassNavigationBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sizeLarge();
    if (_risen) _rise();
  }

  // Reads whether the bar has its large title, and how high its area is, which
  // is none beside the window's column.
  void _sizeLarge() {
    final before = _sized ? (_large, _largeHeight) : null;
    _large = widget._hasLarge(context);
    _largeHeight = widget._largeIn(context);
    _sized = true;
    if (before == null || before == (_large, _largeHeight)) return;
    // In the frame that takes the large title or gives it, as a widget does and
    // a phone that turns or folds: else the bar drew none, or both, for a
    // frame.
    _bar.target.runInResolve(() {
      if (!mounted) return;
      _laidOut = false;
      _scrolled();
    });
  }

  // How far the content was scrolled, with the search stacked under the row
  // folded away, as the toolbar's search set out: it goes up by what the bar
  // took of the page then, which was no large title it had passed.
  double _passed = 0;

  // The scroll view that was.
  ScrollPosition? _passedIn;

  // How far the large title goes up: with the content.
  final _largeRise = ValueNotifier<double>(0);

  void _pass() {
    final scroll = _scroll;
    _passedIn = scroll?.position;
    _passed = scroll == null ? 0 : math.max(0, _offsetIn(scroll) - _fieldFold);
  }

  // Where the bar's background lies, and how far above the row it starts; null
  // without one.
  late final _reach = MotionSignal<BarReach>((
    outer: 0,
    inner: 0,
  ), clock: _clock);
  double? _reachAbove;

  // The background ends where the bar does: under the large title and the
  // search field, as the content has them away and down on a pull, and where a
  // search lifts them to.
  void _tellReach() {
    final above = _reachAbove;
    if (above == null) return;
    final travel = _rowHeight + _largeHeight;
    final under = _largeHeight + _fieldFold;
    final rest =
        _rowHeight +
        (under == 0 ? 0.0 : math.max<double>(0, under - _offset.value));
    final lifted = -_fieldLift.value / travel;
    final searching = _searching?.value ?? 0;
    final foot = rest + (_fieldFold - rest) * lifted - travel * searching;
    final away = _rowScrolledAway;
    final reach = (
      outer: -above - away,
      inner: math.max<double>(0, foot) - away,
    );
    if (reach != _reach.value) _reach.write(_clock.now, reach);
  }

  // How far the content has the row away, which stays over scrolled content
  // while its search is active, as measured on the iOS 27.3 simulator.
  double get _rowScrolledAway =>
      _scrolledAway * (1 - _rowSearched.value.clamp(0.0, 1.0));

  // The bar's row and the page stand as high as the toolbar's search has
  // them.
  void _rise() {
    final f = _searching?.value ?? 0;
    final travel = _rowHeight + _largeHeight;
    final searched = _rowSearched.value;
    final away = _rowScrolledAway;
    _tellReach();
    _scaleTitle();
    final shown = (1 - away / _rowHeight).clamp(0.0, 1.0);
    _rowShown.value = shown;
    _rowBlur.value = _rowScroll.traits.reduceMotion
        ? 0
        : RowScrollMotion.titleBlur * (1 - shown);
    _rowRise.value = -math.max(travel * f, away);
    if (_pageRow case final row?) {
      final (:presence, :strength) = _rowScroll.edge;
      final stays = searched.clamp(0.0, 1.0);
      row.away.value = away;
      row.edge.value = (
        presence: presence + (1 - presence) * stays,
        strength: strength + (1 - strength) * stays,
      );
    }
    final page = _pageLift;
    if (page == null) return;
    final passed = math.min(_passed, _largeHeight * f);
    page.lift(
      math.min(-travel * f, _fieldLift.value),
      scrolled: _scroll?.position,
      by: passed,
    );
    _largeRise.value = page.value + passed;
  }

  // The large title in the row, as large as the search there has it from the
  // size the last build drew it at.
  void _scaleTitle() {
    final searched = _rowSearched.value;
    _titleScale.value = _searchesInRow && _searchActive
        ? 1 / _inlineShare + (1 - 1 / _inlineShare) * searched
        : 1 + (_inlineShare - 1) * searched;
  }

  // The search a build gives the page, which [_rise] reads: one that goes to
  // its other place tells nothing by itself, and one in the row stands there as
  // its controller has it, as a build is no time to turn it.
  void _placeSearch(Widget? stacked, {required bool inRow}) {
    final moved =
        inRow != _searchesInRow || (stacked == null) != (_field == null);
    if (moved && !inRow && stacked == null) _searchActive = false;
    if (inRow) {
      final controller = searchControllerOf(widget.searchField!);
      if (!identical(controller, _searchedIn)) {
        _searchedIn = controller;
        _searchActive = controller?.isOpen ?? _searchActive;
      }
    }
    if (moved && _searchActive) {
      // As the frame ends the field's old place has the bar shown.
      _bar.target.runInResolve(() {
        if (mounted) _fade.snap(_clock.now, inRow ? 1 : 0);
      });
    }
    _field = stacked;
    _searchesInRow = inRow;
    if (!moved) return;
    if (_besideColumn) _scrollRow(stands: true);
    _rise();
  }

  void _turnSearch(bool active) {
    if (active == _searchActive) return;
    if (_searchesInRow) {
      setState(() => _searchActive = active);
    } else {
      _searchActive = active;
    }
  }

  // How far the content has the row away beside the column, once the search
  // field under it has folded.
  double get _scrolledAway => _besideColumn ? _rowScroll.away : 0;

  double get _fieldFold => _field == null ? 0 : _stackedSearch.addedHeight;

  void _searched() {
    final f = _searching?.value ?? 0;
    final t = _clock.now;
    final setsOut = f > 0 && !_risen && t != _letDownAt;
    if (setsOut) _pass();
    _rise();
    _searchedBy.write(t, f);
    if (f > 0) {
      if (setsOut) _itemsFrom = _itemsFade.valueAt(t);
      _itemsFade.snap(t, _itemsFrom * (1 - f.clamp(0.0, 1.0)));
    } else if (_risen) {
      _letDownAt = t;
      _itemsFade.retarget(
        t,
        1,
        spring: SearchMotionInternal.toolbarFadeInSpring,
        delay: SearchMotionInternal.toolbarFadeInDelay,
      );
    }
    _risen = f > 0;
  }

  @override
  void deactivate() {
    _bar.deactivate(aside: _aside);
    _leave();
    // Before a bar that comes in its place lifts the page for itself.
    _pageLift?.lift(0);
    _pageLift = null;
    super.deactivate();
  }

  @override
  void dispose() {
    _searching?.removeListener(_searched);
    if (_bar.link case final link?) link.host.dropAside(link, _aside);
    _rowMoves.removeRenderListener(_rise);
    _rowRise.dispose();
    _largeRise.dispose();
    _rowShown.dispose();
    _rowBlur.dispose();
    _fieldLift.dispose();
    _rowSearched.dispose();
    _titleScale.dispose();
    _bar.dispose();
    _active?.removeListener(_follow);
    _metrics?.removeRenderListener(_scrolled);
    _scrolledBy?.removeRenderListener(_moved);
    super.dispose();
  }

  // Where [scroll] would stand with the page not lifted.
  double _offsetIn(MotionScroll scroll) {
    final metrics = scroll.metrics;
    if (metrics == null || !metrics.hasContentDimensions) return 0;
    return metrics.fromTop + (_pageLift?.backOf(scroll.position) ?? 0);
  }

  // The scroll view the bar follows changes during a build, so the bar
  // follows it without building: its offset feeds the bar's own.
  void _follow() {
    final next = _active?.value;
    if (identical(next, _scroll)) return;
    _metrics?.removeRenderListener(_scrolled);
    _scrolledBy?.removeRenderListener(_moved);
    _scroll = next;
    final metrics = _metrics = next?.select((s) => s.metrics);
    metrics?.addRenderListener(_scrolled);
    final scrolledBy = _scrolledBy = next?.select(_scrollIn);
    scrolledBy?.addRenderListener(_moved);
    _offset.write(_clock.now, scrolledBy?.value.by ?? 0);
    _tellReach();
    if (_besideColumn) _placeRow();
    _laidOut = false;
    _scrolled();
  }

  ({double by, MotionScrollPhase phase}) _scrollIn(MotionScroll scroll) =>
      (by: _offsetIn(scroll), phase: scroll.phase);

  // How far [_scroll] has the row's content, inside its ends and past the field
  // that folds first.
  double get _rowScrolled {
    final scroll = _scroll;
    final metrics = scroll?.metrics;
    if (scroll == null || metrics == null || !metrics.hasContentDimensions) {
      return 0;
    }
    return _offsetIn(scroll) + math.min(0, metrics.toBottom) - _fieldFold;
  }

  static (double, double)? _endsOf(MotionScroll? scroll) =>
      switch (scroll?.metrics) {
        final metrics? when metrics.hasContentDimensions => (
          metrics.minScrollExtent,
          metrics.maxScrollExtent,
        ),
        _ => null,
      };

  void _placeRow() {
    _scrollPhase = _scrolledBy?.value.phase ?? MotionScrollPhase.idle;
    _scrollEnds = _endsOf(_scroll);
    _rowScroll.place(_clock.now, _rowScrolled, height: _rowHeight);
    _rise();
  }

  void _scrollRow({required bool stands}) => _rowScroll.scroll(
    _clock.now,
    _rowScrolled,
    height: _rowHeight,
    stands: stands,
  );

  void _moved() {
    final (:by, :phase) = _scrolledBy!.value;
    final t = _clock.now;
    // A finger that only comes down moves nothing, and a write repaints.
    if (by != _offset.value) _offset.write(t, by);
    _tellReach();
    if (!_besideColumn) return;
    final idle = phase == MotionScrollPhase.idle;
    final ends = _scrollEnds;
    _scrollEnds = _endsOf(_scroll);
    // Content at rest goes elsewhere with its ends as it is laid out anew, and
    // with its ends where they were in a drag that begins and ends in a frame.
    _scrollRow(
      stands:
          idle && _scrollPhase == MotionScrollPhase.idle && _scrollEnds != ends,
    );
    if (idle) _rowScroll.rest(t, height: _rowHeight);
    _scrollPhase = phase;
    _rise();
  }

  // The large title moves with the content once a stacked search field
  // has folded away.
  MotionSelection<double> _awayAfter(double delay) {
    final away = _away;
    if (away != null && delay == _awayDelay) return away;
    _awayDelay = delay;
    return _away = MotionSelection(() {
      final o = _offset.value;
      return o < 0 ? -o : -math.max<double>(0, o - delay);
    }, clock: _clock);
  }

  void _scrolled() {
    if (_risen && !identical(_scroll?.position, _passedIn)) {
      _pass();
      _rise();
    }
    final metrics = _scroll?.metrics;
    final laidOut = metrics != null && metrics.hasContentDimensions;
    final shown =
        !_large ||
        (laidOut && _offsetIn(_scroll!) >= _largeHeight + _fieldFold - 0.5);
    final appears = !_laidOut;
    _laidOut = laidOut;
    final scroll = _scroll;
    if (scroll == null) {
      _title.turn(_clock.now, shown: shown, animated: false);
      return;
    }
    // A jump of the content switches the title at once, as UIKit does.
    scroll.turn(_title, _clock.now, shown: shown, appears: appears);
  }

  Widget _largeSubtitle(Widget line, BuildContext context) {
    const role = GlassTextRole.caption2;
    final scale = GlassTextScale.of(context, role: role).inRow;
    return scale.apply(
      DefaultTextStyle(
        style: scale.resolve(
          GlassTheme.textStyleOf(context, role)
              .merge(_Metrics.largeSubtitle)
              .copyWith(color: GlassTheme.colorsOf(context).secondaryLabel),
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        child: line,
      ),
    );
  }

  // The text scale of the large title in the row.
  GlassTextScale _titleScaleAt(BuildContext context) {
    final (:style, :max) = _besideColumn
        ? (style: _Metrics.columnTitle, max: _Metrics.columnTitleMax)
        : (style: _Metrics.largeTitle, max: _Metrics.inBarTitleMax);
    return GlassTextScale.of(context, max: max / style.fontSize!).inRow;
  }

  Widget _inBarTitle(
    Widget title,
    GlassNavigationBarStyle look,
    Color color,
    BuildContext context,
  ) {
    final style = _besideColumn ? _Metrics.columnTitle : _Metrics.largeTitle;
    final scale = _titleScaleAt(context);
    return scale.apply(
      DefaultTextStyle(
        style: scale.resolve(
          style.merge(look.largeTitleTextStyle).copyWith(color: color),
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        child: Semantics(
          header: true,
          child: RowActionsText(child: title),
        ),
      ),
    );
  }

  // The large title in the row beside the column, with the subtitle and the
  // menu it has elsewhere.
  Widget _columnTitle(
    Widget title,
    GlassNavigationBarStyle look,
    Color color,
    BuildContext context,
  ) {
    final inline = _Metrics.title.merge(look.titleTextStyle);
    final large = _Metrics.columnTitle.merge(look.largeTitleTextStyle);
    const role = GlassTextRole.headline;
    _inlineShare =
        glassBarTextScaleOf(
          context,
          role,
        ).scaler.scale(inline.fontSize ?? role.size) /
        _titleScaleAt(context).scaler.scale(large.fontSize!);
    // In the build that gives the title its other size: the search tells of
    // itself a few frames later.
    _scaleTitle();
    final line = MotionTransition(
      scale: _titleScale,
      alignment: AlignmentDirectional.centerStart,
      child: _searchesInRow && _searchActive
          ? Semantics(
              header: true,
              child: RowActionsText(
                child: _line(
                  context,
                  title,
                  role,
                  inline.copyWith(color: color),
                ),
              ),
            )
          : _inBarTitle(title, look, color, context),
    );
    return _withMenu(
      switch (widget.largeSubtitle) {
        null => line,
        final subtitle => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [line, _largeSubtitle(subtitle, context)],
        ),
      },
    );
  }

  // The title's lines, which a subtitle or a menu wraps another way.
  final _titleLine = GlobalKey();
  final _subtitleLine = GlobalKey();

  Widget _titleBlock(
    Widget title,
    GlassNavigationBarStyle look,
    Color color,
    BuildContext context,
  ) {
    final subtitle = widget.subtitle;
    final block = Semantics(
      header: true,
      child: subtitle == null
          ? _line(
              context,
              title,
              GlassTextRole.headline,
              _Metrics.title.merge(look.titleTextStyle).copyWith(color: color),
              key: _titleLine,
            )
          : _subtitled(title, subtitle, look, color, context),
    );
    return widget.titleMenu == null
        ? RowActionsText(child: block)
        : _withMenu(block);
  }

  // The title [block] as the button of its menu, where it has one.
  Widget _withMenu(Widget block) {
    final menu = widget.titleMenu;
    if (menu == null) return block;
    return GlassMenuAnchor(
      menuChildren: menu,
      builder: (context, controller, _) => RawGlassButton(
        onPressed: controller.open,
        builder: (context, details) => GlassHighlightPaint(
          statesListenable: details.statesListenable,
          hoverColor: GlassHighlightsInternal.noHover,
          shape: const LiquidRoundedSuperellipse(radius: 6),
          child: details.label,
        ),
        child: _CutTitleMenu(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(child: block),
              const SizedBox(width: _TitleMenuGlyph.gap),
              const _TitleMenuGlyph(),
            ],
          ),
        ),
      ),
    );
  }

  // A line of the title in [role], which replaces the ambient text style as
  // the bar's other texts do.
  static Widget _line(
    BuildContext context,
    Widget child,
    GlassTextRole role,
    TextStyle style, {
    Key? key,
  }) {
    final scale = glassBarTextScaleOf(context, role).inRow;
    return scale.apply(
      DefaultTextStyle(
        key: key,
        style: scale.resolve(
          GlassTheme.textStyleOf(context, role).merge(style),
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        child: key == null ? child : _MovedLine(child: child),
      ),
    );
  }

  Widget _subtitled(
    Widget title,
    Widget subtitle,
    GlassNavigationBarStyle look,
    Color color,
    BuildContext context,
  ) {
    return _TitleLines(
      leads: _titleLeads,
      children: [
        _line(
          context,
          title,
          GlassTextRole.subheadline,
          _Metrics.subtitledTitle
              .merge(look.titleTextStyle)
              .copyWith(color: color),
          key: _titleLine,
        ),
        _line(
          context,
          subtitle,
          GlassTextRole.caption1,
          _Metrics.subtitle.copyWith(
            color: GlassTheme.colorsOf(context).secondaryLabel,
          ),
          key: _subtitleLine,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => BarKeys(
    items: [...widget.leading, ...widget.trailing, ?widget.titleItem],
    child: GlassTraitsOverride(
      data: GlassTraitsOverrideData(
        brightness: GlassTheme.givenStyle(context, widget.style)?.brightness,
      ),
      child: Builder(builder: _build),
    ),
  );

  Widget _build(BuildContext context) {
    final field = widget._fieldOf(context);
    final size = BarRoom.navigationSizeOf(context);
    final look = GlassTheme.resolveStyle(
      context,
      widget.style,
      GlassNavigationBarStyle(
        foregroundColor: GlassTheme.colorsOf(context).label,
        metrics: size.metrics,
      ),
    );
    final metrics = look.metrics!;
    final color = GlassDynamicColor.resolve(look.foregroundColor!, context);
    final inBar = widget.largeTitleInBar || _besideColumn && _large
        ? widget.largeTitle
        : null;
    final title = widget.title ?? widget.largeTitle;
    final largeTitle = _large && inBar == null ? widget.largeTitle : null;
    final largeScale = GlassTextScale.of(
      context,
      role: GlassTextRole.largeTitle,
    ).inRow;
    final background = look.backgroundColor;
    final link = _bar.target;
    final given = GlassBarSupplement.maybeOf(context);
    final places = given?.places ?? const <GlassBarPlace>[];
    for (final place in places) {
      place.stand(this);
    }
    final hasPageBelow = _bar.link?.hasPageBelow ?? false;
    final first = hasPageBelow ? null : given;
    final back = first?.back?.leadingIn(this);
    final inRow = widget._searchesInRow(context);
    _placeSearch(field, inRow: inRow);
    assert(
      ![...widget.leading, ...widget.trailing].any(
        (entry) => entry is GlassBarSearchItem,
      ),
      'A navigation bar takes no search item: its search is searchField.',
    );
    if (GlassTabShown.of(context)) {
      final worn = glassBarLookAt(
        context,
        look.itemStyle,
        metrics,
        glass: look.glass,
        capsuleBuilder: look.capsuleBuilder,
      );
      link.host.declare(
        link,
        GlassBarDeclaration(
          beforeBack: given?.beforeBack?.leadingIn(this),
          leading: widget.leading,
          trailing: [
            ...widget.trailing,
            if (first?.trailing?.trailingIn(this) case final item?) ...[
              if (widget.trailing.isNotEmpty) const GlassBarSpacer(),
              item,
            ],
          ],
          automaticallyImplyLeading: widget.automaticallyImplyLeading,
          leadingSupplementsBack:
              widget.leadingSupplementsBackButton || (back?.stays ?? false),
          previousPageTitle: widget.previousPageTitle,
          backButtonDisplayMode: widget.backButtonDisplayMode,
          backButtonTooltip: widget.backButtonTooltip,
          back: back,
          title: switch (title) {
            Text(:final data?) => data,
            _ => null,
          },
          titled: title != null,
          titleItem: widget.titleItem,
          titleItemWidth: widget.titleItemWidth,
          titleMenu: inBar == null ? widget.titleMenu : null,
          regularWidth:
              GlassEnvironment.of(context).horizontalSizeClass ==
              GlassSizeClass.regular,
          look: worn,
          column: glassBarColumnPartAt(context, worn),
          searchRoom: inRow ? RowSearchLayout.roomOf(active: _searchActive) : 0,
        ),
        by: this,
      );
      link.host.standsAside(link, _aside);
    } else {
      _bar.withdraw(aside: _aside);
    }
    final standalone = _bar.standalone;
    final (top: rowTop, :sides, :titles) = BarRoom.navigationRowOf(context);
    final inset = BarRoom.navigationInsetOf(context);
    final margin = BarRoom.navigationMarginOf(context);
    final below = BarRoom.sidesOf(context, inset: margin);
    final capsuleCenter = metrics.capsuleHeight / 2;
    final row = SizedBox(
      height: _rowHeight,
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          if (standalone != null)
            // Without the top padding the Duo's status cluster no longer
            // tells the bar it is the Duo's.
            MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: NavigationBarWindow(
                size: size,
                child: GlassBarView(
                  host: standalone,
                  kind: GlassBarKind.navigation,
                  sides: sides,
                ),
              ),
            ),
          if (inBar != null)
            MotionTransition(
              opacity: _itemsShown,
              blur: _rowBlur,
              translateX: link.inlineTitle.shift,
              child: CustomSingleChildLayout(
                delegate: _TitleLayout(
                  link,
                  Directionality.of(context),
                  sides: sides,
                  titles: titles,
                  inset: inset,
                  capsuleCenter: capsuleCenter,
                  beside: BarRoom.titlesBesideOf(context),
                  leads: true,
                  top: _besideColumn ? null : _Metrics.inBarTitleTop,
                ),
                child: GlassBarTitleNode(
                  link: link,
                  child: _besideColumn
                      ? _columnTitle(inBar, look, color, context)
                      : _inBarTitle(inBar, look, color, context),
                ),
              ),
            )
          else if (title != null && widget.titleItem == null)
            MotionScope(
              motion: _title,
              child: MotionTransition(
                opacity: _itemsShown,
                blur: _rowBlur,
                translateX: link.inlineTitle.shift,
                child: CustomSingleChildLayout(
                  delegate: _TitleLayout(
                    link,
                    Directionality.of(context),
                    sides: sides,
                    titles: titles,
                    inset: inset,
                    capsuleCenter: capsuleCenter,
                    beside: BarRoom.titlesBesideOf(context),
                    line: _lineStart,
                    leads: _titleLeads,
                  ),
                  child: MotionTransition(
                    opacity: link.inlineTitle.shown,
                    child: _CrampedTitleDrops(
                      link: link,
                      line: _lineStart,
                      direction: Directionality.of(context),
                      opensMenu: widget.titleMenu != null,
                      shown: _title.progressListenable,
                      child: GlassBarTitleNode(
                        link: link,
                        child: MotionTransition(
                          pose: _titleLook,
                          child: _titleBlock(
                            MotionCopy(
                              enabled:
                                  widget.title == null && largeTitle != null,
                              child: title,
                            ),
                            look,
                            color,
                            context,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (inRow)
            RowSearch(
              key: const ValueKey('search'),
              field: widget.searchField!,
              fieldKey: _searchField,
              active: _searchActive,
              sides: sides,
              shown: _rowSearched,
              turn: _turnSearch,
            ),
        ],
      ),
    );
    final lift = PageLift.maybeOf(context);
    // In a page, the row stands under the status bar.
    _reachAbove = background == null && look.backgroundBuilder == null
        ? null
        : lift == null
        ? 0
        : rowTop;
    _tellReach();
    final column = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MotionTransition(
          opacity: _rowShown,
          translateY: _rowRise,
          child: row,
        ),
        if (largeTitle != null || field != null)
          MotionTransition(
            translateY: lift == null ? null : _largeRise,
            child: Padding(
              padding: EdgeInsets.only(
                left: below.left - margin,
                right: below.right - margin,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (largeTitle != null)
                    SizedBox(
                      height: _largeHeight,
                      child: RowActionsText(
                        // Around what takes no touch, and so no action
                        // either.
                        child: _ScrollAway(
                          shift: _awayAfter(
                            field == null ? 0 : _stackedSearch.addedHeight,
                          ),
                          opacity: _largeShown,
                          child: Padding(
                            padding: EdgeInsetsDirectional.only(
                              start: margin,
                              end: margin,
                              top: _Metrics.largeTitleTop,
                            ),
                            child: Stack(
                              children: [
                                // The largest sizes' line runs past the
                                // area by its descent.
                                OverflowBox(
                                  alignment: AlignmentDirectional.topStart,
                                  maxHeight: double.infinity,
                                  child: largeScale.apply(
                                    DefaultTextStyle(
                                      style: largeScale.resolve(
                                        _Metrics.largeTitle
                                            .merge(look.largeTitleTextStyle)
                                            .copyWith(color: color),
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      child: Semantics(
                                        header: true,
                                        child: largeTitle,
                                      ),
                                    ),
                                  ),
                                ),
                                if (widget.largeSubtitle case final line?)
                                  PositionedDirectional(
                                    top: _Metrics.largeSubtitleTopAt(
                                      GlassTextScale.of(context),
                                    ),
                                    start: 0,
                                    end: 0,
                                    child: _largeSubtitle(line, context),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (field != null)
                    StackedSearch(
                      field: field,
                      fieldKey: _searchField,
                      metrics: _stackedSearch,
                      active: _searchActive,
                      turn: _turnSearch,
                      supplied: widget.searchField == null,
                      offset: _offset,
                      travel: _rowHeight + _largeHeight,
                      lift: _fieldLift,
                      fade: _fade,
                    ),
                ],
              ),
            ),
          ),
      ],
    );
    return BackedBar(
      edge: AxisDirection.up,
      color: background == null
          ? null
          : GlassDynamicColor.resolve(background, context),
      builder: look.backgroundBuilder,
      reach: _reach,
      shown: _rowShown,
      child: column,
    );
  }
}

abstract final class _Metrics() {
  /// The space between the top of the large title area and its text.
  static const double largeTitleTop = 3.67;

  // A large title in the bar (UIKit `.inline`, bars passport recheck): its
  // top below the row's top, and its size at the accessibility sizes.
  static const double inBarTitleTop = 11.67;
  static const double inBarTitleMax = 38;

  // A large title in the row beside iPhone Duo's column: its size, and at the
  // accessibility sizes (fold passport, "Tabs of navigation controllers", iOS
  // 27.2 simulator).
  static const columnTitle = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );
  static const double columnTitleMax = 32;

  /// The inline title: UIKit's headline, 17 points semibold, in the line
  /// box UIKit's bar labels lay out in.
  static const title = TextStyle(height: 1.2);

  /// The inline title over a subtitle: a subheadline, 15 points, in
  /// semibold, and the subtitle a caption, 12 points regular (bars passport,
  /// 27.2).
  static const subtitledTitle = TextStyle(
    fontWeight: FontWeight.w600,
    height: 18.33 / 15,
  );
  static const subtitle = TextStyle(height: 14.67 / 12);

  /// The large subtitle: a small caption, 11 points, in medium, 13.33 tall,
  /// its top 38.33 below the large title's (bars passport, iOS 27.2
  /// simulator).
  static const largeSubtitle = TextStyle(
    fontWeight: FontWeight.w500,
    height: 13.33 / 11,
  );
  static double largeSubtitleTopAt(GlassTextScale scale) =>
      38.33 + _growth(GlassTextRole.largeTitle, scale);

  /// The height a large title adds under the row: 52 points up to the extra
  /// large setting, where the title is 36 points, then 52.33, 54, 58, 61.67,
  /// 65.67, 69.33 and 73 at the settings above it.
  ///
  /// Measured on the iOS 27.3 simulator at each of the twelve settings; the
  /// line through the title's size gives each to the device pixel, up to which
  /// what it adds to the 52 points is rounded.
  static double largeTitleHeightAt(GlassTextScale? scale, double pixelRatio) {
    const least = 52.0;
    const role = GlassTextRole.largeTitle;
    final size = scale == null ? role.size : role.sizeFor(scale.scaler);
    final more = math.max(0, 16 + 0.95 * size - least).toDouble();
    return least + upToDevicePixels(more, pixelRatio);
  }

  /// The height of a large title with a subtitle: 71.33 points (bars passport,
  /// "Static layout and the 27.x API"), and as much more as their two lines
  /// grow by at another text size, which is not measured: NEAR.
  static double subtitledLargeTitleHeightAt(GlassTextScale? scale) =>
      71.33 +
      _growth(GlassTextRole.largeTitle, scale) +
      _growth(GlassTextRole.caption2, scale);

  static double _growth(GlassTextRole role, GlassTextScale? scale) =>
      scale == null ? 0 : role.lineHeightFor(scale.scaler) - role.lineHeight;

  /// The large title: 34 points bold, a font of its own, not the large
  /// title text style, which is regular (typography passport).
  static const largeTitle = TextStyle(
    fontSize: 34,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );
}

/// Lays the inline title out as UIKit does: on the bar's center, on the
