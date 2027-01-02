import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/src/foundation/heard_in_frame.dart';
import 'package:apple_liquid_glass/src/motion_laws/bar_column.dart';
import 'package:apple_liquid_glass/src/motion_laws/search_motion.dart';
import 'package:apple_liquid_glass/src/widgets/controls/search_field.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_background.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_entry.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_navigators.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_parts.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_room.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome_page_scaffold.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/foundation.dart' show Glass, GlassBarMetrics;

part 'package:apple_liquid_glass/src/widgets/navigation/toolbar.style.g.dart';

/// The look of a [GlassToolbar].
///
/// See also:
///
///  * [GlassToolbar], which wears it.
///  * [GlassBarItemStyle], the look of the toolbar's items.
///  * `GlassNavigationBarStyle`, the style of the navigation bar.
@immutable
final class const GlassToolbarStyle({
  /// Whether the toolbar draws as it does in light or in dark, whatever its
  /// page does: its items and their glass, its search field and its menus
  /// (SwiftUI `toolbarColorScheme`); the page's by default.
  final Brightness? brightness,

  /// A fill behind the toolbar, from the bottom of the page to 10 points above
  /// its capsules (UIKit `backgroundColor` of the toolbar's appearance); none
  /// by default, as iOS 27's toolbar floats over the content.
  ///
  /// The toolbar is that much taller with a background, and the page pads its
  /// content by it. Where its items all stand in iPhone Duo's column of bars it
  /// draws none.
  ///
  /// NEAR: how far it reaches above the capsules is iOS 27's layout of the
  /// toolbar, and not read from a filled one.
  final Color? backgroundColor,

  /// Draws the background of the toolbar, over the content and under the
  /// capsules; null draws [backgroundColor], a [GlassBarBackground].
  ///
  /// The box it is given is that of [backgroundColor].
  /// [GlassBarBackgroundDetails.scrolledUnder] tells the builder whether the
  /// content goes on under the toolbar.
  final GlassBarBackgroundBuilder? backgroundBuilder,

  /// The look of the toolbar's items and of its search's close button.
  final GlassBarItemStyle? itemStyle,

  /// The geometry of the toolbar's capsules and buttons; null for iOS's,
  /// [GlassBarMetrics.toolbar], or [GlassBarMetrics.compactToolbar] in a window
  /// compact in height ([GlassToolbar.metricsOf]).
  ///
  /// The toolbar is as tall as their [GlassBarMetrics.capsuleHeight], which
  /// the page lays its content out by.
  ///
  /// Fidelity. Only iOS's metrics are measured.
  final GlassBarMetrics? metrics,

  /// The glass of the toolbar's capsules; regular by default. Its tint fills
  /// every capsule, as SwiftUI's `toolbarBackground` does; a prominent
  /// item's capsule keeps its own tint on the same glass.
  final Glass? glass,

  /// Draws the body of each capsule in the place of its glass; null draws
  /// [glass], a [GlassBarCapsule].
  ///
  /// The toolbar moves the body as it moves its glass, and
  /// [GlassBarMetrics.capsuleCornerRadius] of [metrics] gives its corners. An
  /// item that stands on no glass ([GlassBarItem.sharesBackground]) gets none.
  final GlassBarCapsuleBuilder? capsuleBuilder,
}) extends GlassStyle<GlassToolbarStyle> with _$GlassToolbarStyle {
  /// Creates a style.
  this;
}

