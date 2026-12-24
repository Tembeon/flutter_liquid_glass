import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/foundation/ambient.dart';
import 'package:apple_liquid_glass/src/foundation/direction.dart';
import 'package:apple_liquid_glass/src/foundation/presentation_stack.dart'
    show ofSamePresentation;
import 'package:apple_liquid_glass/src/foundation/row_actions.dart';
import 'package:apple_liquid_glass/src/foundation/traits.dart';
import 'package:apple_liquid_glass/src/foundation/typography.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion_laws/bar_frames.dart';
import 'package:apple_liquid_glass/src/motion_laws/bar_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/bar_transition.dart';
import 'package:apple_liquid_glass/src/motion_laws/search_motion.dart';
import 'package:apple_liquid_glass/src/surfaces/island.dart';
import 'package:apple_liquid_glass/src/widgets/controls/badge.dart';
import 'package:apple_liquid_glass/src/widgets/controls/chevron.dart';
import 'package:apple_liquid_glass/src/widgets/controls/search_field.dart';
import 'package:apple_liquid_glass/src/widgets/controls/search_glyphs.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_entry.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_navigators.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_room.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/navigation_bar.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/navigation_bar_style.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/page_route.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/search_host.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/toolbar.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_anchor.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_anchor_semantics.dart'
    show MenuControlRead;
import 'package:apple_liquid_glass/src/widgets/presentations/menu_entries.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/tooltip.dart'
    show GlassTooltipArea, GlassTooltipConfiguration;
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

part 'package:apple_liquid_glass/src/widgets/navigation/bar_identity.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/bar_inputs.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/bar_render.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/bar_runs.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/bar_search.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/bar_state.dart';
part 'package:apple_liquid_glass/src/widgets/navigation/bar_widgets.dart';

/// The share of an interactive pop's progress the navigation bar's capsules
/// lean toward their places on the page below while the finger drags the page:
/// half the way when the page is fully out.
///
/// Fitted to four edge swipes on an iPhone 16 Pro (bars passport, "Edge-swipe
/// drift").
@internal
const double glassBarDrift = 0.5;

/// The largest text scale a bar's text follows: its item labels, back
/// title and inline titles stop at the extra extra large setting, each on
/// its role's curve (21 points for body text).
///
/// Measured: at AX3 the item text is 21, the title 21 and the subtitles 19
/// and 16, their extra extra large sizes (bars passport, "Static layout and
/// the 27.x API").
@internal
const double glassBarMaxTextScale = 21 / 17;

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
/// resolved at the page, and the page's traits. The bar its pages share
/// draws each page's items with the page's own.
@internal
typedef GlassBarLook = ({
  GlassTraits traits,
  GlassBarItemStyle? itemStyle,
  Color tint,
  Color disabledTint,
  GlassBarMetrics metrics,
  Glass glass,
  GlassBarItemBuilder? itemBuilder,
});

/// The look at [context] of a bar whose items wear [itemStyle], whose
/// capsules stand at [metrics] and are made of [glass] (regular by default),
/// and whose buttons' content [itemBuilder] builds, when given.
@internal
GlassBarLook glassBarLookAt(
  BuildContext context,
  GlassBarItemStyle? itemStyle,
  GlassBarMetrics metrics, {
  Glass? glass,
  GlassBarItemBuilder? itemBuilder,
}) => (
  traits: GlassTraits.of(context),
  itemStyle: itemStyle,
  tint: GlassTheme.tintOf(context, color: itemStyle?.prominentColor),
  disabledTint: GlassDynamicColor.resolve(GlassColors.systemGray4, context),
  metrics: metrics,
  glass: switch (glass) {
    Glass(:final tint?) => glass.withTint(
      GlassDynamicColor.resolve(tint, context),
    ),
    _ => glass ?? const Glass.regular(),
  },
  itemBuilder: itemBuilder ?? itemStyle?.builder,
);

/// The space between the box of a bar of [kind] at [context] and its outer
/// capsules.
@internal
double glassBarSideInsetOf(BuildContext context, GlassBarKind kind) =>
    switch (kind) {
      GlassBarKind.navigation => BarRoom.navigationInsetOf(context),
      GlassBarKind.toolbar => GlassToolbar.sideInsetOf(context),
    };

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

  /// The page's title as text, which the back button of a page above
  /// shows; null when the title is not plain text.
  final String? title,

  /// Goes back from a page with no glass page below it, which then gets a
  /// back button as a page with one below does; null for none.
  final VoidCallback? back,

  /// An item in a capsule of its own at the leading end, before the back
  /// button or [leading]; null for none.
  final GlassBarItem? beforeBack,

  /// An item a container puts before [leading], in a capsule of its own,
  /// which replaces the back button as [leading] does and stays where
  /// [leading] overflows; null for none.
  final GlassBarItem? leadingSupplement,

  /// Whether the page shows a title in the bar's row.
  final bool titled = false,

  /// The capsule that stands in the title's place, or null for none.
  final GlassBarItem? titleItem,

  /// The menu the page's inline title opens, or null for none; it heads
  /// the overflow menu once the title has no room left.
  final List<GlassMenuEntry>? titleMenu,

  /// Whether the page is regular across ([GlassSizeClass.regular]), where
  /// a title with a menu truncates before the trailing items overflow.
  final bool regularWidth = false,
}) {
  /// Creates a declaration.
  this;
}

