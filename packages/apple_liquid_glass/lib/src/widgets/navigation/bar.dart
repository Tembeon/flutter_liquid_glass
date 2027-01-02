import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui show Image;
import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/foundation/ambient.dart';
import 'package:apple_liquid_glass/src/foundation/bar_metrics.dart';
import 'package:apple_liquid_glass/src/foundation/direction.dart';
import 'package:apple_liquid_glass/src/foundation/environment.dart'
    show GlassBarColumnRoom;
import 'package:apple_liquid_glass/src/foundation/heard_in_frame.dart';
import 'package:apple_liquid_glass/src/foundation/kept_child.dart';
import 'package:apple_liquid_glass/src/foundation/presentation_stack.dart'
    show ofSamePresentation;
import 'package:apple_liquid_glass/src/foundation/row_actions.dart';
import 'package:apple_liquid_glass/src/foundation/theme.dart'
    show GlassThemePlace;
import 'package:apple_liquid_glass/src/foundation/traits.dart';
import 'package:apple_liquid_glass/src/foundation/typography.dart';
import 'package:apple_liquid_glass/src/foundation/window_step.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion_laws/bar_column.dart';
import 'package:apple_liquid_glass/src/motion_laws/bar_frames.dart';
import 'package:apple_liquid_glass/src/motion_laws/bar_layout.dart'
    show glassBarLonePadding, glassBarLoneWidth;
import 'package:apple_liquid_glass/src/motion_laws/bar_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/bar_transition.dart';
import 'package:apple_liquid_glass/src/motion_laws/pressed_label_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/search_motion.dart';
import 'package:apple_liquid_glass/src/raw/large_content.dart';
import 'package:apple_liquid_glass/src/raw/menu.dart';
import 'package:apple_liquid_glass/src/raw/menu_background.dart'
    show MenuFadingLook, MenuLookScope;
import 'package:apple_liquid_glass/src/raw/menu_semantics.dart'
    show MenuControlRead;
import 'package:apple_liquid_glass/src/surfaces/island.dart';
import 'package:apple_liquid_glass/src/surfaces/press_dim.dart';
import 'package:apple_liquid_glass/src/surfaces/surface.dart';
import 'package:apple_liquid_glass/src/widgets/controls/badge.dart';
import 'package:apple_liquid_glass/src/widgets/controls/chevron.dart';
import 'package:apple_liquid_glass/src/widgets/controls/search_field.dart';
import 'package:apple_liquid_glass/src/widgets/controls/search_glyphs.dart';
import 'package:apple_liquid_glass/src/widgets/controls/state_colors.dart'
    show disabledProminentTint;
import 'package:apple_liquid_glass/src/widgets/navigation/bar_entry.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_navigators.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_parts.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_room.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/navigation_bar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/navigation_bar_style.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/navigation_bar_supplements.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/page_route.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/reading_parts.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/search_host.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/toolbar.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/large_content.dart'
    show LargeContentCard;
import 'package:apple_liquid_glass/src/widgets/presentations/menu_anchor.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/motion_style.dart'
    show PresentedTransition;
import 'package:apple_liquid_glass/src/widgets/presentations/tooltip.dart'
    show GlassTooltipArea, GlassTooltipConfiguration;
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

part 'package:apple_liquid_glass/src/widgets/navigation/bar_column.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/bar_contents.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/bar_edits.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/bar_identity.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/bar_inputs.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/bar_last.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/bar_pages.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/bar_render.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/bar_runs.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/bar_search.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/bar_stand.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/bar_state.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/bar_title.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/bar_widgets.dart';

/// The share of an interactive pop's progress the navigation bar's capsules
/// lean toward their places on the page below while the finger drags the page:
/// half the way when the page is fully out.
///
/// Fitted to four edge swipes on an iPhone 16 Pro (bars passport, "Edge-swipe
/// drift").
@internal
const double glassBarDrift = 0.5;

/// How many child layer handles the bar item render object [object] holds;
/// -1 when it is not one.
@visibleForTesting
int glassBarLayerHandles(RenderObject object) =>
    object is _RenderBarItems ? object._layers.length : -1;

({
  VoidCallback? onPressed,
  List<GlassMenuEntry>? menu,
  GlassMenuOrder order,
  bool enabled,
})
_actionOf(_Button button) {
  final (onPressed, menu, order) = switch (button.item) {
    GlassBarButton(:final onPressed, :final menuChildren, :final menuOrder) => (
      onPressed,
      menuChildren,
      menuOrder,
    ),
    GlassBarCustomItem() || GlassBarSearchItem() || null => (
      null,
      null,
      GlassMenuOrder.automatic,
    ),
  };
  final action = button.back?.onPressed ?? onPressed;
  return (
    onPressed: action,
    menu: menu,
    order: order,
    enabled: action != null || menu != null,
  );
}

// What a button item shows: its icon, else its label; custom content, a
// search field and the back button (null) show none.
Widget? _glyphOfItem(GlassBarItem? item) => switch (item) {
  GlassBarButton(:final icon, :final label) => icon ?? label,
  GlassBarCustomItem() || GlassBarSearchItem() || null => null,
};

/// What a page's bar wears: the bar widget's style over the theme's,
/// resolved at the page, and the page's traits, theme and renderer. The bar
/// its pages share draws each page's items with the page's own.
@internal
typedef GlassBarLook = ({
  GlassTraits traits,
  GlassThemeData? theme,
  GlassRenderer? renderer,
  GlassBarItemStyle? itemStyle,
  Color tint,
  Color disabledTint,
  GlassBarMetrics metrics,
  Glass glass,
  GlassBarCapsuleBuilder? capsuleBuilder,
});

