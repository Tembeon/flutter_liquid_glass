import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/widgets/controls/badge.dart';
import 'package:apple_liquid_glass/src/widgets/controls/search_field.dart';
import 'package:apple_liquid_glass/src/widgets/controls/search_glyphs.dart';
import 'package:apple_liquid_glass/src/widgets/controls/selector_glass.dart';
import 'package:apple_liquid_glass/src/widgets/controls/state_colors.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_entry.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_room.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome_content_scroll.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/search_host.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

part 'package:apple_liquid_glass/src/widgets/navigation/tab_bar.style.g.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/tab_bar_accessory.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/tab_bar_action.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/tab_bar_circle.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/tab_bar_look.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/tab_bar_minimize.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/tab_bar_render.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/tab_bar_search.dart';

/// One tab of a [GlassTabBar], or a row of a `GlassTabSidebar`.
///
/// UIKit: `UITabBarItem`, `UITab`. SwiftUI: `Tab`. Flutter:
/// `NavigationDestination`.
///
/// See also:
///
///  * [GlassTabBar] and `GlassTabSidebar`, which show destinations.
///  * `GlassTab`, a destination with its page.
@immutable
base class const GlassTabDestination({
  /// The tab's glyph, 24 points by default, 20 beside the title of a wide
  /// bar.
  ///
  /// Measured on the iOS 27.2 simulator: the 20 of a wide bar (tab bar
  /// passport, "Landscape on the iPhone"). Source not recorded: the 24.
  required final Widget icon,

  /// The tab's title.
  required final Widget label,

  /// The glyph the tab shows inside the selection lens (UIKit `selectedImage`),
  /// or null for [icon].
  ///
  /// The bar builds each tab several times at once, so neither glyph may carry
  /// a `GlobalKey` or state that has to be unique.
  final Widget? selectedIcon,

  /// A mark at the top trailing corner of the glyph, or over the end of a wide
  /// bar's title, usually a [GlassBadge].
  ///
  /// NEAR: by the glyph its placement is by eye.
  ///
  /// Measured on the iOS 27.2 simulator: the placement on a wide bar's title
  /// (tab bar passport, "Landscape on the iPhone").
  final Widget? badge,

  /// Whether the tab can be selected.
  ///
  /// A disabled tab draws as an enabled one, and a finger on it swells the bar
  /// without moving the lens.
  ///
  /// Measured on an iPhone 16 Pro (tab bar passport, "Disabled item").
  final bool enabled = true,

  /// What accessibility reads for the tab; null reads the text of its
  /// label: a [Text]'s, or an `Icon`'s semantic label.
  final String? semanticLabel,

  /// What tells the tab apart across changes of the destinations, or null to
  /// tell it by its position.
  ///
  /// A change inside `withSpring` runs as UIKit's `setTabs(_:animated:)` does,
  /// whatever spring it gives: the tabs, the lens and the bar move on a
  /// critically damped 0.3 s spring, a new tab grows out of where the tab
  /// before it stood as it fades in, and a removed one fades on a 0.2 s spring
  /// onto the place of the tab after it ([RawGlassSelector.itemKeys]).
  ///
  /// Fitted to iOS 27.2 simulator frames (tab bar passport, "Hiding, tabs,
  /// prominence and badges").
  final String? id,

  /// Whether a tab sidebar stands the tab's row at its end, below the
  /// others, as an account tab stands; a tab bar keeps the tabs' order.
  final bool atSidebarEnd = false,

  /// Whether a tab bar draws the tab in a glass circle of its own at the
  /// trailing side instead of among the others, as UIKit's
  /// `prominentTabIdentifier` and SwiftUI's prominent tab role do: 62 points
  /// across, where a search tab's circle stands.
  ///
  /// Selected, it tints its glyph and the bar's lens fades out over 0.25 s;
  /// unselected, its glyph takes the label color. One tab at most; a bar with
  /// one has no search tab or action. It minimizes and carries a
  /// [GlassTabBar.bottomAccessory] as a search tab's circle does: minimized,
  /// it shrinks to the minimized bar's size at the trailing end with an
  /// inline accessory 14 points between the two circles. Under a bottom
  /// accessory the bar spans the room beside the circle whatever its tabs, two
  /// tabs of 141 points in 290 on a 402 point phone. Its circle comes and goes
  /// as [TabCircleMotion] says, the bar's tabs moving with it inside an
  /// animation (`withSpring`).
  ///
  /// Measured on the iOS 27.2 simulator (tab bar passport, "Hiding, tabs,
  /// prominence and badges").
  final bool prominent = false,
}) {
  /// Creates a tab showing [icon] over [label].
  this;
}