/// An iOS 27 toolbar: glass capsules floating over the bottom of the
/// screen.
///
/// UIKit: `UIToolbar` with `toolbarItems`. SwiftUI: `toolbar` with
/// `ToolbarItem(placement: .bottomBar)`. Flutter: a bottom bar of
/// `CupertinoButton`s.
///
/// The [items] stand in capsules 48 points tall, adjacent icons sharing one, a
/// [GlassBarSpacer.flexible] where UIKit puts its flexible space; capsules that
/// come within 12 points fuse on liquid glass. They sit 28 points from the
/// sides and the bottom of the screen; on iPhone Duo 20 and 24 points from
/// them, and in a window compact in height, a phone in landscape, the capsules
/// are 44 tall and 24 points above the bottom, and the largest text changes
/// none of it. A keyboard covers them: they stay at the
/// bottom under it, as UIKit's navigation controller toolbar does. Put it in a
/// [GlassPageScaffold]'s toolbar. The glass pages of a navigator share one
/// toolbar, as UIKit's navigation controller does: when a page's items change,
/// or another page comes, its capsules change as `setToolbarItems(_:animated:)`
/// changes them. It draws in its page's traits, light or dark among them, or in
/// the [GlassToolbarStyle.brightness] of its own, and in its page's theme and
/// renderer. The page's content runs on under it as it is; under one with an
/// item that stands on no glass ([GlassBarItem.sharesBackground]) it wears the
/// film it has under a navigation bar ([GlassBarScrollEdge.floatingBare]).
///
/// Where the window has iPhone Duo's column of bars, which
/// `GlassScope.barColumnBehavior` turns off, the items with an icon stand down
/// it in their capsules, up from the tabs at its foot or from 24 points above
/// the window's bottom. The navigation bar's have their room first: those that
/// find none under them, the last ones first, go into the menu of the ellipsis
/// that ends that bar's group, or that stands under them where it has no
/// trailing one. The menu of an item there opens over the column. Items with
/// text, an app's own and the search field stay at the bottom, beside the
/// column.
///
/// A [GlassBarItem.search] makes it iOS 27's bottom search bar
/// (`UISearchController` in the toolbar): the field is one of the bar's
/// items, on a capsule of its own that a touch lifts as it lifts the bar's
/// others, filling the room between the items before and after it, 12
/// points from each, every item 48 points tall. Its [GlassSearchController]
/// opens and closes the search, and hears when the field's focus or close
/// button does. Focusing the field starts the search as the keyboard starts
/// to rise: on one spring (0.25 s, bounce 0.1) the field widens to 8 points
/// from the sides and rises to 10 points above the keyboard, the other items
/// swell to 1.2 and fade where they stand, and a close button, a button of
/// the bar, travels in with the field from the end of the row at rest,
/// growing from 1.2 and sharpening from a blur, its glass with it. The close
/// button ends the search 0.067 s later: the text clears, the keyboard
/// leaves, the field returns from where it was, without following the
/// keyboard down, the close button fades where it stood, and the items come
/// back from where they would stand focused over no keyboard. Tapping
/// elsewhere leaves the search active, as in UIKit. As UIKit does, the field
/// aims at the keyboard's final top where the platform announces it
/// ([GlassKeyboard.of], on iOS); elsewhere it follows the keyboard's height
/// in each frame ([GlassKeyboard.heightOf]), as it does while a finger drags
/// the keyboard. Without a keyboard the search starts 0.3 s after the focus,
/// a guard of this package: UIKit has no such wait.
///
/// On Android the field trails a rising keyboard by a frame or two: Flutter
/// reports the keyboard's inset after the system has moved the keyboard, so
/// for the first tenth of a second of a fast rise the field sits under it.
///
/// Fidelity. Measured: the capsules' sizes and places (bars passport, "Metrics"
/// and "Container spacing"; toolbar passport, "Which height when"); the items
/// in the Duo's column (fold passport, "The vertical bar column"); the bottom
/// search's spring (search passport, "Bottom search toolbar"). Fitted to iPhone
/// 16 Pro frames: the change of the items (bars passport, "Per-segment
/// transitions") and the delays of the bottom search (search passport, "Bottom
/// search toolbar"). Measured on the iOS 27.3 simulator: which items stay in
/// the Duo's column, and where their menus open. NEAR: a `visibilityPriority`
/// deciding which of them stay.
///
/// See also:
///
///  * [GlassPageScaffold], the page that holds it.
///  * `GlassNavigationBar`, the bar at the top.
///  * [GlassToolbarStyle], its look.
///  * `GlassSafeAreaBar`, a bar of an app's own at an edge.
class const GlassToolbar({
  /// The capsules' items, leading to trailing.
  required final List<GlassBarEntry> items,

  /// The look of this toolbar, over the theme's [GlassToolbarStyle].
  final GlassToolbarStyle? style,

  /// What accessibility reads for the search's close button; the localized
  /// "Close" when null.
  final String? closeSemanticLabel,
  super.key,
}) extends StatefulWidget implements GlassScaffoldBar {
  /// Creates a toolbar of [items].
  this;

  /// A style from plain values: the toolbar's [GlassToolbarStyle.brightness],
  /// its background, the items' colors and text as [GlassBarItem.styleFrom]
  /// takes them, the capsules' [GlassToolbarStyle.glass] or what draws them in
  /// its place, and the [GlassToolbarStyle.metrics].
  static GlassToolbarStyle styleFrom({
    Brightness? brightness,
    Color? backgroundColor,
    GlassBarBackgroundBuilder? backgroundBuilder,
    Color? foregroundColor,
    Color? disabledForegroundColor,
    Color? prominentColor,
    Color? prominentForegroundColor,
    TextStyle? itemTextStyle,
    GlassBarItemBuilder? itemBuilder,
    ContentTransition? itemTransition,
    Glass? glass,
    GlassBarCapsuleBuilder? capsuleBuilder,
    GlassBarMetrics? metrics,
  }) => GlassToolbarStyle(
    brightness: brightness,
    backgroundColor: backgroundColor,
    backgroundBuilder: backgroundBuilder,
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

  // Measured (bars passport, "Metrics"), the bottom search's rest inset.
  static const double _inset = SearchTuning.restInset;

  // Measured (toolbar passport, "Which height when"), and on iPhone Duo's
  // displays on the iOS 27.3 simulator.
  static const double _lowInset = 24;

  // iPhone Duo's toolbar, on either display and in every posture: lone icons in
  // round capsules, whatever their glyphs.
  //
  // Measured on the iOS 27.3 simulator. NEAR: in a sheet, and on the cover
  // turned on its side.
  static bool _isDuo(BuildContext context) =>
      BarRoom.navigationSizeOf(context).isTall;
  static final _duoMetrics = GlassBarMetrics.toolbar.copyWith(
    loneIconHugsGlyph: true,
  );

  /// The height of the items of a toolbar at [context]: its capsules'
  /// ([metricsOf]), 48 in a window regular in height and 44 in one compact
  /// in height.
  static double heightOf(BuildContext context) =>
      metricsOf(context).capsuleHeight;

  /// The space between the screen's bottom and the items of a toolbar at
  /// [context], past what the system takes ([BarRoom.bottomOf]): 28, or 24
  /// on iPhone Duo and in a window compact in height
  /// ([GlassEnvironment.verticalSizeClass]).
  ///
  /// Measured (bars passport, "Metrics"; toolbar passport, "Which height
  /// when").
  static double bottomInsetOf(BuildContext context) =>
      GlassEnvironment.of(context).isRegularHeight && !_isDuo(context)
      ? _inset
      : _lowInset;

  /// The space between the screen's sides and the outer items of a toolbar
  /// at [context]: 28, or on iPhone Duo its navigation bar's 20.
  ///
  /// Measured (bars passport, "Metrics"), and on iPhone Duo on the iOS 27.3
  /// simulator.
  static double sideInsetOf(BuildContext context) =>
      _isDuo(context) ? BarRoom.navigationInsetOf(context) : _inset;

  /// The geometry of the capsules and buttons of a toolbar at [context] in
  /// [style]: its [GlassToolbarStyle.metrics], else the theme's, else iOS's,
  /// [GlassBarMetrics.toolbar] in a window regular in height and
  /// [GlassBarMetrics.compactToolbar] in one compact in height; on iPhone Duo
  /// the first of them with a lone icon that hugs its glyph
  /// ([GlassBarMetrics.loneIconHugsGlyph]).
  static GlassBarMetrics metricsOf(
    BuildContext context, {
    GlassToolbarStyle? style,
  }) =>
      style?.metrics ??
      GlassTheme.styleOf<GlassToolbarStyle>(context)?.metrics ??
      _windowMetricsOf(context);

  static GlassBarMetrics _windowMetricsOf(BuildContext context) =>
      _isDuo(context)
      ? _duoMetrics
      : GlassEnvironment.of(context).isRegularHeight
      ? GlassBarMetrics.toolbar
      : GlassBarMetrics.compactToolbar;

  GlassToolbarStyle _lookAt(BuildContext context) => GlassTheme.resolveStyle(
    context,
    style,
    GlassToolbarStyle(metrics: _windowMetricsOf(context)),
  );

  /// The items' height and inset in a window regular in height; a
  /// [GlassPageScaffold] asks [extentOf], which reads the toolbar's style and
  /// the window's.
  @override
  Size get preferredSize =>
      Size.fromHeight(GlassBarMetrics.toolbar.capsuleHeight + _inset);

  /// The height of the items at [context], their [style]'s metrics over the
  /// theme's ([heightOf] without a style), above their inset from the
  /// screen's bottom ([bottomInsetOf]), or above what the system takes there
  /// where that is more; 10 points more with a background
  /// ([GlassToolbarStyle.backgroundColor]). Beside iPhone Duo's column of bars,
  /// which has the buttons with an icon, it is 0, or 58 points and the
  /// background's 10 with any item left.
  ///
  /// Measured on the iOS 27.2 simulator (fold passport, "Tabs of navigation
  /// controllers"), the column's.
  @override
  double extentOf(BuildContext context) =>
      extentBeside(context, GlassPageBarLink.columnOf(context));

  /// [GlassBarScrollEdge.floating], or with an item that stands on no glass
  /// ([GlassBarItem.sharesBackground]) and no background in [style]
  /// [GlassBarScrollEdge.floatingBare]; a [GlassPageScaffold] reads the theme's
  /// style too.
  @override
  GlassBarScrollEdge get scrollEdge => _scrollEdgeOf(items, style);

  static GlassBarScrollEdge _scrollEdgeOf(
    Iterable<GlassBarEntry> items,
    GlassToolbarStyle? style,
  ) =>
      !_hasBackground(style) &&
          items.any((entry) => entry is GlassBarItem && !entry.sharesBackground)
      ? GlassBarScrollEdge.floatingBare
      : GlassBarScrollEdge.floating;

  static bool _hasBackground(GlassToolbarStyle? style) =>
      style?.backgroundColor != null || style?.backgroundBuilder != null;

  // How far a background reaches above the capsules (bars passport, "Hard band
  // (thin film): fully explained"): the bar's length in UIKit's layout past
  // them. NEAR: read from the edge effect, not from a filled toolbar.
  static const double _backgroundReach = 10;

  /// 0: a toolbar scrolls nothing away.
  @override
  double scrolledUnderAfterOf(BuildContext context) => 0;

  @override
  State<GlassToolbar> createState() => _GlassToolbarState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(IterableProperty<GlassBarEntry>('items', items))
      ..add(
        DiagnosticsProperty<GlassToolbarStyle>(
          'style',
          style,
          defaultValue: null,
        ),
      )
      ..add(
        StringProperty(
          'closeSemanticLabel',
          closeSemanticLabel,
          defaultValue: null,
        ),
      );
  }
}