/// The look at [context] of a bar whose items wear [itemStyle], whose
/// capsules stand at [metrics] and are made of [glass] (regular by default), or
/// drawn by [capsuleBuilder].
@internal
GlassBarLook glassBarLookAt(
  BuildContext context,
  GlassBarItemStyle? itemStyle,
  GlassBarMetrics metrics, {
  Glass? glass,
  GlassBarCapsuleBuilder? capsuleBuilder,
}) => (
  traits: GlassTraits.of(context),
  theme: GlassTheme.maybeOf(context),
  renderer: GlassRendererScope.maybeOf(context),
  itemStyle: itemStyle,
  tint: GlassTheme.tintOf(context, color: itemStyle?.prominentColor),
  disabledTint: GlassDynamicColor.resolve(disabledProminentTint, context),
  metrics: metrics,
  glass: switch (glass) {
    Glass(:final tint?) => glass.withTint(
      GlassDynamicColor.resolve(tint, context),
    ),
    _ => glass ?? const Glass.regular(),
  },
  capsuleBuilder: capsuleBuilder,
);

/// The space between the box of a bar of [kind] at [context] and its outer
/// capsules.
@internal
double glassBarSideInsetOf(BuildContext context, GlassBarKind kind) =>
    switch (kind) {
      GlassBarKind.navigation => BarRoom.navigationInsetOf(context),
      GlassBarKind.toolbar => GlassToolbar.sideInsetOf(context),
      GlassBarKind.column => 0,
    };

/// The column a page's bar gives its items to: where it has it, who draws it,
/// or null for the bar itself, what draws the items there, and whether the
/// leading items it leaves in the bar's row stand at the leading end of it, as
/// a sheet's do, or before the trailing ones.
///
/// Measured on the iOS 27.2 simulator (fold passport, "Tabs of navigation
/// controllers"), a sheet on the 27.3 one.
@internal
typedef GlassBarColumnPart = ({
  BarColumn place,
  bool leads,
  GlassBarColumnOwner? owner,
  GlassBarLook look,
});

/// What the window's column takes of a bar at [context] that wears [look], or
/// null where the bar keeps all its items ([GlassPageBarLink.columnOf]): they
/// stand there in capsules of a toolbar's size, whichever bar they are from.
///
/// Measured on the iOS 27.2 simulator (fold passport, "Tabs of navigation
/// controllers").
@internal
GlassBarColumnPart? glassBarColumnPartAt(
  BuildContext context,
  GlassBarLook look,
) => switch (GlassPageBarLink.columnOf(context)) {
  null => null,
  final place => (
    place: place,
    leads: BarRoom.navigationSizeOf(context) == NavigationBarSize.tallPresented,
    owner: GlassBarColumnScope.maybeOf(context)?.owner,
    look: (
      traits: look.traits,
      theme: look.theme,
      renderer: look.renderer,
      itemStyle: look.itemStyle,
      tint: look.tint,
      disabledTint: look.disabledTint,
      metrics: GlassToolbarInternal.columnMetricsOf(context),
      glass: look.glass,
      capsuleBuilder: look.capsuleBuilder,
    ),
  ),
};

/// Whether [entry] goes into the window's column where a bar has one: a button
/// with an icon does, and a title, a view of the app's own and a search field
/// stay in the bar's row.
///
/// Measured on the iOS 27.2 simulator (fold passport, "Tabs of navigation
/// controllers").
@internal
bool glassBarEntryGoesInColumn(GlassBarEntry entry) =>
    entry is GlassBarButton && entry.icon != null;

/// The way back of a page around a container, which gives it to the first page
/// of its content: that page has no other below it in a bar of its own.
@internal
@immutable
final class const GlassWayBack(
  /// Goes back.
  final VoidCallback go, {

  /// The page it leaves, whose page below names the back button; null for a
  /// route that is no glass page.
  required final GlassPageBarLink? from,

  /// Whether its back button stands beside the page's own leading items, where
  /// one a page below gives goes for them: a page written for a column beside
  /// another has no button of its own back to that one.
  final bool stays = false,
}) {
  /// Goes back by [go], from the page [from].
  this;

  /// Pops [page] off the glass page below it.
  new of(GlassPageBarLink page, {bool stays = false})
    : this(page.goBack, from: page, stays: stays);

  @override
  bool operator ==(Object other) =>
      other is GlassWayBack &&
      other.go == go &&
      identical(other.from, from) &&
      other.stays == stays;

  @override
  int get hashCode => Object.hash(go, from, stays);
}

/// What a page declares to its navigator's bar.
@internal
@immutable
final class const GlassBarDeclaration({
  /// What the bar draws the page's items with.
  required final GlassBarLook look,

  /// The page's entries at the leading edge; they replace the back button
  /// unless [leadingSupplementsBack], and go into the overflow menu
  /// together where the bar has no room for them.
  final List<GlassBarEntry> leading = const [],

  /// The entries at the trailing edge.
  final List<GlassBarEntry> trailing = const [],

  /// Whether the page gets a back button when [leading] is empty and a
  /// glass page lies below.
  final bool automaticallyImplyLeading = true,

  /// Whether [leading] stands after the back button rather than in its
  /// place.
  final bool leadingSupplementsBack = false,

  /// The previous page title the back button may show beside its chevron.
  final String? previousPageTitle,

  /// How the back button names the page below.
  final GlassBackButtonDisplayMode backButtonDisplayMode =
      GlassBackButtonDisplayMode.title,

  /// What the back button's hint says, or null for no hint.
  final String? backButtonTooltip,

  /// The page's title as text, which the back button of a page above
  /// shows; null when the title is not plain text.
  final String? title,

  /// The way back of a page with no glass page below it, which then gets a
  /// back button as a page with one below does; null for none.
  final GlassWayBack? back,

  /// An item in a capsule of its own at the leading end, before the back
  /// button or [leading]; null for none.
  final GlassBarItem? beforeBack,

  /// Whether the page shows a title in the bar's row.
  final bool titled = false,

  /// The capsule that stands in the title's place, or null for none.
  final GlassBarItem? titleItem,

  /// How wide [titleItem]'s capsule stands.
  final GlassTitleItemWidth titleItemWidth = const GlassTitleItemWidth.fill(),

  /// The menu the page's inline title opens, or null for none; it heads
  /// the overflow menu once the title has no room left.
  final List<GlassMenuEntry>? titleMenu,

  /// Whether the page is regular across ([GlassSizeClass.regular]), where
  /// a title with a menu truncates before the trailing items overflow.
  final bool regularWidth = false,

  /// The window's column, which takes the back button and the items with an
  /// icon, or null where the bar keeps them in its row.
  final GlassBarColumnPart? column,

  /// How much of the row's trailing end the page's search field takes from the
  /// items and the title.
  final double searchRoom = 0,
}) {
  /// Creates a declaration.
  this;

  /// Whether the back button stands with [leading], or in its place.
  bool get hasBack => leading.isEmpty || leadingSupplementsBack;
}