/// The look of a [GlassTabBar], like Flutter's `ButtonStyle`.
///
/// [backgroundColor] and [thumbColor] are resolved against the bar's
/// states, [foregroundColor] and [textStyle] against each tab's, which
/// include [WidgetState.selected] inside the lens. A bar looks a field up
/// in its own style, then in the theme's, then in its defaults, state by
/// state: a property that gives null for a state leaves that state to the
/// next one.
///
/// See also:
///
///  * [GlassTabBar], which wears it.
///  * `GlassTabSidebarStyle`, the style of the tab sidebar.
@immutable
class const GlassTabBarStyle({
  /// A tint over the bar's glass (UIKit `barTintColor`); none by default.
  final WidgetStateProperty<Color?>? backgroundColor,

  /// The resting lens under the selected tab; [GlassTabBar.thumb] by
  /// default.
  final WidgetStateProperty<Color?>? thumbColor,

  /// The color of a tab's glyph and title: inside the lens the theme's
  /// primary color, else [GlassTabBar.selected]; outside it
  /// [GlassTabBar.unselected]; by default.
  final WidgetStateProperty<Color?>? foregroundColor,

  /// The text style of a tab's title: 10 points, medium, and semibold inside
  /// the lens, by default; beside the glyph of a wide bar 12 points regular,
  /// and semibold inside the lens. Both keep their size at every text size
  /// and under an app's text theme, as UIKit draws them in its own font.
  ///
  /// Measured (tab bar passport, "Geometry and look" and "Landscape on the
  /// iPhone").
  final WidgetStateProperty<TextStyle?>? textStyle,

  /// The ring inside a tab focused from the keyboard; null derives it from
  /// systemBlue as Flutter's Cupertino controls do, and a transparent color
  /// draws none.
  final Color? focusColor,

  /// What a mouse over a tab adds to its colors; null for the wash of a
  /// glass body at half a press's strength, and a transparent color shows
  /// none.
  final Color? hoverColor,

  /// The bar's geometry: its height, insets, tab slots, circles and search
  /// field; null for the window's, [GlassTabBarMetrics.compact] or
  /// [GlassTabBarMetrics.wide] ([GlassTabBar.metricsOf]).
  ///
  /// A scaffold that floats the bar lays its pages out by it, and a [builder]
  /// lays out by it too.
  ///
  /// Fidelity. Only the window's metrics are measured; others move by the
  /// same laws ([GlassTabBarMetrics]).
  final GlassTabBarMetrics? metrics,

  /// Builds the bar's look in place of the default one; the bar then ignores
  /// [thumbColor], and [backgroundColor] still tints the minimized circle and
  /// the bottom accessory.
  ///
  /// Null leaves it to the theme's builder, then the default look.
  final GlassSelectorBuilder? builder,
}) extends GlassStyle<GlassTabBarStyle> with _$GlassTabBarStyle {
  /// Creates a style.
  this;
}

/// Where a tab bar's bottom accessory stands.
///
/// UIKit: `UITabAccessory.Environment`. SwiftUI:
/// `TabViewBottomAccessoryPlacement`.
enum GlassTabAccessoryPlacement() {
  /// Above the expanded bar, across the bar group.
  expanded,

  /// Beside the minimized bar's circle.
  inline,
}