/// What iPhone Duo's column of bars takes of a toolbar.
@internal
extension GlassToolbarInternal on GlassToolbar {
  /// The geometry of the capsules and buttons in the column at [context], a
  /// navigation bar's and a toolbar's alike: the theme's
  /// [GlassToolbarStyle.metrics], else [GlassBarMetrics.toolbar] in either
  /// height of the window.
  ///
  /// Measured on the iOS 27.2 simulator (fold passport, "The vertical bar
  /// column" and "Rotation").
  static GlassBarMetrics columnMetricsOf(BuildContext context) =>
      GlassTheme.styleOf<GlassToolbarStyle>(context)?.metrics ??
      GlassBarMetrics.toolbar;

  /// [GlassToolbar.scrollEdge] of the page at [context] that has [column],
  /// whose items are none of the bar's at the bottom.
  GlassBarScrollEdge scrollEdgeBeside(
    BuildContext context,
    BarColumn? column,
  ) => GlassToolbar._scrollEdgeOf(
    column == null
        ? items
        : items.where((entry) => !glassBarEntryGoesInColumn(entry)),
    GlassTheme.givenStyle(context, style),
  );

  /// [GlassToolbar.extentOf] of a page that has [column].
  double extentBeside(BuildContext context, BarColumn? column) {
    final extent = itemsExtentBeside(context, column);
    return extent > 0 &&
            GlassToolbar._hasBackground(GlassTheme.givenStyle(context, style))
        ? extent + GlassToolbar._backgroundReach
        : extent;
  }