/// One page's end of its navigator's shared bar.
///
/// The route creates it when it installs and drops it when it disposes (a
/// standalone host makes its own); the page's bars declare to it as they
/// build.
@internal
final class GlassPageBarLink._(
  /// The bar this page belongs to.
  final GlassBarHost host,

  /// The page's route, or null for a page outside any glass page route.
  final ModalRoute<Object?>? route,
  final ValueListenable<double>? _presence,
  // The route's own name for the page.
  final String? _title, {
  // Whether the page slides on and off: a zooming page leaves the bar in
  // place.
  final bool _slides = true,
  // Whether it cross-fades now, in or out.
  final ValueGetter<bool>? _crossFades,
}) {
  GlassPageBarLink? _below;
  // The routes right over and right under the page's, as the navigator last
  // told it.
  Route<Object?>? _next;
  Route<Object?>? _previous;
  GlassBarDeclaration? _declaration;
  State? _declarer;
  // The pages of other bars whose back button leaves this one.
  final Set<GlassPageBarLink> _within = {};
  List<GlassBarEntry>? _toolbar;
  State? _toolbarDeclarer;
  bool _declaredToolbar = false;
  GlassBarLook? _toolbarLook;
  GlassBarColumnPart? _toolbarColumn;
  _PageSearch? _search;
  final Map<GlassBarKind, List<GlassBarCapsuleLayout>> _layouts = {};
  bool _coveredByForeign = false;
  // Whether the page is on its way out: it takes the bars no more.
  bool _leaves = false;
  // Whether the bars it took along are out of sight by now and stand in the
  // page under it, while it still goes.
  bool _wentWithout = false;
  // Whether the page is in sight again from the bars' next layout on: its title
  // stands where its items leave it there, whatever they did meanwhile.
  bool _comes = false;

  // How present the page has to be for its bars to show it whole: a finger that
  // drags it leaves them so, and they go with it from where it is let go.
  double _wholeAt = 1;

  // How much of itself the page has its bars show.
  double get _shownInBars => switch (_presence?.value) {
    final presence? when presence < _wholeAt => (presence / _wholeAt).clamp(
      0.0,
      1.0,
    ),
    _ => 1,
  };

  // Whether the page is there to stay, not leaving nor put away by another.
  bool get _stays => !_leaves && (route?.isActive ?? true);
  // How its navigation bar stands out of the way, as that bar has it.
  GlassBarAside? _aside;

  /// The page's inline title in the bar's row.
  late final inlineTitle = GlassInlineTitle._(this);

  /// How far the search field of the page's toolbar stands above the
  /// toolbar's row, as the keyboard has it.
  ValueListenable<double> get searchRise => _searchRise;
  late final _searchRise = MotionSignal<double>(0, clock: host._clock);

  _Bar get _navigationBar => host._bars[GlassBarKind.navigation]!;

  // The column the page's bars give their items to, or null for none.
  GlassBarColumnPart? get _column => _declaration?.column ?? _toolbarColumn;

  // The page the back button goes to, where it is a glass page.
  GlassPageBarLink? get _backTo => _below ?? _declaration?.back?.from?._below;

  // What the back button of a page over it calls it.
  String? get _name => _declaration?.title ?? _title;

  /// Whether the page, on its way out, still has to stay for the bars in its
  /// slot, once it is out itself.
  late final ValueListenable<bool> staysForBars = _StaysForBars(this);

  // Whether a page with no bars of the host's lies over it and not over the
  // column, which a container draws: the page has no items there meanwhile.
  //
  // NEAR: no page of another kind over a split view's column was measured.
  bool get _leavesColumn => _coveredByForeign && host._owner != null;

  /// Runs [callback] in the navigation bar's resolve phase of this frame
  /// ([_Bar.runInResolve]).
  void runInResolve(VoidCallback callback) =>
      _navigationBar.runInResolve(callback);

  /// Whether a glass page lies below this one in its navigator, so that
  /// its navigation bar gets a back button.
  bool get hasPageBelow => _below != null;

  /// What the page's back button runs: a pop of [route]'s navigator off the
  /// glass page below, else the back the page's bar declares
  /// ([GlassBarDeclaration.back]); null where the page has neither, or its
  /// bar turns the back button off
  /// ([GlassBarDeclaration.automaticallyImplyLeading]).
  VoidCallback? get back {
    final declaration = _declaration;
    if (declaration != null && !declaration.automaticallyImplyLeading) {
      return null;
    }
    return _below == null ? declaration?.back?.go : goBack;
  }

  /// Pops the page off the glass page below it.
  void goBack() => route?.navigator?.maybePop<Object?>();

  /// The link of the page [context] belongs to. A page never rebuilds because
  /// the bar moved: the link stays while the page does, but for a part of it
  /// whose bars come to be its own ([GlassOwnBars]). A route of the app's own
  /// in a navigator inside a glass page is no part of that page: it has none.
  static GlassPageBarLink? maybeOf(BuildContext context) {
    final link = ofSamePresentation<_LinkScope>(context)?.link;
    final navigator = link?.route?.navigator ?? link?.host._outerNavigator;
    return navigator == null || identical(Navigator.maybeOf(context), navigator)
        ? link
        : null;
  }

  /// The row the bar of what [context] belongs to stands in, a page or a part
  /// with bars of its own ([GlassOwnBars]), beside those of its parts; null
  /// outside both.
  static GlassBarRow? rowOf(BuildContext context) =>
      ofSamePresentation<_LinkScope>(context)?.row;

  /// The window's column at [context], where the bars of a page give it their
  /// items; null where the window has none, where the tabs around the page
  /// stand elsewhere, and for a bar outside any glass page route, which draws
  /// in its own box. A page that [hidesTabBar] has it with no tabs in it.
  static BarColumn? columnOf(BuildContext context, {bool hidesTabBar = false}) {
    final box =
        GlassBarColumnScope.maybeOf(context)?.box ??
        BarRoom.columnBoxOf(context);
    if (box == null || maybeOf(context) == null) return null;
    final tabs = GlassChrome.columnTabsOf(context);
    if (tabs == null) return null;
    final floating = GlassChrome.maybeOf(context)?.nearestTabBarClearance ?? 0;
    return BarRoom.columnOf(
      context,
      tabs: hidesTabBar ? 0 : tabs,
      floats: !hidesTabBar && floating > 0,
      box: box,
    );
  }
}