/// Live geometry and motion state given to [GlassTabBar.trailingBuilder].
@immutable
final class const GlassTabBarTrailingDetails({
  /// How far the bar has minimized into its circle: 0 expanded, 1 minimized.
  required final ValueListenable<double> minimized,

  /// The metrics the tab bar lays out by.
  required final GlassTabBarMetrics metrics,
}) {
  /// Creates trailing slot details.
  this;
}

/// Builds a custom trailing circle beside a [GlassTabBar], participating in
/// the bar's `GlassGroup`, minimize shrink, and inline accessory layout.
typedef GlassTabBarTrailingBuilder = Widget Function(
  BuildContext context,
  GlassTabBarTrailingDetails details,
);

/// Live frame and placement given to [GlassTabBar.accessoryBuilder].
@immutable
final class const GlassTabBarAccessoryDetails({
  /// The animated glass frame of the accessory (expanded above the bar or
  /// inline beside the minimized circle).
  required final ValueListenable<GlassFrame> frame,

  /// Whether the accessory is currently heading for expanded or inline.
  required final ValueListenable<GlassTabAccessoryPlacement> placement,

  /// The [GlassTabBar.bottomAccessory] widget.
  required final Widget child,
}) {
  /// Creates accessory slot details.
  this;
}

/// Builds the surface/chrome of [GlassTabBar.bottomAccessory].
typedef GlassTabBarAccessoryBuilder = Widget Function(
  BuildContext context,
  GlassTabBarAccessoryDetails details,
);