  /// How far the items reach above the page's bottom in a page that has
  /// [column], with no background around them.
  double itemsExtentBeside(BuildContext context, BarColumn? column) {
    if (column == null) {
      return BarRoom.bottomOf(
            context,
            inset: GlassToolbar.bottomInsetOf(context),
          ) +
          GlassToolbar.metricsOf(context, style: style).capsuleHeight;
    }
    return items.every(
          (entry) =>
              entry is GlassBarSpacer || glassBarEntryGoesInColumn(entry),
        )
        ? 0
        : BarRoom.navigationSizeOf(context).height +
              column.foot -
              glassColumnInset;
  }
}

// A toolbar's background, from the page's bottom to [_extent] in, or as much
// farther as the search field stands above the row.
@immutable
class _ToolbarReach(
  final double _extent,
  final ValueListenable<double> _searchRise,
) extends HeardThrough implements ValueListenable<BarReach> {
  @override
  BarReach get value => (outer: 0, inner: _extent + _searchRise.value);

  @override
  Iterable<Listenable> get sources => [_searchRise];

  @override
  bool operator ==(Object other) =>
      other is _ToolbarReach &&
      other._extent == _extent &&
      other._searchRise == _searchRise;

  @override
  int get hashCode => Object.hash(_extent, _searchRise);
}