/// How one bar widget's State declares to the page's [GlassBarHost].
///
/// Inside a glass page route the declaration goes to the page's link; a bar
/// outside any route gets a host of its own. The State calls [resolve] from
/// `didChangeDependencies`, [withdraw] when its tab no longer shows it, and
/// [dispose] from its own.
@internal
final class GlassBarClient(
  /// The State that declares.
  final State declarer,
) {
  /// A client that declares and withdraws as [declarer].
  this;

  GlassPageBarLink? _link;
  GlassBarHost? _standalone;

  /// The page's link, or null outside a glass page route.
  GlassPageBarLink? get link => _link;

  /// The host of a bar outside any route, or null inside one.
  GlassBarHost? get standalone => _standalone;

  /// The link to declare to: the page's, or the own host's.
  GlassPageBarLink get target => _link ?? _standalone!.standaloneLink;

  /// Finds the page's link, and the own host when there is none.
  ///
  /// A bar that stands while its part of the page comes to have bars of its own
  /// takes what it declared from the page's at once, with [aside].
  void resolve(BuildContext context, {GlassBarAside? aside}) {
    final link = GlassPageBarLink.maybeOf(context);
    if (_link case final old? when !identical(link, old)) {
      old.host.withdraw(old, declarer, aside: aside, movedOn: true);
    }
    _link = link;
    if (_link == null) {
      _standalone ??= GlassBarHost.standalone(
        clock: MotionClockScope.of(context),
      );
    } else if (_standalone case final host?) {
      host.detach(host.standaloneLink);
      _standalone = null;
    }
  }

  /// Takes the declaration back once the host has laid out what is on screen.
  void withdraw({GlassBarAside? aside}) {
    if (_link case final link?) {
      link.host.withdraw(link, declarer, aside: aside);
    }
  }

  /// Takes the declaration back ([withdraw]) as the bar leaves the tree, while
  /// the frame still builds: once it is disposed of, the frame has laid out,
  /// and nothing would ask for the next one.
  ///
  /// The own host leaves with the bar and lays out no more, so its search lets
  /// the page down here. One that only moves in the tree declares again, and
  /// its field has the page up as it was ([_SearchSlotState._attach]).
  void deactivate({GlassBarAside? aside}) {
    withdraw(aside: aside);
    if (_standalone != null) _letDown();
  }

  /// Releases the own host.
  ///
  /// A toolbar's search lets its page's navigation bar back down at once,
  /// while the page that lifts it still lives: the field leaves later.
  void dispose() {
    _letDown();
    if (_standalone case final host?) host.detach(host.standaloneLink);
  }

  void _letDown() {
    if (target
        case GlassPageBarLink(
          _search: final search?,
          _toolbarDeclarer: final by,
        )
        when identical(by, declarer)) {
      search
        ..lift = 0
        ..searching = null;
    }
  }
}

/// Which bar of a page.
@internal
enum GlassBarKind() {
  /// The navigation bar at the top.
  navigation,

  /// The toolbar at the bottom.
  toolbar,

  /// iPhone Duo's column at the window's side, which takes from the other two
  /// what fits in it.
  column,
}

/// The bars a navigator's glass pages share: the one owner of their state.
///
/// One per [NavigatorState], found through the route's navigator, with no
/// app wiring; a page outside any glass page route has a host of its own.
/// Routes report their events and pages their declarations synchronously,
/// and the host decides: it is the only writer of the bars' motion, of
/// which page's slot draws them ([painter]) and of what they head to.
/// Every change counts from the event that caused it (a push or pop call,
/// a finger's lift, a page's build), never from when a bar laid it out.
/// Nothing builds or lays out per frame: the clock steps each bar's motion
/// while its view shows, and the bar writes its frames as the motion
/// changes.
@internal
final class GlassBarHost {
  GlassBarHost._(NavigatorState this._navigator)
    : _clock = MotionClockScope.of(_navigator.context);

  /// A host for one page outside any glass page route, which draws its
  /// bar itself and moves it on the clock it is given.
  GlassBarHost.standalone({required this._clock}) : _navigator = null {
    final link = _standalone = GlassPageBarLink._(this, null, null, null);
    _attached++;
    _pages.add(link);
    _show(link);
    _painter.value = link;
  }

  /// The bars of [navigator]'s glass pages.
  factory GlassBarHost.of(NavigatorState navigator) =>
      _hosts[navigator] ??= GlassBarHost._(navigator);

  final NavigatorState? _navigator;
  final MotionClock _clock;

  static final Expando<GlassBarHost> _hosts = Expando('GlassBarHost');

  /// The namespace in which each item of the bars that stands alone in its
  /// capsule takes part in the identity of its key (a `ValueKey`'s value),
  /// so glass of the page under the same id flies into its capsule and out
  /// of it.
  final MotionNamespace namespace = MotionNamespace(debugLabel: 'GlassBarHost');

  /// The keys of the navigation bar's view and the toolbar's, which move
  /// between the pages' slots.
  final GlobalKey viewKey = GlobalKey(debugLabel: 'GlassBarView');
  final GlobalKey toolbarViewKey = GlobalKey(
    debugLabel: 'GlassBarView toolbar',
  );