/// An iOS 27 tab bar: two to five tabs on a floating glass bar, the
/// selected one under a lens.
///
/// UIKit: `UITabBar`. SwiftUI: `TabView`. Flutter: `NavigationBar`,
/// `CupertinoTabBar`.
///
/// Pass one [GlassTabDestination] per tab, the selected index as
/// [selectedIndex], and set it again in [onDestinationSelected]; a bar
/// whose [selectedIndex] does not follow returns to it, and a null
/// [onDestinationSelected] disables the bar. Put it in a
/// `GlassTabScaffold` as its `tabBar`: the scaffold floats it over the
/// screen's bottom and shows the selected tab's page; an app that keeps
/// its tabs' pages itself floats it with a `GlassFloatingTabBar`.
/// [minimizeBehavior], [bottomAccessory], [searchController] and [action]
/// add the minimized circle, an accessory such as a mini player, a search
/// tab and an action's circle.
///
/// ```dart
/// GlassTabBar(
///   destinations: const [
///     GlassTabDestination(
///       icon: Icon(CupertinoIcons.house),
///       label: Text('Home'),
///     ),
///     GlassTabDestination(
///       icon: Icon(CupertinoIcons.gear),
///       label: Text('Settings'),
///     ),
///   ],
///   selectedIndex: tab,
///   onDestinationSelected: (index) => setState(() => tab = index),
/// )
/// ```
///
/// The bar, the search circle and the accessory are [GlassSurface]s:
/// liquid glass on the liquid renderer, blurred and lit glass on the fake
/// renderer, and a translucent fill with a hairline rim on the flat
/// renderer, which also draws when no `GlassScope` is above. The lens is
/// an opaque platter at rest on every renderer; while a finger drags it,
/// the liquid and fake renderers turn it into glass, and the flat renderer
/// fades the platter and gives it a rim.
///
/// The bar lays out by the record [metricsOf] gives for its window. On a phone
/// it is 62 points tall whatever its titles say, each title under its glyph. A
/// bar of four or more tabs, or one with a [bottomAccessory], a
/// [searchController] or a three tab bar with an [action], spans the width it
/// is given and its tabs adapt inside it: to the iPhone's even slots while the
/// titles fit, then to slots as wide as each title asks. A bar of two or three
/// tabs is as wide as its widest title asks, up to the width it is given, as
/// UIKit's is, and stands at the middle of a wider box. Where the window is
/// regular across or short and the bar has 568 points or more, as an iPhone in
/// landscape or an iPad, the bar lays out wide: 44 points tall, each 12 point
/// title beside its glyph, as wide as its tabs at the middle; with an
/// accessory, a search tab or an action, one group at most 640 wide whose tabs
/// share the bar. A title stays on one line at its size; one too wide for its
/// room (in the compact bar its button less 21.72 points, in the wide bar what
/// its button leaves beside the glyph) draws its glyphs closer by the least of
/// up to 1.2 points that fits, and where even 1.2 does not, ends in an
/// ellipsis; the text size and Bold Text change neither the titles nor the bar.
/// Its motion is [RawGlassSelector]'s with a [TabBarSelectorLayout]: the
/// bar swells and drifts under the finger, a glow follows it, and a dragged
/// lens carries a selected copy of the tabs under it. [onDestinationSelected]
/// runs on every selection, the selected tab's included: a tap on it, Space,
/// Enter or an accessibility tap reselects it, where an app scrolls the tab's
/// content to the top.
///
/// With a [minimizeBehavior] that minimizes, the bar follows the scroll
/// view of its page's [GlassContentScroll] with UIKit's scroll-away
/// interaction of the floating tab bar: a user's scroll of 64 points
/// shrinks it into a 48 point circle that keeps its selected tab's glyph,
/// 7 points inside the bar's leading side (a wide bar's 44 point circle
/// flush with its group's leading end), in one liquid morph (damping
/// 0.8, response 0.3); the circle stays the same bar throughout, so the
/// morph turns around from wherever it is. A finger on the circle lifts it
/// to 64 points; lifted in place, however late, the finger expands the bar
/// and selects nothing; moved 4 points along the bar, it expands the bar
/// and carries the lens, and the tab under it on the lift is selected, as
/// on the expanded bar. The content's top end or a scroll past its far end
/// also expands it.
///
/// A [bottomAccessory] stands on its own glass 48 points tall, 8 points
/// above the bar across the bar group, its content inset 16 points at the
/// sides and 8 at the top and bottom; while the bar is minimized it stands
/// level with the circle, 14 points beside it. It travels there along the
/// bar first and up after, and back up first and along after, the second
/// axis 0.05 s late. A scroll's hint scales the accessory with the bar, as
/// one group. [accessoryPlacementOf] tells its content which place it
/// heads for, flipping as the transition starts.
///
/// Focused from the keyboard, a tab draws Flutter's Cupertino focus ring
/// inside its slot, and a mouse over a tab washes its slot as a glass
/// body's hover does; the search circle shows both on its glass, as a
/// glass button does.
///
/// Fidelity. From UIKit's code: how the bar sizes itself and when it lays out
/// wide (tab bar passport, "Geometry and look"), and the trigger and morph of
/// the minimize (tab bar minimize passport, "Trigger" and "Motion"). Fitted to
/// iPhone 16 Pro frames: the accessory's travel and a finger on the circle (tab
/// bar minimize passport, "Motion" and "A finger on the circle"). Measured: the
/// sizes of the bar, the circle and the accessory (tab bar passport, "Geometry
/// and look" and "Landscape on the iPhone"; tab bar minimize passport,
/// "Geometry"). NEAR: a title's tightening adds to the font's own tracking and
/// keeps its pair kerning, which iOS turns off; only a [Text] with a plain
/// string tightens. NEAR: a wide bar with no accessory, search tab or action
/// centres the content of each tab, where iOS puts the glyph 3 points nearer
/// the leading edge. Not measured: a wide bar searching without the focus; the
/// focus ring and the hover response, which are approximations of the platform.
/// Not ported: in a sheet that ends above the home indicator UIKit gives the
/// bar smaller minimums, 18 at the sides and 13 below. In a sheet that reaches
/// the screen's bottom, as every iPhone sheet does, it places the bar as
/// outside one.
///
/// See also:
///
///  * `GlassTabScaffold`, which floats it over the tabs' pages.
///  * `GlassFloatingTabBar`, which floats it over pages an app keeps.
///  * `GlassTabSidebar`, the same destinations in a sidebar.
///  * [RawGlassSelector], whose motion it has.
class const GlassTabBar({
  /// The tabs, two to five.
  required final List<GlassTabDestination> destinations,

  /// The selected tab, clamped to [destinations].
  required final int selectedIndex,

  /// Called with the tab the user selects or reselects; null disables the bar.
  ///
  /// A bar whose [selectedIndex] does not follow returns to it.
  required final ValueChanged<int>? onDestinationSelected,

  /// The look, over the theme's and the bar's defaults.
  final GlassTabBarStyle? style,

  /// Where the bar writes its states, or null for its own.
  final WidgetStatesController? statesController,

  /// The bar's focus node, or null for its own.
  final FocusNode? focusNode,

  /// Whether the bar takes focus when it first appears.
  final bool autofocus = false,

  /// What accessibility reads for the bar as a whole.
  final String? semanticLabel,

  /// When the bar minimizes as the content under it scrolls;
  /// [GlassTabBarMinimizeBehavior.automatic] does not minimize, as an
  /// iPhone tab bar that does not opt in.
  final GlassTabBarMinimizeBehavior minimizeBehavior =
      GlassTabBarMinimizeBehavior.automatic,

  /// The content of the glass accessory above the bar (UIKit
  /// `bottomAccessory`, SwiftUI `tabViewBottomAccessory`), or null.
  ///
  /// Set or taken away on a bar that minimizes or has a search tab, the
  /// accessory's glass and content materialize, or dematerialize, over 0.3 s,
  /// easing in and out, as UIKit's `setBottomAccessory(_:animated:)` runs; on
  /// any other bar it comes and goes at once.
  ///
  /// From UIKit's code: the animation as it runs on the iOS 27.2 simulator (tab
  /// bar minimize passport, "Bottom accessory insert and remove").
  final Widget? bottomAccessory,

  /// Customizes the chrome and surface of [bottomAccessory], or null for the
  /// default glass capsule.
  final GlassTabBarAccessoryBuilder? accessoryBuilder,

  /// The search of the bar's search tab, or null for a bar without one.
  ///
  /// UIKit: a `UISearchTab` that `automaticallyActivatesSearch`. SwiftUI:
  /// `Tab(role: .search)`.
  ///
  /// The search tab is a glass circle 62 points across at the trailing side,
  /// the bar at the leading one, both 21 points from the sides and the bottom;
  /// on a wide bar ([metricsOf]) a 44 point circle 8 after the bar, the two one
  /// group at most 640 wide at the middle. Opening the search (a tap on the
  /// circle) turns the bar into the minimized bar's circle, 48 points across
  /// holding the selected tab's glyph, and the search circle into a search
  /// field beside it, on UIKit's liquid morph (damping 0.8, response 0.3); the
  /// field takes the focus 0.16 s after the tap and, once the keyboard starts
  /// to rise, rises above it with a close button on a critically damped spring
  /// of response 0.3, while the tab circle fades under the keyboard. The close
  /// button or Escape clears the query and ends the focus; the field falls
  /// straight back. A tap on the tab circle closes the search, and the bar
  /// turns back, clearing the query; it takes the tap while the morph into the
  /// field still runs, which turns around with its velocity, until the close
  /// button shows. The search circle takes no tap until the morph back has
  /// settled, as UIKit's. The bar lays itself out over the screen's bottom: in
  /// a `GlassTabScaffold` it does by itself.
  ///
  /// It minimizes and carries a [bottomAccessory] as a bar without one does:
  /// minimized, the search circle shrinks to the minimized bar's size at the
  /// trailing end, mirroring the bar's circle, and the accessory stands between
  /// the two, 14 points from each; a search opened from there leaves the bar's
  /// circle in place. While the search is open the scroll does not minimize the
  /// bar, and the accessory stands 8 points above the tab circle, from its
  /// leading edge to as far inside the group's trailing end, where the keyboard
  /// covers it.
  ///
  /// Fitted to iPhone 16 Pro frames: the springs and delays of the morph and of
  /// the focus (search tab bar passport, "Spec"). Measured on the iOS 27.2
  /// simulator: the search of a bar with an accessory (search tab bar passport,
  /// "Search with bottomAccessory, landscape, and iPad").
  final GlassSearchController? searchController,

  /// The action of a glass circle 62 points across at the trailing side, 44
  /// beside a wide bar, or null for none.
  ///
  /// It stands where a search tab's circle does: the bar at the leading
  /// side and the circle at the trailing one, 8 points apart at the least,
  /// both 21 points from the sides and the bottom in a `GlassTabScaffold`
  /// or a `GlassFloatingTabBar`. The bar and the circle are one
  /// glass group. The circle is a glass button: Space and Enter press it,
  /// and it shows the focus ring and the hover on its glass. A bar with an
  /// action does not minimize, and has no [searchController] or
  /// [bottomAccessory]. Not measured: UIKit has no such circle, so its
  /// glyph's size and color are a tab's.
  ///
  /// Measured: the circle's place and size, a search tab's (search tab bar
  /// passport, "Spec").
  final GlassTabBarAction? action,

  /// Builds a custom trailing circle beside the bar, sharing the same
  /// `GlassGroup`, minimize shrink (62 to 48 pt), and inline accessory layout
  /// as a prominent tab or action circle.
  final GlassTabBarTrailingBuilder? trailingBuilder,
  super.key,
}) extends StatelessWidget {
  /// Creates a tab bar showing [selectedIndex] selected.
  this
    : assert(
        action == null || (searchController == null && trailingBuilder == null),
        'A tab bar with an action has no search tab or trailingBuilder.',
      ),
      assert(
        trailingBuilder == null || searchController == null,
        'A tab bar with a trailingBuilder has no search tab.',
      );

  /// Where the bottom accessory around [context] stands.
  static GlassTabAccessoryPlacement accessoryPlacementOf(
    BuildContext context,
  ) =>
      context
          .dependOnInheritedWidgetOfExactType<_AccessoryScope>()
          ?.notifier
          ?.value ??
      GlassTabAccessoryPlacement.expanded;

  /// The height of the bar group laid out by [metrics]: the bar and, with
  /// [accessory], the accessory above it.
  static double groupHeight(
    GlassTabBarMetrics metrics, {
    required bool accessory,
  }) =>
      metrics.height +
      (accessory
          ? TabBarLayout.accessoryGap + TabBarLayout.accessoryHeight
          : 0);

  /// UITabBar's resting lens: what UIKit's color matrices make of the
  /// measured bar under the selection, over a plain page.
  ///
  /// Measured (tab bar passport, "Geometry and look").
  static const thumb = GlassDynamicColor.withBrightness(
    color: Color(0x13000000),
    darkColor: Color(0xAF000000),
  );

  /// The tabs outside the lens: UIKit's vibrant glyph color over the measured
  /// bar.
  ///
  /// Measured on an iPhone 16 Pro (tab bar passport, "Geometry and look").
  static const unselected = GlassDynamicColor.withBrightness(
    color: Color(0xFF0D0D0D),
    darkColor: Color(0xFFFAFAFA),
  );

  /// The tabs inside the lens without a primary color: UIKit's tint over the
  /// measured bar; under Increase Contrast the tint's own variant, the one
  /// thing the bar changes there.
  ///
  /// Measured on an iPhone 16 Pro (tab bar passport, "Geometry and look"), and
  /// under Increase Contrast on the iOS 27.2 simulator (tab bar passport,
  /// "Minimize moments, sheet variants, IC and text size").
  static const selected = GlassDynamicColor.withBrightnessAndContrast(
    color: Color(0xFF0082FC),
    darkColor: Color(0xFF0397FF),
    highContrastColor: Color(0xFF1E6EF4),
    darkHighContrastColor: Color(0xFF5CB8FF),
  );

  /// A title under its glyph: 10 points, no text style's size, at every
  /// text size (tab bar passport, "Recheck").
  static const _title = TextStyle(fontSize: 10, fontWeight: FontWeight.w500);
  static const _selectedTitle = TextStyle(
    fontSize: 10,
    fontWeight: FontWeight.w600,
  );

  /// A title beside its glyph, in a wide bar: 12 points, no text style's
  /// size, at every text size (tab bar passport).
  static const _wideTitle = TextStyle(fontSize: 12);
  static const _wideSelectedTitle = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
  );

  /// The record a tab bar at [context] lays itself out by: [style]'s
  /// metrics, else the theme's ([GlassTabBarStyle.metrics]), else the
  /// window's: wide where the window is regular across, or compact up and
  /// down and at least [GlassTabBarMetrics.wideFrom] wide, compact
  /// elsewhere.
  static GlassTabBarMetrics metricsOf(
    BuildContext context, {
    GlassTabBarStyle? style,
  }) =>
      style?.metrics ??
      GlassTheme.styleOf<GlassTabBarStyle>(context)?.metrics ??
      GlassTabBarMetrics.of(
        GlassEnvironment.of(context),
        MediaQuery.sizeOf(context).width,
      );

  /// A style from plain colors, text styles and metrics; a null value
  /// leaves the field to the theme, then the default.
  static GlassTabBarStyle styleFrom({
    Color? backgroundColor,
    Color? thumbColor,
    Color? foregroundColor,
    Color? selectedForegroundColor,
    TextStyle? textStyle,
    TextStyle? selectedTextStyle,
    GlassTabBarMetrics? metrics,
  }) => GlassTabBarStyle(
    backgroundColor: GlassStyle.allOrNull(backgroundColor),
    thumbColor: GlassStyle.allOrNull(thumbColor),
    foregroundColor: foregroundColor == null && selectedForegroundColor == null
        ? null
        : WidgetStateMapper<Color?>({
            WidgetState.selected: selectedForegroundColor,
            WidgetState.any: foregroundColor,
          }),
    textStyle: textStyle == null && selectedTextStyle == null
        ? null
        : WidgetStateMapper<TextStyle?>({
            WidgetState.selected: selectedTextStyle,
            WidgetState.any: textStyle,
          }),
    metrics: metrics,
  );

  GlassTabBarStyle _defaults(
    BuildContext context,
    GlassTabBarMetrics metrics,
  ) => GlassTabBarStyle(
    thumbColor: const WidgetStatePropertyAll(thumb),
    foregroundColor: WidgetStateMapper<Color?>({
      WidgetState.selected: GlassTheme.tintOf(context, fallback: selected),
      WidgetState.any: unselected,
    }),
    textStyle: metrics.titlesBeside
        ? const WidgetStateMapper<TextStyle?>({
            WidgetState.selected: _wideSelectedTitle,
            WidgetState.any: _wideTitle,
          })
        : const WidgetStateMapper<TextStyle?>({
            WidgetState.selected: _selectedTitle,
            WidgetState.any: _title,
          }),
  );

  @override
  Widget build(BuildContext context) => _TabBarRoot(bar: this);

  // The bar's build under its root, whose [selector] key moves the selector,
  // with its lens, focus and motion, between the hosts a change of the bar's
  // accessory, minimize behavior or trailing picks.
  Widget _build(BuildContext context, GlobalKey selector) {
    final metrics = metricsOf(context, style: style);
    final look = GlassTheme.resolveStyle(
      context,
      style,
      _defaults(context, metrics),
    );
    final prominent = destinations.indexWhere((tab) => tab.prominent);
    assert(
      destinations.where((tab) => tab.prominent).length <= 1 &&
          (prominent < 0 ||
              (action == null &&
                  searchController == null &&
                  trailingBuilder == null)),
      'One prominent tab at most, in a bar without a search tab, action, or '
      'trailingBuilder.',
    );
    final onDestination = onDestinationSelected;
    // The bar shows the tabs but a prominent one, which its circle shows.
    final tabs = prominent < 0
        ? destinations
        : [
            ...destinations.take(prominent),
            ...destinations.skip(prominent + 1),
          ];
    int toBar(int index) =>
        prominent >= 0 && index > prominent ? index - 1 : index;
    int fromBar(int index) =>
        prominent >= 0 && index >= prominent ? index + 1 : index;
    final onSelected = onDestination == null
        ? null
        : (int index) => onDestination(fromBar(index));
    final barSelection = selectedIndex == prominent
        ? null
        : toBar(selectedIndex);
    Widget bar(GlassSelectorCollapse? collapse, {required TabBarHost host}) =>
        RawGlassSelector(
          key: selector,
          layout: TabBarSelectorLayout(
            spans: collapse != null,
            host: host,
            metrics: metrics,
          ),
          collapse: collapse,
          itemCount: tabs.length,
          itemKeys: [
            for (final (i, destination) in tabs.indexed)
              if (destination.id == null) (null, i) else (destination.id, null),
          ],
          selectedIndex: barSelection,
          onChanged: onSelected,
          onReselected: onSelected,
          disabledItems: {
            for (var i = 0; i < tabs.length; i++)
              if (!tabs[i].enabled) i,
          },
          statesController: statesController,
          focusNode: focusNode,
          autofocus: autofocus,
          semanticLabel: semanticLabel,
          itemLabels: [
            for (final destination in tabs)
              destination.semanticLabel ?? glassLabelTextOf(destination.label),
          ],
          itemBuilder: (context, item) => _TabContent(
            destination: tabs[item.index],
            metrics: metrics,
            look: look,
            states: item.states,
            morph: collapse?.morph,
          ),
          builder:
              look.builder ??
              (context, details) => Stack(
                children: [
                  Positioned.fill(
                    child: GlassSelectorBody(
                      details: details,
                      role: GlassRole.bar,
                      color: look.backgroundColor?.resolve(details.states),
                    ),
                  ),
                  details.items(
                    lens: GlassSelectorLens(
                      details: details,
                      color: look.thumbColor?.resolve(details.states),
                    ),
                  ),
                ],
              ),
        );
    final accessory = bottomAccessory;
    final search = searchController;
    final alone =
        search == null && !minimizeBehavior.minimizes && accessory == null;
    final trailing = trailingBuilder;
    Widget? circleFor(ValueListenable<double> minimized) => switch (trailing) {
      final builder? => Builder(
        builder: (context) => builder(
          context,
          GlassTabBarTrailingDetails(minimized: minimized, metrics: metrics),
        ),
      ),
      null => switch (action) {
        final action? => _ActionCircle(action: action, metrics: metrics),
        null when prominent >= 0 => _ProminentCircle(
          destination: destinations[prominent],
          selected: selectedIndex == prominent,
          metrics: metrics,
          onPressed: onDestination == null
              ? null
              : () => onDestination(prominent),
        ),
        null => null,
      },
    };
    if (alone) {
      final circle = circleFor(_alwaysZero);
      return _CircleTabBar(
        circle: circle,
        metrics: metrics,
        bar: bar(
          null,
          host: circle == null ? TabBarHost.none : TabBarHost.circle,
        ),
      );
    }
    return _MinimizingBar(
      behavior: minimizeBehavior,
      accessory: accessory,
      accessoryBuilder: accessoryBuilder,
      search: search,
      circleBuilder: trailing != null || action != null || prominent >= 0
          ? circleFor
          : null,
      metrics: metrics,
      look: look,
      bar: bar,
    );
  }
}

final ValueNotifier<double> _alwaysZero = ValueNotifier<double>(0);

class const _TabBarRoot({required final GlassTabBar bar})
    extends StatefulWidget {
  @override
  State<_TabBarRoot> createState() => _TabBarRootState();
}

class _TabBarRootState() extends State<_TabBarRoot> {
  final _selector = GlobalKey(debugLabel: 'GlassTabBar selector');

  @override
  Widget build(BuildContext context) => widget.bar._build(context, _selector);
}