/// Where a page's inline title may sit in the bar's row, from the page's
/// final layout.
@internal
typedef GlassTitleRoom = ({double start, double end});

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
}) {
  GlassPageBarLink? _below;
  // The routes right over and right under the page's, as the navigator last
  // told it.
  Route<Object?>? _next;
  Route<Object?>? _previous;
  GlassBarDeclaration? _declaration;
  Object? _declarer;
  List<GlassBarEntry>? _toolbar;
  Object? _toolbarDeclarer;
  bool _declaredToolbar = false;
  GlassBarLook? _toolbarLook;
  _PageSearch? _search;
  final Map<GlassBarKind, List<GlassBarCapsuleLayout>> _layouts = {};
  bool _coveredByForeign = false;
  // Whether the page is on its way out: it takes the bars no more.
  bool _leaves = false;

  // Whether the page is there to stay, not leaving nor put away by another.
  bool get _stays => !_leaves && (route?.isActive ?? true);
  ValueListenable<double>? _fade;
  ValueListenable<double>? _rise;

  /// The room of the page's inline title in its final layout.
  final ValueNotifier<GlassTitleRoom?> titleRoom = ValueNotifier(null);

  /// How far to the side of its place in [titleRoom] the inline title draws:
  /// where a change of the bar's items gives it another place, it goes there
  /// as their capsules do. A title that says something else stands in its place
  /// at once. NEAR, ours: iOS's own way of the title is not measured.
  late final titleShift = MotionValue<double>(
    0,
    clock: _navigationBar.motion.clock,
  );

  // Where the title's line last started, from the side its words are read from;
  // what it says and since when; the change that moves it, until it is laid out
  // again; and how far it is then to go, which the bar's resolve phase starts.
  ({double at, TextDirection from})? _titleStart;
  String? _titleSaid;
  double? _titleSaidAt;
  BarTransition? _titleMoves;
  double _titleAway = 0;

  /// The title's line starts [at] in the bar's row, in its layout: its left
  /// side, or its right where it is read [from] there, as a title cut to its
  /// room or whole again keeps the side it starts at.
  void titleStands(double at, {required TextDirection from}) {
    final was = _titleStart?.from == from ? _titleStart?.at : null;
    _titleStart = (at: at, from: from);
    // Its words change in a layout before the one that gives it the new room.
    if (_declaration?.title case final says when says != _titleSaid) {
      _titleSaid = says;
      _titleSaidAt = host._now;
    }
    if (was == null ||
        _titleMoves == null ||
        _titleSaidAt == host._now ||
        was == at) {
      return;
    }
    _titleAway += was - at;
    _navigationBar._items?.scheduleResolve();
  }

  _Bar get _navigationBar => host._bars[GlassBarKind.navigation]!;

  void _moveTitle() {
    final spec = _titleMoves;
    if (_titleAway == 0 || spec == null) return;
    final now = host._now;
    titleShift
      ..shift(0, _titleAway)
      ..animate(
        now,
        0,
        animation: spec.frameAnimation.resolve(
          reduceMotion: _navigationBar.motion.traits.reduceMotion,
        ),
        delay: spec.frameDelay,
      );
    _titleAway = 0;
    _titleMoves = null;
  }

  /// The page's inline title as the bar's row lays it out, which the bar
  /// asks for its width with room to spare; null while none is attached.
  RenderBox? titleBox;

  /// Runs [callback] in the navigation bar's resolve phase of this frame
  /// ([_Bar.runInResolve]).
  void runInResolve(VoidCallback callback) =>
      _navigationBar.runInResolve(callback);

  // Where the bar reads the page's title, among its own items, while it
  // draws the page's; and the title's node, which is told as that changes.
  RenderObject? _titlePlace;
  RenderObject? _titleNode;

  // [place] takes the page's title into the bar's reading order, or lets it
  // go with null.
  void _placeTitle(RenderObject? place) {
    if (identical(place, _titlePlace)) return;
    _titlePlace = place;
    _titleNode?.markNeedsSemanticsUpdate();
  }

  /// Tells the navigation bar that [titleBox] may have changed its width,
  /// so it lays the page's bar out again in this frame.
  void titleChanged() => host._titleChanged(this);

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
    return _below == null ? declaration?.back : goBack;
  }

  /// Pops the page off the glass page below it.
  void goBack() => route?.navigator?.maybePop<Object?>();

  /// The link of the page [context] belongs to. A page never rebuilds because
  /// the bar moved: the link stays while the page does, but for a part of it
  /// whose bars come to be its own ([GlassOwnBars]). A route of the app's own
  /// in a navigator inside a glass page is no part of that page: it has none.
  static GlassPageBarLink? maybeOf(BuildContext context) {
    final link = ofSamePresentation<_LinkScope>(context)?.link;
    final navigator = link?.route?.navigator;
    return navigator == null || identical(Navigator.maybeOf(context), navigator)
        ? link
        : null;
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
  final Object declarer,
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
  /// takes what it declared from the page's at once, with [fade].
  void resolve(BuildContext context, {ValueListenable<double>? fade}) {
    final link = GlassPageBarLink.maybeOf(context);
    if (_link case final old? when !identical(link, old)) {
      old.host
        ..withdraw(old, declarer, fade: fade, movedOn: true)
        ..risenBy(old, null);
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
  ///
  /// A bar that leaves the tree calls it as it deactivates, while the frame
  /// still builds: once it is disposed of, the frame has laid out, and
  /// nothing would ask for the next one.
  void withdraw({ValueListenable<double>? fade}) {
    if (_link case final link?) {
      link.host.withdraw(link, declarer, fade: fade);
    }
  }

  /// Releases the own host.
  ///
  /// A toolbar's search lets its page's navigation bar back down at once,
  /// while the page that lifts it still lives: the field leaves later.
  void dispose() {
    if (target
        case GlassPageBarLink(
          _search: final search?,
          _toolbarDeclarer: final by,
        )
        when identical(by, declarer)) {
      search.searching?.value = 0;
      search.searching = null;
    }
    if (_standalone case final host?) host.detach(host.standaloneLink);
  }
}

/// Which bar of a page.
@internal
enum GlassBarKind() {
  /// The navigation bar at the top.
  navigation,

  /// The toolbar at the bottom.
  toolbar,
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

  // Live glass pages, bottom to top, the order of their overlay entries.
  final List<GlassPageBarLink> _pages = [];
  // How many pages the host stands for, those the navigator has not told of
  // yet among them.
  int _attached = 0;
  GlassPageBarLink? _shown;
  // The shown page's fade, which the navigation bar's capsules follow.
  final _fade = ValueNotifier<double>(1);
  ValueListenable<double>? _following;

  // How far the navigation bar is on its way from the opacity and the rise it
  // drew at, as the bars last went to another page on a change, to that
  // page's own: a page with its search open has its bar out of the way, the
  // one pushed from it has it in place. NEAR, ours: iOS's own way between the
  // two is not measured.
  late final _turned = MotionValue<double>(
    1,
    converter: MotionConverter.opacity,
    clock: _clock,
  )..addListener(_turning);
  double _fadeFrom = 1;
  double _riseFrom = 0;

  void _turning() {
    _faded();
    _rose();
  }

  // The bars go to [link]'s page: on the change [on], or at once with none.
  void _show(GlassPageBarLink? link, {BarTransition? on}) {
    final (fade, rise) = (_fade.value, _rise.value);
    final turns =
        on != null &&
        (fade != (link?._fade?.value ?? 1) ||
            rise != (link?._rise?.value ?? 0));
    _shown = link;
    if (turns) {
      _fadeFrom = fade;
      _riseFrom = rise;
      final bar = _bars[GlassBarKind.navigation]!;
      _turned
        ..snap(_now, 0)
        ..animate(
          _now,
          1,
          animation: on.contentAnimation.resolve(
            reduceMotion: bar.motion.traits.reduceMotion,
          ),
          delay: on.contentDelay,
        );
    } else if (_turned.value < 1) {
      _turned.snap(_now, 1);
    }
    _followFade();
    _followRise();
    _slid();
  }

  /// How far the navigation bar stands above its place, in points: the
  /// shown page's bar rises out of the way of its toolbar's search.
  ValueListenable<double> get rise => _rise;
  final _rise = ValueNotifier<double>(0);
  ValueListenable<double>? _risingWith;

  /// Tells how far [link]'s page's navigation bar rises, up negative.
  void risenBy(GlassPageBarLink link, ValueListenable<double>? rise) {
    if (identical(link._rise, rise)) return;
    link._rise = rise;
    if (identical(link, _shown)) _followRise();
  }

  void _followRise() {
    final rise = _shown?._rise;
    if (!identical(rise, _risingWith)) {
      _risingWith?.removeListener(_rose);
      _risingWith = rise;
      rise?.addListener(_rose);
    }
    _rose();
  }

  // On its way, a bar that comes in does so in its place, and one that goes
  // leaves from where it stands.
  void _rose() {
    final to = _risingWith?.value ?? 0;
    final p = _turned.value;
    _rise.value = p >= 1 || _fadeFrom <= 0
        ? to
        : (_following?.value ?? 1) <= 0
        ? _riseFrom
        : lerpDouble(_riseFrom, to, p)!;
  }

  /// How far the navigation bar stands aside, in its widths toward the
  /// leading side.
  ///
  /// While the topmost page moves over a page that differs from it in
  /// having a navigation bar, as one that is not a glass page does, or leaves
  /// it, the bar of the one that has a bar rides with it, a width aside where the other has come all the way
  /// in, as iOS slides the bar a page hides.
  ValueListenable<double> get slide => _slide;
  final _slide = ValueNotifier<double>(0);
  ValueListenable<double>? _top;
  GlassPageBarLink? _slideShows;

  void _followTop() {
    final presence = _painter.value?._presence;
    if (!identical(presence, _top)) {
      _top?.removeListener(_slid);
      _top = presence;
      presence?.addListener(_slid);
    }
    _slid();
  }

  // The page whose navigation bar shows and how far aside, while the bar
  // slides; null while it does not. A page on its way out uncovers the page
  // the bars went to, which is not the one it lies on where the pages between
  // them leave with it. A page that is not a glass page has no bar here.
  ({GlassPageBarLink shows, double shift})? get _slideRule {
    final top = _painter.value;
    if (top == null || !top._slides) return null;
    final stands = identical(top, _shown);
    final below = stands ? top._below : _shown;
    final overForeign = below == null && top._previous != null;
    if (below == null && !overForeign) return null;
    final bare = top._declaration == null;
    if (bare == (below?._declaration == null)) return null;
    final p = top._presence?.value ?? 1;
    if (p >= 1 && stands) return null;
    return bare ? (shows: below!, shift: -p) : (shows: top, shift: 1 - p);
  }

  void _slid() {
    final rule = _slideRule;
    _slide.value = rule?.shift ?? 0;
    if (identical(rule?.shows, _slideShows)) return;
    _slideShows = rule?.shows;
    _bars[GlassBarKind.navigation]!.rebuild();
  }

  void _followFade() {
    final fade = _shown?._fade;
    if (!identical(fade, _following)) {
      _following?.removeListener(_faded);
      _following = fade;
      fade?.addListener(_faded);
    }
    _faded();
  }

  void _faded() {
    final to = _following?.value ?? 1;
    final p = _turned.value;
    final fade = p >= 1 ? to : lerpDouble(_fadeFrom, to, p.clamp(0.0, 1.0))!;
    if (fade == _fade.value) return;
    _fade.value = fade;
    final bar = _bars[GlassBarKind.navigation]!;
    if (bar.items != null) bar.publish();
  }

  /// Tells which opacity [link]'s page's navigation bar fades by while its
  /// stacked search shows.
  void fadedBy(GlassPageBarLink link, ValueListenable<double>? fade) {
    if (identical(link._fade, fade)) return;
    link._fade = fade;
    if (identical(link, _shown)) _followFade();
  }

  /// Forgets [fade] as [link]'s page's fade if it still is: the bar that
  /// reported it goes away, and the fade with it.
  void dropFade(GlassPageBarLink link, ValueListenable<double> fade) {
    if (identical(link._fade, fade)) fadedBy(link, null);
  }

  GlassPageBarLink? _swiped;
  late final Map<GlassBarKind, _Bar> _bars = {
    for (final kind in GlassBarKind.values) kind: _Bar(this, kind),
  };

  double get _now => _bars[GlassBarKind.navigation]!.motion.clock.now;

  // --- the route's events -------------------------------------------------

  /// Registers [route]'s page, which moves by [presence] and is named
  /// [title] where its bar names it with no text; a page that [slides] on
  /// and off slides the bar with it where one of it and the page below has
  /// no navigation bar.
  GlassPageBarLink attach(
    ModalRoute<Object?> route, {
    required ValueListenable<double> presence,
    String? title,
    bool slides = true,
  }) {
    final link = GlassPageBarLink._(
      this,
      route,
      presence,
      title,
      slides: slides,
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
    link.titleRoom.dispose();
    if (--_attached == 0) _dispose();
  }

  // The last page went: the host goes with it, and the navigator's next
  // glass page makes a new one.
  void _dispose() {
    _following?.removeListener(_faded);
    _following = null;
    _turned.removeListener(_turning);
    _top?.removeListener(_slid);
    _top = null;
    _slide.dispose();
    _risingWith?.removeListener(_rose);
    _risingWith = null;
    _rise.dispose();
    _painter.dispose();
    _fade.dispose();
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
    _pages
      ..remove(link)
      ..insert(_placeOf(link), link);
    _tell(link);
    _sort();
    // Only a page over it keeps the bars from it, not a dialog or a sheet
    // that came with it.
    if (!identical(link, _heir)) {
      _settle();
      _refreshShown(time);
      return;
    }
    _paintTop();
    final shown = _shown;
    final empty = shown == null || shown._coveredByForeign;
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
    _show(
      link,
      on: animated && !empty
          ? _bars[GlassBarKind.navigation]!.specAs(
              link,
              crossFades: crossFades,
            )
          : null,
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

  // The place of [link]'s page, which the navigator now tells of. In the app's
  // list of pages [_sort] finds it.
  int _placeOf(GlassPageBarLink link) {
    if (link.route?.isCurrent ?? true) return _pages.length;
    // The page over it, at most one route that is not a glass page between
    // them.
    final next = link._next;
    final over = next == null
        ? null
        : _pages.where((page) => identical(page.route, next)).firstOrNull ??
              _pages
                  .where((page) => identical(page._previous, next))
                  .firstOrNull;
    if (over != null) return _pages.indexOf(over);
    if (link._previous == null) return 0;
    if (link._below case final below? when _pages.contains(below)) {
      var at = _pages.indexOf(below) + 1;
      // Pages on their way out stay over it.
      while (at < _pages.length && !_pages[at]._stays) {
        at++;
      }
      return at;
    }
    // Under the page told of last, or under the one on top.
    final told = _told;
    if (told != null && _pages.contains(told)) return _pages.indexOf(told);
    final top = _pages.lastIndexWhere((page) => page._stays);
    return top < 0 || !(_pages[top].route?.isCurrent ?? true)
        ? _pages.length
        : top;
  }

  // The page the navigator told of last in the update it is in, which goes
  // through its routes from the top down: a page it tells of next lies under
  // that one, whatever routes that are not glass pages stand between them.
  GlassPageBarLink? _told;

  void _tell(GlassPageBarLink link) {
    if (_told == null) scheduleMicrotask(() => _told = null);
    _told = link;
  }

  // Puts the pages in the order of the app's list of them, where it gives one:
  // in another order the navigator tells each page of the routes next to it,
  // from the top down, and says nothing to one whose neighbours stay the same.
  // A page that is not in the list, pushed or on its way out, stays over the
  // one it lies on. Tells whether the order is another one.
  bool _sort() {
    final list = _navigator?.widget.pages ?? const [];
    if (list.isEmpty) return false;
    final places = Map<RouteSettings, int>.identity();
    for (final (i, page) in list.indexed) {
      places[page] = i;
    }
    var place = -1;
    final placed = [
      for (final page in _pages)
        (place: place = places[page.route?.settings] ?? place, page: page),
    ];
    mergeSort(placed, compare: (a, b) => a.place.compareTo(b.place));
    final sorted = [for (final (place: _, :page) in placed) page];
    if (listEquals(sorted, _pages)) return false;
    _pages.setAll(0, sorted);
    return true;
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
    _tell(link);
    final same = identical(link._below, below);
    link
      .._below = below
      .._previous = previous;
    _sort();
    _settle();
    if (!same && identical(link, _shown)) _refreshShown(time);
  }

  /// Reports that [next], the route over [link]'s page, changed, and whether
  /// it is a page that is not a glass page and so covers it.
  void nextChanged(
    GlassPageBarLink link, {
    required Route<Object?>? next,
    required bool covered,
  }) {
    final uncovered = link._coveredByForeign && !covered;
    if (link._coveredByForeign != covered && identical(link, _shown)) {
      for (final bar in _bars.values) {
        bar._rebuildIslands();
      }
    }
    link
      .._next = next
      .._coveredByForeign = covered;
    _tell(link);
    final moved = _sort();
    // The pages over it left together, the foreign one among them: no pop
    // tells of it, and nothing has the bars.
    if (moved || uncovered && _shown == null) _settle();
  }

  /// Reports that a route that is not a glass page left [link]'s page on
  /// top again: the bars, covered meanwhile, stand on its layouts.
  void revealed(GlassPageBarLink link) {
    link
      .._next = null
      .._coveredByForeign = false;
    if (identical(link, _shown)) return;
    _show(link);
    for (final bar in _bars.values) {
      bar.enqueue(_Change(link, _now, null));
    }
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
    if (!identical(link, _shown)) return;
    final below = _heir;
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
    if (_pages.remove(link)) _settle();
  }

  // The topmost page that has not been left.
  GlassPageBarLink? get _live =>
      _pages.where((page) => !page._leaves).lastOrNull;

  // The page the bars go to: the topmost, whatever stands over it that is
  // not a page, as a dialog that pushed another one; none where a page
  // without the host's bars covers it.
  GlassPageBarLink? get _heir {
    final live = _live;
    return live == null || live._coveredByForeign ? null : live;
  }

  // What follows from the live pages and their order, where no push or pop
  // tells it: the navigator removed the shown page, under a dialog or in the
  // update that pops the page over it, or put another one over it.
  void _settle() {
    _paintTop();
    final heir = _heir;
    // A page that another one is on its way to cover keeps its bars.
    if (identical(heir, _shown) || identical(_live, _shown)) return;
    if (_swiped case final swiped?) swipeEnded(swiped);
    _show(heir);
    if (heir == null) return;
    final time = _now;
    for (final bar in _bars.values) {
      bar.enqueue(_Change(heir, time, bar.pushSpec));
    }
  }

  void _paintTop() {
    _painter.value = _pages.lastOrNull;
    _followTop();
  }

  /// Reports that a finger began to drag [link]'s page toward a pop: until
  /// it ends, each navigation bar capsule the page below also has leans
  /// toward its place there by [glassBarDrift] of the page's way out; the
  /// toolbar stays.
  void swipeStarted(GlassPageBarLink link) {
    if (!identical(link, _shown) || link._below == null) return;
    _unswipe();
    _swiped = link;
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
    bar._leaned(follows: false);
  }

  void _unswipe() {
    _swiped?._presence?.removeListener(_drift);
    _swiped = null;
  }

  void _drift() {
    final presence = _swiped?._presence;
    if (presence == null) return;
    final bar = _bars[GlassBarKind.navigation]!;
    bar.motion.setDrift(
      _swiped?._below?._layouts[GlassBarKind.navigation],
      glassBarDrift * (1 - presence.value).clamp(0.0, 1.0),
    );
    bar._leaned(follows: true);
  }

  // --- the page's declarations --------------------------------------------

  /// Records what [link]'s page declares for its navigation bar as it
  /// builds; a declaration that changes only callbacks moves nothing.
  void declare(
    GlassPageBarLink link,
    GlassBarDeclaration declaration, {
    Object? by,
  }) {
    _keep(link, by);
    final previous = link._declaration;
    link._declaration = declaration;
    link._declarer = by;
    final bar = _bars[GlassBarKind.navigation]!;
    final same =
        previous != null &&
        previous.automaticallyImplyLeading ==
            declaration.automaticallyImplyLeading &&
        previous.leadingSupplementsBack == declaration.leadingSupplementsBack &&
        previous.previousPageTitle == declaration.previousPageTitle &&
        previous.backButtonDisplayMode == declaration.backButtonDisplayMode &&
        previous.title == declaration.title &&
        previous.titled == declaration.titled &&
        (previous.titleMenu == null) == (declaration.titleMenu == null) &&
        previous.back == declaration.back &&
        _sameEntries([?previous.beforeBack], [?declaration.beforeBack]) &&
        _sameEntries([?previous.titleItem], [?declaration.titleItem]) &&
        _sameEntries(
          [?previous.leadingSupplement],
          [?declaration.leadingSupplement],
        ) &&
        _sameEntries(previous.leading, declaration.leading) &&
        _sameEntries(previous.trailing, declaration.trailing);
    final edited =
        same &&
        !((identical(previous.titleMenu, declaration.titleMenu) ||
                !(bar._overflows[link]?.titleFolds ?? false)) &&
            identical(previous.beforeBack, declaration.beforeBack) &&
            identical(previous.titleItem, declaration.titleItem) &&
            identical(
              previous.leadingSupplement,
              declaration.leadingSupplement,
            ) &&
            _identicalEntries(previous.leading, declaration.leading) &&
            _identicalEntries(previous.trailing, declaration.trailing) &&
            previous.look.itemStyle == declaration.look.itemStyle &&
            identical(
              previous.look.itemBuilder,
              declaration.look.itemBuilder,
            ));
    _declared(
      bar,
      link,
      first: previous == null,
      same: same,
      edited: edited,
      // A window of another width class lays the bar out anew at once, as one
      // of another width does.
      restyled:
          same &&
          (previous.regularWidth != declaration.regularWidth ||
              _movesGlass(previous.look, declaration.look)),
      drawnAlike:
          edited &&
          _drawnAlike([?previous.beforeBack], [?declaration.beforeBack]) &&
          _drawnAlike([?previous.titleItem], [?declaration.titleItem]) &&
          _drawnAlike(
            [?previous.leadingSupplement],
            [?declaration.leadingSupplement],
          ) &&
          _drawnAlike(previous.leading, declaration.leading) &&
          _drawnAlike(previous.trailing, declaration.trailing) &&
          previous.look.itemStyle == declaration.look.itemStyle &&
          identical(previous.look.itemBuilder, declaration.look.itemBuilder),
    );
    if (previous == null) _slid();
    if (same) return;
    // A title the page above names its back button after, once it has one: a
    // page that has yet to declare its bar stands as it does.
    for (final page in _pages) {
      if (identical(page._below, link) &&
          identical(page, _shown) &&
          page._declaration != null) {
        bar.enqueue(_Change(page, _now, BarTransition.standard));
      }
    }
  }

  /// Records the items [link]'s page declares for its toolbar as it
  /// builds, or null for none.
  ///
  /// A search item's close button is read as [closeLabel], the localized
  /// "Close" when null, and the search raises the page's navigation bar out
  /// of its way through [searching] (`PageLift.searchingOf`).
  void declareToolbar(
    GlassPageBarLink link,
    List<GlassBarEntry>? items, {
    required GlassBarLook look,
    Object? by,
    String? closeLabel,
    ValueNotifier<double>? searching,
  }) {
    _keep(link, by);
    final previous = link._toolbar;
    final before = link._toolbarLook;
    link._toolbar = items;
    link._toolbarLook = look;
    link._toolbarDeclarer = by;
    if (items?.whereType<GlassBarSearchItem>().firstOrNull case final item?) {
      (link._search ??= _PageSearch())
        ..closeLabel = closeLabel
        ..searching = searching
        ..controller = item.controller;
      // The bar may lay the page out before its view builds again.
      _bars[GlassBarKind.toolbar]!.standAsControlled(link);
    } else {
      _dropSearch(link);
    }
    final same =
        previous != null && items != null && _sameEntries(previous, items);
    final lookEdited =
        before != null &&
        (before.itemStyle != look.itemStyle ||
            !identical(before.itemBuilder, look.itemBuilder));
    _declared(
      _bars[GlassBarKind.toolbar]!,
      link,
      first: previous == null && !link._declaredToolbar,
      same: same || (previous == null && items == null),
      edited: same && !_identicalEntries(previous, items) || lookEdited,
      restyled: before != null && _movesGlass(before, look),
      drawnAlike: same && !lookEdited && _drawnAlike(previous, items),
    );
    link._declaredToolbar = true;
  }

  /// Withdraws what [declarer] declared for [link]'s page, and [fade] as its
  /// fade, if they still stand: its tab was left or it went away, and the
  /// page's bar empties unless another bar declared since.
  ///
  /// It happens in the bars' next layout, in this frame, once a bar that shows
  /// now has declared; a declaration of [declarer] before then cancels it. What
  /// [movedOn] to a bar elsewhere, which shows it from this frame on, goes at
  /// once.
  void withdraw(
    GlassPageBarLink link,
    Object declarer, {
    ValueListenable<double>? fade,
    bool movedOn = false,
  }) {
    _withdrawals.add((
      link: link,
      declarer: declarer,
      fade: fade,
      movedOn: movedOn,
    ));
    for (final bar in _bars.values) {
      bar.rebuild();
    }
  }

  final List<
    ({
      GlassPageBarLink link,
      Object declarer,
      ValueListenable<double>? fade,
      bool movedOn,
    })
  >
  _withdrawals = [];

  void _keep(GlassPageBarLink link, Object? declarer) {
    if (declarer == null || _withdrawals.isEmpty) return;
    _withdrawals.removeWhere(
      (w) => identical(w.link, link) && identical(w.declarer, declarer),
    );
  }

  void _drainWithdrawals() {
    if (_withdrawals.isEmpty) return;
    final pending = List.of(_withdrawals);
    _withdrawals.clear();
    for (final (:link, :declarer, :fade, :movedOn) in pending) {
      _withdraw(link, declarer, movedOn: movedOn);
      if (fade != null) dropFade(link, fade);
    }
  }

  void _withdraw(
    GlassPageBarLink link,
    Object declarer, {
    required bool movedOn,
  }) {
    if (!_pages.contains(link)) return;
    if (identical(link._declarer, declarer)) {
      link._declarer = null;
      link._declaration = null;
      _declared(
        _bars[GlassBarKind.navigation]!,
        link,
        first: movedOn,
        same: false,
      );
    }
    if (identical(link._toolbarDeclarer, declarer)) {
      link._toolbarDeclarer = null;
      link._toolbar = null;
      link._toolbarLook = null;
      _dropSearch(link);
      _declared(
        _bars[GlassBarKind.toolbar]!,
        link,
        first: movedOn,
        same: false,
      );
      // Its next bar here is the first again.
      if (movedOn) link._declaredToolbar = false;
    }
  }

  // The page's toolbar has no search any more: the navigation bar it raised
  // out of its way stands back at once.
  void _dropSearch(GlassPageBarLink link) {
    link._search?.searching?.value = 0;
    link._search = null;
  }

  void _declared(
    _Bar bar,
    GlassPageBarLink link, {
    required bool first,
    required bool same,
    bool edited = false,
    bool restyled = false,
    bool drawnAlike = false,
  }) {
    if (same) {
      if (edited && drawnAlike && !restyled && bar.handOver(link)) return;
      bar.rememberButtons(link);
      if (restyled && identical(link, _shown)) {
        bar.restyle();
      } else if (edited || restyled) {
        bar.rebuild();
      }
      return;
    }
    final shown = identical(link, _shown);
    if (shown && !first) {
      bar.enqueue(_Change(link, _now, BarTransition.standard));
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

  void _refreshShown(double time) {
    final shown = _shown;
    if (shown == null) return;
    _bars[GlassBarKind.navigation]!.enqueue(
      _Change(shown, time, BarTransition.standard),
    );
  }

  // Whether a page's new look moves its capsules or changes their glass,
  // which the bar shows at once, as it does a new width.
  static bool _movesGlass(GlassBarLook before, GlassBarLook after) =>
      before.metrics != after.metrics ||
      before.traits != after.traits ||
      before.tint != after.tint ||
      before.disabledTint != after.disabledTint ||
      before.glass != after.glass;

  static bool _identicalEntries(
    List<GlassBarEntry> x,
    List<GlassBarEntry> y,
  ) => x.length == y.length && _BarRuns._identicalAll(x, y);

  // Whether entries the same in structure ([_sameEntries]) also draw alike:
  // they differ at most in the callbacks of buttons with no menu, which the
  // bar hands to their inputs with no build ([_BarRuns.handOver]).
  static bool _drawnAlike(List<GlassBarEntry> x, List<GlassBarEntry> y) {
    if (x.length != y.length) return false;
    for (var i = 0; i < x.length; i++) {
      final alike = switch ((x[i], y[i])) {
        (final p, final q) when identical(p, q) => true,
        (final GlassBarSpacer p, final GlassBarSpacer q) =>
          p.flexible == q.flexible && p.width == q.width,
        (final GlassBarButton p, final GlassBarButton q) =>
          p.key == q.key &&
              identical(p.icon, q.icon) &&
              identical(p.label, q.label) &&
              p.semanticLabel == q.semanticLabel &&
              p.tooltip == q.tooltip &&
              p.shortcut?.label == q.shortcut?.label &&
              identical(p.menuChildren, q.menuChildren) &&
              (p.menuChildren == null || identical(p.onPressed, q.onPressed)) &&
              (p.onPressed == null) == (q.onPressed == null) &&
              p.menuOrder == q.menuOrder &&
              p.isSelected == q.isSelected &&
              identical(p.badge, q.badge) &&
              p.tint == q.tint &&
              identical(p.zoomSource, q.zoomSource) &&
              identical(p.statesController, q.statesController) &&
              identical(p.focusNode, q.focusNode) &&
              p.sharesBackground == q.sharesBackground &&
              p.visibilityPriority == q.visibilityPriority &&
              identical(p.menuRepresentation, q.menuRepresentation),
        _ => false,
      };
      if (!alike) return false;
    }
    return true;
  }

  static bool _sameEntries(List<GlassBarEntry> x, List<GlassBarEntry> y) {
    if (x.length != y.length) return false;
    for (var i = 0; i < x.length; i++) {
      final same = switch ((x[i], y[i])) {
        (final GlassBarSpacer p, final GlassBarSpacer q) =>
          p.flexible == q.flexible && p.width == q.width,
        (final GlassBarButton p, final GlassBarButton q) =>
          _ItemIdentity.of(p) == _ItemIdentity.of(q) &&
              (p.menuChildren == null) == (q.menuChildren == null) &&
              (p.onPressed == null) == (q.onPressed == null) &&
              p.prominent == q.prominent &&
              p.sharesBackground == q.sharesBackground,
        (final GlassBarCustomItem p, final GlassBarCustomItem q) =>
          _ItemIdentity.of(p) == _ItemIdentity.of(q) &&
              Widget.canUpdate(p.child, q.child) &&
              p.sharesBackground == q.sharesBackground,
        (final GlassBarSearchItem p, final GlassBarSearchItem q) =>
          _ItemIdentity.of(p) == _ItemIdentity.of(q) &&
              identical(p.controller, q.controller),
        _ => false,
      };
      if (!same) return false;
    }
    return true;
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
      final slides = _slideRule?.shows;
      if (slides != null && seen.add(slides)) yield slides;
    }
  }
}