  /// The page whose slot draws the bars: the topmost live glass page.
  ValueListenable<GlassPageBarLink?> get painter => _painter;
  final _painter = ValueNotifier<GlassPageBarLink?>(null);

  late final GlassPageBarLink _standalone;

  /// The one page of a standalone host.
  GlassPageBarLink get standaloneLink => _standalone;

  late final _pages = _BarPages(_navigator);
  // How many pages the host stands for, those the navigator has not told of
  // yet among them.
  int _attached = 0;
  GlassPageBarLink? _shown;
  late final _stand = _BarStand(this);
  late final _last = _LastBars(this);

  // The bars go to [link]'s page: on the change [on], or at once with none, the
  // navigation bar [afresh] where no part of the last one is in sight any more
  // ([_BarStand.went]).
  void _show(
    GlassPageBarLink? link, {
    BarTransition? on,
    bool afresh = false,
  }) {
    if (!identical(link, _shown)) {
      for (final bar in _bars.values) {
        bar.dropMenus();
      }
      link?._comes = !_shows(link, under: _shown);
    }
    _shown = link;
    _standBeside();
    // Its search may have opened or closed while no page showed it.
    if (link != null) _bars[GlassBarKind.toolbar]!.standAsControlled(link);
    _stand.went(on: on, afresh: afresh);
  }

  // Whether [link]'s page is in sight [under] another one, which is not all the
  // way in.
  bool _shows(GlassPageBarLink link, {required GlassPageBarLink? under}) =>
      identical(under?._below, link) && (under!._presence?.value ?? 1) < 1;

  /// Tells how [link]'s page has its navigation bar stand out of the way.
  void standsAside(GlassPageBarLink link, GlassBarAside aside) =>
      _setAside(link, aside);

  /// Forgets [aside] as how [link]'s page has its bar stand if it still is: the
  /// bar that told it goes away.
  void dropAside(GlassPageBarLink link, GlassBarAside aside) {
    if (identical(link._aside, aside)) _setAside(link, null);
  }

  void _setAside(GlassPageBarLink link, GlassBarAside? aside) {
    if (identical(link._aside, aside)) return;
    link._aside = aside;
    if (identical(link, _stand.page)) _stand.follow();
  }

  GlassPageBarLink? _swiped;
  late final Map<GlassBarKind, _Bar> _bars = {
    for (final kind in GlassBarKind.values) kind: _Bar(this, kind),
  };

  double get _now => _bars[GlassBarKind.navigation]!.motion.clock.now;

  // The window's column beside the bars, or null for none: that of the page
  // they show, or of the last one that had any while that page has none.
  BarColumn? _beside;

  // The navigator of the page whose bars a standalone host stands for, or null
  // for one of a single bar, which no other finds.
  NavigatorState? _outerNavigator;

  // Who draws the column's bar, or null for the view of the others.
  GlassBarColumnOwner? _owner;

  void _standBeside() {
    if (_shown case final shown?
        when shown._declaration != null || shown._toolbarLook != null) {
      _goBeside(shown._column);
    }
  }

  // The bars stand beside [column], or in their rows with none.
  void _goBeside(GlassBarColumnPart? column) {
    _beside = column?.place;
    final owner = column?.owner;
    if (identical(owner, _owner)) return;
    _owner?._letGo(this);
    _owner = owner;
    owner?._take(this);
  }

  // --- the route's events -------------------------------------------------

  /// Registers [route]'s page, which moves by [presence] and is named
  /// [title] where its bar names it with no text; a page that [slides] on
  /// and off slides the bar with it where one of it and the page below has
  /// no navigation bar; [crossFades] tells whether it cross-fades now instead.
  GlassPageBarLink attach(
    ModalRoute<Object?> route, {
    required ValueListenable<double> presence,
    String? title,
    bool slides = true,
    ValueGetter<bool>? crossFades,
  }) {
    final link = GlassPageBarLink._(
      this,
      route,
      presence,
      title,
      slides: slides,
      crossFades: crossFades,
    );
    _attached++;
    return link;
  }

  /// Unregisters [link]'s page.
  void detach(GlassPageBarLink link) {
    for (final page in _pages) {
      if (identical(page._below, link)) page._below = link._below;
      if (identical(page._next, link.route)) page._next = null;
    }
    _drop(link);
    if (identical(_swiped, link)) _unswipe();
    link._declaration?.back?.from?._within.remove(link);
    link.inlineTitle._room.dispose();
    if (--_attached == 0) _dispose();
  }

  // The last page went: the host goes with it, and the navigator's next
  // glass page makes a new one.
  void _dispose() {
    _last.dispose();
    _goBeside(null);
    _stand.dispose();
    _painter.dispose();
    if (_navigator case final navigator?
        when identical(_hosts[navigator], this)) {
      _hosts[navigator] = null;
    }
  }