class _GlassToolbarState() extends State<GlassToolbar> {
  late final _bar = GlassBarClient(this);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bar.resolve(context);
  }

  @override
  void deactivate() {
    _bar.deactivate();
    super.deactivate();
  }

  @override
  void dispose() {
    _bar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BarKeys(
    items: widget.items,
    child: GlassTraitsOverride(
      data: GlassTraitsOverrideData(
        brightness: GlassTheme.givenStyle(context, widget.style)?.brightness,
      ),
      child: Builder(builder: _build),
    ),
  );

  Widget _build(BuildContext context) {
    final items = widget.items;
    final link = _bar.target;
    final style = widget._lookAt(context);
    final metrics = style.metrics!;
    final look = glassBarLookAt(
      context,
      style.itemStyle,
      metrics,
      glass: style.glass,
      capsuleBuilder: style.capsuleBuilder,
    );
    assert(
      items.whereType<GlassBarSearchItem>().length <= 1,
      'The items of a GlassToolbar have more than one '
      'GlassBarItem.search: keep one.',
    );
    assert(
      !items.any(
        (entry) =>
            entry is GlassBarCustomItem && entry.child is GlassSearchField,
      ),
      'A search field in a toolbar is a GlassBarItem.search, which gives it '
      "the search's motion.",
    );
    final shown = GlassTabShown.of(context);
    if (!shown) {
      _bar.withdraw();
    } else {
      link.host.declareToolbar(
        link,
        items,
        look: look,
        column: glassBarColumnPartAt(context, look),
        by: this,
        closeLabel: widget.closeSemanticLabel,
        searching: PageLift.searchingOf(context),
      );
    }
    final standalone = _bar.standalone;
    final extent = widget.extentOf(context);
    final backed = extent > 0 && GlassToolbar._hasBackground(style);
    final color = style.backgroundColor;
    return BackedBar(
      edge: AxisDirection.down,
      color: !backed || color == null
          ? null
          : GlassDynamicColor.resolve(color, context),
      builder: backed ? style.backgroundBuilder : null,
      reach: _ToolbarReach(extent, link.searchRise),
      child: standalone == null
          ? SizedBox(height: extent)
          : Padding(
              padding: EdgeInsets.only(
                top: backed ? GlassToolbar._backgroundReach : 0,
              ),
              // The bar's box reaches above its row while its search stands
              // away.
              child: GlassBarView(
                host: standalone,
                kind: GlassBarKind.toolbar,
                bottom: BarRoom.bottomOf(
                  context,
                  inset: GlassToolbar.bottomInsetOf(context),
                ),
                sides: BarRoom.itemSidesOf(
                  context,
                  inset: GlassToolbar.sideInsetOf(context),
                ),
              ),
            ),
    );
  }
}