  /// Reports that [link]'s page was presented at [time], the call, with [below]
  /// under it: pushed when [animated], else added or put in place of another,
  /// cross-fading in when [crossFades].
  ///
  /// A page with no glass page over it takes the bars, a dialog or a sheet
  /// over it or not: their layouts follow the ones they show, or grow in place
  /// when they show nothing. [previous] is the route under it, glass page or
  /// not; the one over it came with [nextChanged].
  void presented(
    GlassPageBarLink link, {
    required GlassPageBarLink? below,
    required Route<Object?>? previous,
    required bool animated,
    required double time,
    bool crossFades = false,
  }) {
    link
      .._below = below
      .._previous = previous;
    _pages.put(link);
    // Only a page over it keeps the bars from it, not a dialog or a sheet
    // that came with it.
    if (!identical(link, _pages.heir)) {
      _settle();
      _refreshShown(time);
      return;
    }
    final shown = _shown;
    // Over a page of another kind no page has them, though the last ones may
    // still be on their way out.
    final empty =
        shown?._coveredByForeign ?? !_bars.values.any((bar) => bar.inSight);
    if (empty) _stand.covered();
    _paintTop();
    // A page the app added under one that was still coming in is told of as
    // that one goes: the bar goes to it on that pop, not to the page below it.
    if (!animated &&
        !empty &&
        _bars.values.every((bar) => bar.changes.lastOrNull?.spec != null)) {
      _show(link, on: _bars[GlassBarKind.navigation]!.changes.last.spec);
      for (final bar in _bars.values) {
        final going = bar.changes.removeLast();
        bar.enqueue(_Change(link, going.time, going.spec));
      }
      return;
    }
    // Under a page that is pushed the one a finger moved comes back, and the
    // bar's lean goes with it. One put there at once hides it at once.
    if (!animated) _unswipe();
    final navigation = _bars[GlassBarKind.navigation]!;
    _show(
      link,
      on: animated && !empty
          ? navigation.specAs(link, crossFades: crossFades)
          : null,
      afresh: shown == null && !navigation.inSight,
    );
    for (final bar in _bars.values) {
      bar.enqueue(
        _Change(
          link,
          time,
          animated ? bar.specAs(link, crossFades: crossFades) : null,
          fromEmpty: empty,
        ),
      );
    }
  }

  /// Reports that [previous], the route under [link]'s page, changed without
  /// a push of [link], and [below], where that is a glass page: its back button
  /// follows, and its place among the pages where the app put them in another
  /// order.
  void previousChanged(
    GlassPageBarLink link, {
    required GlassPageBarLink? below,
    required Route<Object?>? previous,
    required double time,
  }) {
    final same = identical(link._below, below);
    link
      .._below = below
      .._previous = previous;
    _pages.moved(link);
    _settle();
    if (same) return;
    if (identical(link, _shown)) _refreshShown(time);
    _renameWithin(link);
  }

  // The pages whose back button leaves [link] go back to a page of another
  // name.
  void _renameWithin(GlassPageBarLink link) {
    for (final page in link._within) {
      page.host._renameBack(page);
    }
  }

  // [page]'s back button goes to a page of another name. A page that has yet to
  // declare its bar stands as it does.
  void _renameBack(GlassPageBarLink page) {
    if (!identical(page, _shown) || page._declaration == null) return;
    _refreshShown(_now);
  }

  /// Reports that [next], the route over [link]'s page, changed, and whether
  /// it is a page that is not a glass page and so covers it.
  void nextChanged(
    GlassPageBarLink link, {
    required Route<Object?>? next,
    required bool covered,
  }) {
    final uncovered = link._coveredByForeign && !covered;
    if (uncovered) _last.uncoveredBy(link._next);
    final turned = link._coveredByForeign != covered && identical(link, _shown);
    if (turned) {
      for (final bar in _bars.values) {
        bar._rebuildIslands();
      }
    }
    link
      .._next = next
      .._coveredByForeign = covered;
    if (turned) _columnCovered(link);
    final moved = _pages.moved(link);
    // The pages over it left together, the foreign one among them: no pop
    // tells of it, and nothing has the bars.
    if (moved || uncovered && _shown == null) _settle();
  }

  /// Reports that a route that is not a glass page left [link]'s page on
  /// top again, under the glass pages that lay over that route and may still be
  /// on their way out.
  void revealed(GlassPageBarLink link) {
    final uncovered = link._coveredByForeign;
    _last.uncoveredBy(link._next);
    link
      .._next = null
      .._coveredByForeign = false;
    if (uncovered && identical(link, _shown)) _columnCovered(link);
    _settle();
  }

  // A page of another kind came over [link]'s, which shows, or left it: its
  // items leave a column that lies over both with it, and come back.
  void _columnCovered(GlassPageBarLink link) {
    if (_owner == null) return;
    final bar = _bars[GlassBarKind.column]!;
    bar.enqueue(_Change(link, _now, bar.specAs(link, crossFades: false)));
  }

  /// Reports that [link]'s page was popped or dismissed at [time]: the
  /// call, or the finger's lift after a swipe; cross-fading out when
  /// [crossFades].
  void leaving(
    GlassPageBarLink link, {
    required double time,
    bool crossFades = false,
  }) {
    link._leaves = true;
    link._wholeAt = math.max(link._wholeAt, link._presence?.value ?? 1);
    if (!identical(link, _shown)) return;
    final below = _pages.heir;
    _show(
      below,
      on: _bars[GlassBarKind.navigation]!.specAs(
        link,
        crossFades: crossFades,
        popping: true,
      ),
    );
    _unswipe();
    for (final bar in _bars.values) {
      bar.enqueue(
        _Change(
          below,
          time,
          bar.specAs(link, crossFades: crossFades, popping: true),
        ),
      );
    }
  }

  /// [link]'s page has gone, its motion over.
  void finished(GlassPageBarLink link) => _drop(link);

  void _drop(GlassPageBarLink link) {
    if (!_pages.remove(link)) return;
    _settle();
    for (final bar in _bars.values) {
      if (bar.coveredPages.contains(link)) bar.rebuild();
    }
  }

  // What follows from the live pages and their order, where no push or pop
  // tells it: the navigator removed the shown page, under a dialog or in the
  // update that pops the page over it, or put another one over it.
  void _settle() {
    _paintTop();
    final heir = _pages.heir;
    // A page that another one is on its way to cover keeps its bars.
    if (identical(heir, _shown) || identical(_pages.live, _shown)) return;
    if (_swiped case final swiped?) swipeEnded(swiped);
    if (_shown == null) return _comeBackTo(heir!);
    _show(heir, on: _bars[GlassBarKind.navigation]!.pushSpec);
    final time = _now;
    for (final bar in _bars.values) {
      bar.enqueue(_Change(heir, time, bar.pushSpec));
    }
  }

  // The bars come back to [page], as the route that covered it goes. Where a
  // glass page that lay over that route still has them in sight on its way out,
  // they change as on its pop, from where they are. Else they stand in [page]
  // at once, under what goes over it.
  void _comeBackTo(GlassPageBarLink page) {
    final over = _pages.last;
    if (identical(over, page) || !_bars.values.any((bar) => bar.inSight)) {
      for (final gone
          in _pages.skipWhile((each) => !identical(each, page)).skip(1)) {
        gone._wentWithout = true;
      }
      _stand.covered();
      _paintTop();
      _show(page);
      for (final bar in _bars.values) {
        bar.enqueue(_Change(page, _now, null));
      }
      return;
    }
    BarTransition backIn(_Bar bar) => bar.specAs(
      over,
      crossFades: over._crossFades?.call() ?? false,
      popping: bar.inSight,
    );
    final navigation = _bars[GlassBarKind.navigation]!;
    _show(page, on: backIn(navigation), afresh: !navigation.inSight);
    for (final bar in _bars.values) {
      final spec = backIn(bar);
      // Both went in one update, as on a pop to the first page.
      final left = bar.changes.isEmpty ? null : bar.changes.removeLast();
      bar.enqueue(_Change(page, left?.time ?? _now, spec));
    }
  }

  void _paintTop() {
    _painter.value = _pages.top;
    _stand.follow();
  }

  /// Reports that a finger began to drag [link]'s page toward a pop: until
  /// it ends, each navigation bar capsule the page below also has leans
  /// toward its place there by [glassBarDrift] of the page's way out; the
  /// toolbar stays.
  void swipeStarted(GlassPageBarLink link) {
    final below = link._below;
    if (!identical(link, _shown) || below == null) return;
    below._comes = !_shows(below, under: link);
    _unswipe();
    _swiped = link.._wholeAt = 0;
    link._presence?.addListener(_drift);
    _bars[GlassBarKind.navigation]!.rebuild();
    _drift();
  }

  /// Reports that the finger's drag of [link]'s page ended.
  void swipeEnded(GlassPageBarLink link) {
    if (!identical(_swiped, link)) return;
    _unswipe();
    final bar = _bars[GlassBarKind.navigation]!;
    bar.motion.endDrift(_now);
    bar._leansNoMore();
  }

  void _unswipe() {
    _swiped?._presence?.removeListener(_drift);
    _swiped = null;
  }

  void _drift() {
    final presence = _swiped?._presence;
    if (presence == null) return;
    final bar = _bars[GlassBarKind.navigation]!;
    final turned = bar.motion.setDrift(
      _now,
      _leansTo,
      glassBarDrift * (1 - presence.value).clamp(0.0, 1.0),
    );
    bar._leans(turned: turned);
  }

  // The layout the navigation bar's capsules lean toward under a finger.
  List<GlassBarCapsuleLayout>? get _leansTo =>
      _swiped?._below?._layouts[GlassBarKind.navigation];

  // --- the page's declarations --------------------------------------------

  /// Records what [link]'s page declares for its navigation bar as it
  /// builds; a declaration that changes only callbacks moves nothing.
  void declare(
    GlassPageBarLink link,
    GlassBarDeclaration declaration, {
    required State by,
  }) {
    _keep(link, by);
    final previous = link._declaration;
    _setDeclaration(link, declaration);
    link._declarer = by;
    _standBeside();
    final bar = _bars[GlassBarKind.navigation]!;
    final edit = _editOf(
      previous,
      declaration,
      titleFolds: bar._overflows[link]?.titleFolds ?? false,
    );
    _declared(bar, link, edit, first: previous == null);
    final column = (previous?.column ?? declaration.column) == null
        ? null
        : _bars[GlassBarKind.column]!;
    if (column != null) {
      _declared(
        column,
        link,
        _columnEditOf(previous, declaration),
        first: previous == null,
      );
    }
    if (previous == null) _stand.follow();
    if (edit == _Edit.items) {
      for (final page in _pages) {
        if (!identical(page._below, link)) continue;
        _renameBack(page);
        _renameWithin(page);
      }
    }
    _buildAfter(by.context, [bar, ?column]);
  }

  void _setDeclaration(
    GlassPageBarLink link,
    GlassBarDeclaration? declaration,
  ) {
    link._declaration?.back?.from?._within.remove(link);
    link._declaration = declaration;
    declaration?.back?.from?._within.add(link);
  }

  /// Records the items [link]'s page declares for its toolbar as it
  /// builds, or null for none.
  ///
  /// A search item's close button is read as [closeLabel], the localized
  /// "Close" when null, and the search raises the page's navigation bar out
  /// of its way through [searching] (`PageLift.searchingOf`). The items with an
  /// icon go into the window's [column], where there is one.
  void declareToolbar(
    GlassPageBarLink link,
    List<GlassBarEntry>? items, {
    required GlassBarLook look,
    required State by,
    GlassBarColumnPart? column,
    String? closeLabel,
    ValueNotifier<double>? searching,
  }) {
    _keep(link, by);
    final bar = _bars[GlassBarKind.toolbar]!;
    final previous = (
      items: link._toolbar,
      look: link._toolbarLook,
      column: link._toolbarColumn,
    );
    link._toolbar = items;
    link._toolbarLook = look;
    link._toolbarColumn = column;
    link._toolbarDeclarer = by;
    _standBeside();
    if (items?.whereType<GlassBarSearchItem>().firstOrNull case final item?) {
      (link._search ??= _PageSearch())
        ..closeLabel = closeLabel
        ..searching = searching
        ..controller = item.controller;
      // The bar may lay the page out before its view builds again.
      bar.standAsControlled(link);
    } else {
      link._search?.lift = 0;
      link._search = null;
    }
    final first = previous.items == null && !link._declaredToolbar;
    final now = (items: items, look: look, column: column);
    final changed = [
      bar,
      if ((previous.column ?? column) != null) _bars[GlassBarKind.column]!,
    ];
    for (final bar in changed) {
      _declared(
        bar,
        link,
        _toolbarEditOf(
          previous,
          now,
          inColumn: bar.kind == GlassBarKind.column,
        ),
        first: first,
      );
    }
    link._declaredToolbar = true;
    _buildAfter(by.context, changed);
  }

  // Builds the bars that the page has [changed] in the build of [declaring] in
  // this frame's layout. The bars come after the page in it, each after all of
  // the one before it whichever pages they have had.
  void _buildAfter(BuildContext declaring, List<_Bar> changed) {
    final page = declaring.findAncestorRenderObjectOfType<RenderObject>()!;
    var above = page;
    for (final _Bar(:build, :items) in _bars.values) {
      if (build == null) continue;
      build.standAfter(above);
      above = items != null && items.attached ? items : build;
    }
    for (final bar in changed) {
      bar.buildInLayoutAfter(page);
    }
  }

  /// Withdraws what [declarer] declared for [link]'s page, and [aside] as how
  /// its bar stands, if they still hold: its tab was left or it went away, and
  /// the page's bar empties unless another bar declared since.
  ///
  /// It happens in the bars' next layout, in this frame, once a bar that shows
  /// now has declared; a declaration of [declarer] before then cancels it. What
  /// [movedOn] to a bar elsewhere, which shows it from this frame on, goes at
  /// once.
  void withdraw(
    GlassPageBarLink link,
    State declarer, {
    GlassBarAside? aside,
    bool movedOn = false,
  }) {
    _withdrawals.add((
      link: link,
      declarer: declarer,
      aside: aside,
      movedOn: movedOn,
    ));
    for (final bar in _bars.values) {
      bar.rebuild();
    }
  }

  final List<
    ({
      GlassPageBarLink link,
      State declarer,
      GlassBarAside? aside,
      bool movedOn,
    })
  >
  _withdrawals = [];

  void _keep(GlassPageBarLink link, State declarer) {
    _withdrawals.removeWhere(
      (w) => identical(w.link, link) && identical(w.declarer, declarer),
    );
  }

  // Applies the withdrawals, as [by] is laid out or resolves.
  void _drainWithdrawals({required _Bar by}) {
    if (_withdrawals.isEmpty) return;
    final pending = List.of(_withdrawals);
    _withdrawals.clear();
    for (final (:link, :declarer, :aside, :movedOn) in pending) {
      _withdraw(link, declarer, by: by, movedOn: movedOn);
      if (aside != null) dropAside(link, aside);
    }
  }

  void _withdraw(
    GlassPageBarLink link,
    State declarer, {
    required _Bar by,
    required bool movedOn,
  }) {
    if (!_pages.contains(link)) return;
    void left(GlassBarKind kind, GlassBarColumnPart? column) {
      for (final kind in [kind, if (column != null) GlassBarKind.column]) {
        _declared(_bars[kind]!, link, _Edit.items, first: movedOn);
      }
    }

    if (identical(link._declarer, declarer)) {
      final column = link._declaration?.column;
      link._declarer = null;
      _setDeclaration(link, null);
      left(GlassBarKind.navigation, column);
      _stand.follow();
    }
    if (identical(link._toolbarDeclarer, declarer)) {
      final column = link._toolbarColumn;
      link._toolbarDeclarer = null;
      link._toolbar = null;
      link._toolbarLook = null;
      link._toolbarColumn = null;
      if (link._search case final search?) {
        link._search = null;
        by.runInResolve(() {
          if (link._search == null) search.lift = 0;
        });
      }
      left(GlassBarKind.toolbar, column);
      // Its next bar here is the first again.
      if (movedOn) link._declaredToolbar = false;
    }
  }

  void _declared(
    _Bar bar,
    GlassPageBarLink link,
    _Edit edit, {
    required bool first,
  }) {
    final shown = identical(link, _shown);
    if (shown) bar.drawCapsulesAnew();
    if (edit != _Edit.items && edit != _Edit.room) {
      if (edit == _Edit.callbacks && bar.handOver(link)) return;
      if (shown) bar.rememberButtons(link);
      if (edit == _Edit.glass && shown) {
        bar.restyle();
      } else if (edit == _Edit.content && shown) {
        bar.redraw();
      } else if (edit != _Edit.none) {
        bar.rebuild();
      }
      return;
    }
    if (shown && !first) {
      const spec = BarTransition.standard;
      bar.enqueue(
        _Change(
          link,
          _now,
          edit == _Edit.room ? spec.replacingToolbar(atOnce: true) : spec,
        ),
      );
    } else if (shown && !bar.changes.any((c) => identical(c.page, link))) {
      // The page's first declaration with no change waiting for it (a
      // standalone page, or a bar added after its push was applied): it
      // stands.
      bar.enqueue(_Change(link, _now, null));
    } else {
      bar.rebuild();
    }
  }

  // A shown page's inline title changed what it lays out (its text, its
  // style): the bar lays the page out again, as for a declaration that
  // changed, unless a change already waits for it.
  void _titleChanged(GlassPageBarLink link) {
    if (!identical(link, _shown)) return;
    final bar = _bars[GlassBarKind.navigation]!;
    if (bar.changes.any((c) => identical(c.page, link))) return;
    bar.enqueue(_Change(link, _now, BarTransition.standard));
  }

  // The back button of the shown page may be another from [time] on.
  void _refreshShown(double time) {
    final shown = _shown;
    if (shown == null) return;
    _bars[shown._column == null
            ? GlassBarKind.navigation
            : GlassBarKind.column]!
        .enqueue(_Change(shown, time, BarTransition.standard));
  }

  // The pages whose layout [bar] needs: the shown one, those its changes
  // head to, and, for the navigation bar, the page below a swiped one and the
  // page whose bar slides.
  Iterable<GlassPageBarLink> _measured(_Bar bar) sync* {
    final seen = <GlassPageBarLink>{};
    final shown = _shown;
    if (shown != null && seen.add(shown)) yield shown;
    for (final change in bar.changes) {
      final page = change.page;
      if (page != null && seen.add(page)) yield page;
    }
    if (bar.kind == GlassBarKind.navigation) {
      final below = _swiped?._below;
      if (below != null && seen.add(below)) yield below;
      final slides = _stand.rule?.shows;
      if (slides != null && seen.add(slides)) yield slides;
    }
  }
}
