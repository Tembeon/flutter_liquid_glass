import 'dart:math' as math;
import 'dart:ui';

import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/src/motions/glass_press.dart';
import 'package:apple_liquid_glass/src/motions/island_motion.dart'
    show GlassContainerTuning;
import 'package:apple_liquid_glass/src/motions/liquid_morph_tuning.dart';
import 'package:apple_liquid_glass/src/motions/tab_bar_layout.dart';
import 'package:flutter/foundation.dart';
import 'package:meta/meta.dart';

/// The measured tuning and geometry of the iOS 27 search field: a
/// UISearchController placed in the bottom toolbar, and the tab bar's
/// search tab.
@internal
abstract final class SearchTuning {
  /// The spring of the focus transition: the field widens, the toolbar's other
  /// items leave, the close button arrives.
  ///
  /// The search variant of the glass container: a duration of 0.25 and a
  /// bounce of 0.1 in SwiftUI's terms, critically damped at the same response
  /// under Reduce Motion, as every container variant.
  ///
  /// From UIKit's code (islands passport, "Timing").
  static const transitionSpring = GlassContainerTuning.search;

  /// The time from a focus change to the start of the transition; a focus
  /// that brings up the keyboard waits for it instead (see
  /// [SearchMotion.keyboardLag]).
  ///
  /// Fitted to an iPhone 16 Pro and the simulator (search passport, "Spec -
  /// bottom search toolbar").
  static const double transitionDelay = 0.067;

  /// The longest a focus waits for the keyboard before its transition
  /// starts anyway: this package's guard, not UIKit's (UIKit starts the
  /// transition when the keyboard or the active search items change, and
  /// has no timeout).
  static const double keyboardWaitLimit = 0.3;

  /// The space between the screen's sides and the focused bar.
  ///
  /// Measured (search passport, "Spec - bottom search toolbar").
  static const double focusedSideInset = 8;

  /// The space between the field and the close button of a tab bar's
  /// focused search.
  ///
  /// Measured (search-tab-bar passport, "Spec").
  static const double tabCloseGap = 8;

  /// The space between the keyboard and a tab bar's focused search (8,
  /// where the toolbar's search keeps [SearchBarGeometry.keyboardGap]).
  ///
  /// Measured (search-tab-bar passport, "Spec").
  static const double tabKeyboardGap = 8;

  /// The spring of a tab bar turning into a search field and back: the
  /// liquid morph ([LiquidMorphTuning.morph]), its Reduce Motion form
  /// included.
  ///
  /// From UIKit's code (liquid-morph-transitions passport, "Spec").
  static const tabSpring = LiquidMorphTuning.morph;

  /// The spring a tab bar's search field rises above the keyboard on when
  /// it takes the focus, and sinks back on when it loses it: critically
  /// damped, response 0.30.
  ///
  /// Fitted to an iPhone 16 Pro (search-tab-bar passport, "Spec").
  static const tabFocusSpring = Spring.response(0.3);

  /// The time from the lift of the tap on the search tab to the field
  /// taking the focus when the tab activates search, while the tab's morph
  /// still runs.
  ///
  /// Fitted to an iPhone 16 Pro (search-tab-bar passport, "Spec").
  static const double tabActivationDelay = 0.16;

  /// The time from the keyboard's first frame to the start of a tab bar
  /// search's rise.
  ///
  /// Fitted to an iPhone 16 Pro (search-tab-bar passport, "Spec").
  static const double tabKeyboardLag = 0.07;

  /// The time from the end of a tab bar search's focus to the start of its
  /// fall, which runs on [tabFocusSpring].
  ///
  /// Fitted to an iPhone 16 Pro (search-tab-bar passport, "Spec").
  static const double tabUnfocusDelay = 0.05;

  /// The spring of a stacked search field's presentation: one spring for the
  /// page and its field moving up until the field sits under the status bar,
  /// the field narrowing, the close button arriving and the navigation bar
  /// hiding (damping 0.8, response 0.34).
  ///
  /// Fitted to an iPhone 16 Pro (search passport, "Spec - stacked lift with
  /// bar buttons").
  static const stackedSpring = Spring.response(0.34, dampingRatio: 0.8);

  /// The spring a navigation bar's large title and items fade out on while a
  /// stacked field presents, starting with the rise.
  ///
  /// UIKit fades them in time, not by how far the page has risen.
  ///
  /// Fitted to an iPhone 16 Pro (search passport, "Spec - stacked lift with
  /// bar buttons").
  static const stackedFadeOutSpring = Spring.response(0.117);

  /// The spring they fade back in on as the field ends.
  ///
  /// Fitted to an iPhone 16 Pro (search passport, "Spec - stacked lift with
  /// bar buttons").
  static const stackedFadeInSpring = Spring.response(0.25, dampingRatio: 1.47);

  /// How long the fade back in waits after the page starts to come down.
  ///
  /// Fitted to an iPhone 16 Pro (search passport, "Spec - stacked lift with
  /// bar buttons").
  static const double stackedFadeInDelay = 0.083;

  /// The spring a stacked field's plain fill turns to glass on and back:
  /// damping 1.0, response 0.32.
  ///
  /// From UIKit's code.
  static const stackedGlassSpring = Spring.response(0.32);
}

/// The geometry of a tab bar with a search tab, at rest and searching.
///
/// See also:
///
///  * [searchTabLayout], which lays it out.
///  * [SearchBarGeometry], the toolbar's search.
@immutable
class SearchTabGeometry {
  /// Creates a geometry.
  const SearchTabGeometry({
    required this.bar,
    required this.search,
    required this.minimizedSearch,
    required this.tab,
    required this.field,
    required this.focusedField,
    required this.close,
    required this.accessory,
    required this.inlineAccessory,
    required this.searchingAccessory,
  });

  /// The tab bar at rest.
  final Rect bar;

  /// The search tab's circle at rest.
  final Rect search;

  /// The search tab's circle while the bar is minimized: the minimized
  /// bar's circle mirrored at the group's trailing end.
  final Rect minimizedSearch;

  /// The circle the tab bar becomes while searching: the selected tab's
  /// glyph.
  final Rect tab;

  /// The search field while searching.
  final Rect field;

  /// The search field focused above the keyboard.
  final Rect focusedField;

  /// The close button next to the focused field.
  final Rect close;

  /// A bottom accessory at rest: across the group, 8 above the bar.
  final Rect accessory;

  /// A bottom accessory beside the minimized bar: between its circle and
  /// the minimized search circle, 14 from each, as tall as they are.
  final Rect inlineAccessory;

  /// A bottom accessory while searching: 8 above the tab circle, from its
  /// leading edge to as far inside the group's trailing end (in landscape
  /// where it rests), left for the keyboard to cover.
  ///
  /// Measured on the iOS 27.2 simulator (search-tab-bar passport, "Search
  /// with `bottomAccessory`, landscape, and iPad").
  final Rect searchingAccessory;

  /// The bar group of a tab bar with a search tab in a box [width] wide,
  /// by [metrics]: the box less the bar's side inset at each side, at most
  /// a wide group's 640 points, at the middle.
  static ({double left, double width}) groupIn(
    double width,
    GlassTabBarMetrics metrics,
  ) {
    final group = math.min(
      math.max<double>(0, width - 2 * metrics.sideInset),
      metrics.hostedMaximum ?? double.infinity,
    );
    return (left: (width - group) / 2, width: group);
  }

  /// The share of the window's width a wide bar's focused field and close
  /// button take together, at the middle.
  ///
  /// Measured on the iOS 27.2 simulator, at one width, 594.32 of 874 points
  /// (search-tab-bar passport, "Search with `bottomAccessory`, landscape, and
  /// iPad").
  static const double wideFocusedShare = 0.68;
}

/// Lays out a tab bar [barWidth] wide with a search tab in a screen of [size],
/// above a keyboard [keyboard] tall, as iOS 27 does, by [metrics].
///
/// [rtl] mirrors it.
///
/// At rest the bar, [TabBarLayout.circleGap] and the search circle stand as one
/// group ([SearchTabGeometry.groupIn]) [bottomInset] above the bottom,
/// [GlassTabBarMetrics.bottomInset] by default; searching, the bar is the
/// minimized bar's circle at the group's leading end and the field stands
/// [SearchBarGeometry.gap] after it, level with it, to the group's trailing end
/// less the circle's inset. A compact bar: bar and circle 21 from the sides
/// and bottom, the tab circle 28 from the side and bottom, the field to 28
/// from the side; focused, the field 8 from the side, the close button 8
/// after it, 8 above the keyboard. A wide bar: a 44 point circle in a group
/// at most 640 wide; focused, the field and the close button 8 after it at
/// the middle, [SearchTabGeometry.wideFocusedShare] of the width together,
/// 8 above the keyboard.
///
/// Measured on the iOS 27 simulator (search-tab-bar passport, "Spec" and
/// "Search with `bottomAccessory`, landscape, and iPad"). Not measured:
/// searching in a wide bar, which follows the compact rule.
///
/// See also:
///
///  * [searchBarLayout], the toolbar's search.
SearchTabGeometry searchTabLayout({
  required Size size,
  required double barWidth,
  double keyboard = 0,
  bool rtl = false,
  GlassTabBarMetrics metrics = GlassTabBarMetrics.compact,
  double? bottomInset,
}) {
  final w = size.width;
  final circle = metrics.circleSize;
  final group = SearchTabGeometry.groupIn(w, metrics);
  final barTop =
      size.height - (bottomInset ?? metrics.bottomInset) - metrics.height;
  final inset = metrics.minimizedInset;
  final h = metrics.minimizedSize;
  final groupRight = group.left + group.width;
  final tab = Rect.fromLTWH(
    group.left + inset,
    barTop + metrics.height - inset - h,
    h,
    h,
  );
  final minimizedSearch = Rect.fromLTWH(groupRight - inset - h, tab.top, h, h);
  const accessoryGap = TabBarLayout.accessoryGap;
  const accessoryHeight = TabBarLayout.accessoryHeight;
  final focusedHeight = metrics.searchFieldHeight;
  final focusedTop =
      size.height - keyboard - SearchTuning.tabKeyboardGap - focusedHeight;
  final (focusedLeft, focusedRight) = switch (metrics.searchFieldShare) {
    null => (
      SearchTuning.focusedSideInset,
      w - SearchTuning.focusedSideInset,
    ),
    final share => (w * (1 - share) / 2, w * (1 + share) / 2),
  };
  final close = Rect.fromLTWH(
    focusedRight - focusedHeight,
    focusedTop,
    focusedHeight,
    focusedHeight,
  );
  final geometry = SearchTabGeometry(
    bar: Rect.fromLTWH(group.left, barTop, barWidth, metrics.height),
    search: Rect.fromLTWH(
      groupRight - circle,
      barTop + (metrics.height - circle) / 2,
      circle,
      circle,
    ),
    minimizedSearch: minimizedSearch,
    tab: tab,
    field: Rect.fromLTRB(
      tab.right + SearchBarGeometry.gap,
      tab.top,
      groupRight - inset,
      tab.bottom,
    ),
    focusedField: Rect.fromLTRB(
      focusedLeft,
      focusedTop,
      close.left - SearchTuning.tabCloseGap,
      focusedTop + focusedHeight,
    ),
    close: close,
    accessory: Rect.fromLTWH(
      group.left,
      barTop - accessoryGap - accessoryHeight,
      group.width,
      accessoryHeight,
    ),
    inlineAccessory: Rect.fromLTRB(
      tab.right + TabBarLayout.inlineGap,
      tab.top,
      minimizedSearch.left - TabBarLayout.inlineGap,
      tab.top + metrics.inlineAccessoryHeight,
    ),
    searchingAccessory: Rect.fromLTRB(
      tab.left,
      tab.top - accessoryGap - accessoryHeight,
      groupRight - inset,
      tab.top - accessoryGap,
    ),
  );
  if (!rtl) return geometry;
  Rect mirror(Rect r) =>
      Rect.fromLTRB(w - r.right, r.top, w - r.left, r.bottom);
  return SearchTabGeometry(
    bar: mirror(geometry.bar),
    search: mirror(geometry.search),
    minimizedSearch: mirror(geometry.minimizedSearch),
    tab: mirror(geometry.tab),
    field: mirror(geometry.field),
    focusedField: mirror(geometry.focusedField),
    close: mirror(geometry.close),
    accessory: mirror(geometry.accessory),
    inlineAccessory: mirror(geometry.inlineAccessory),
    searchingAccessory: mirror(geometry.searchingAccessory),
  );
}

/// The focus transition of an iOS 27 search field.
///
/// One progress, 0 at rest and 1 focused, drives the whole transition on
/// [SearchTuning.transitionSpring], starting
/// [SearchTuning.transitionDelay] after the change: the field's
/// frame, the close button arriving (its opacity is the progress, its
/// scale 1.2 at nothing) and the toolbar's other items leaving the same
/// way in reverse. A change in the middle of another reverses from where
/// it stands, velocity included. A focus that brings up the keyboard waits
/// for it ([focusAfterKeyboard], [keyboardRose]).
///
/// The progress rests within 0.001 of its travel. NEAR: the field lands by
/// up to 0.3 pt over a 300 pt rise, looser than [MotionRest.length];
/// resting at 0.1 pt keeps a cancel two frames longer.
///
/// The field's touch lift is the glass search field's own press
/// ([GlassPress.search]).
///
/// Times are seconds on the motion's timeline.
///
/// See also:
///
///  * [searchBarLayout], the bar it moves between its two configurations.
///  * `SearchTabMotion`, the focus of a tab bar's search.
///  * `StackedSearchMotion`, a field stacked under a navigation bar.
final class SearchMotion extends Motion {
  /// Creates the motion of a resting field, stepped by [clock] on screen.
  SearchMotion({MotionClock? clock})
    : this._(SearchTuning.transitionSpring, clock: clock);

  SearchMotion._(Spring spring, {super.clock})
    : _progress = MotionValue<double>(0, spring: spring, restDistance: _rest) {
    own(_progress);
  }

  final MotionValue<double> _progress;
  bool _focused = false;
  bool _waiting = false;

  static double _rest() => 1e-3;

  static const _turn = #turn;

  /// The time from the keyboard's first frame to the start of a focus
  /// transition: UIKit holds the transition of a focus that brings up the
  /// keyboard until the keyboard starts to rise.
  ///
  /// Fitted to an iPhone 16 Pro (search passport, "Spec - bottom search
  /// toolbar").
  static const double keyboardLag = 0.015;

  /// The scale an item appears from and leaves at, around its center,
  /// while it fades: the close button arrives from this, the toolbar's other
  /// items leave toward it.
  ///
  /// Measured (search passport, "Spec - bottom search toolbar").
  static const double appearScale = 1.2;

  /// The blur of an item at the start of its appearance, in logical pixels.
  ///
  /// Source not recorded.
  static const double appearBlur = 10;

  /// Whether the field is focused or heading there.
  bool get isFocused => _focused;

  /// Whether a focus waits for the keyboard to start rising.
  bool get waitsForKeyboard => _waiting;

  /// The focus progress: 0 at rest, 1 focused.
  double get progress => _progress.valueAt(now);

  /// Focuses the field at time [t]; the transition starts [delay] seconds
  /// later.
  void focus(double t, {double delay = SearchTuning.transitionDelay}) =>
      _turnTo(t, focused: true, delay: delay);

  /// Ends the search at time [t]; the transition starts [delay] seconds
  /// later.
  void unfocus(double t, {double delay = SearchTuning.transitionDelay}) =>
      _turnTo(t, focused: false, delay: delay);

  /// Focuses the field at time [t] while the keyboard is still to rise:
  /// the transition waits for [keyboardRose], and starts anyway [limit]
  /// seconds later.
  void focusAfterKeyboard(
    double t, {
    double limit = SearchTuning.keyboardWaitLimit,
  }) {
    advance(t);
    if (_focused) return;
    _focused = true;
    _waiting = true;
    at(t + limit, _arrive, slot: _turn);
  }

  /// The keyboard started rising at time [t]: a waiting focus starts its
  /// transition [lag] seconds later.
  void keyboardRose(double t, {required double lag}) {
    advance(t);
    if (!_waiting) return;
    _waiting = false;
    at(t + lag, _arrive, slot: _turn);
  }

  /// Puts the transition at rest, focused or not, at time [t].
  void snap(double t, {required bool focused}) {
    advance(t);
    _focused = focused;
    _waiting = false;
    unschedule(_turn);
    changed();
    _progress.snap(t, focused ? 1 : 0);
  }

  void _turnTo(double t, {required bool focused, required double delay}) {
    advance(t);
    if (_focused == focused) return;
    _focused = focused;
    _waiting = false;
    at(t + delay, (s) => _progress.retarget(s, focused ? 1 : 0), slot: _turn);
  }

  void _arrive(double t) {
    _waiting = false;
    _progress.retarget(t, 1);
  }

  /// The scale of an item that is [presence] there (0 gone, 1 fully
  /// there): [SearchMotion.appearScale] at nothing.
  static double appearScaleFor(double presence) =>
      1 + (SearchMotion.appearScale - 1) * (1 - presence.clamp(0.0, 1.0));
}

/// Package-internal members of [SearchMotion].
@internal
extension SearchMotionInternal on SearchMotion {
  /// Creates the focus of a tab bar's search field, which rides
  /// [SearchTuning.tabFocusSpring].
  static SearchMotion tabFocus({MotionClock? clock}) =>
      SearchMotion._(SearchTuning.tabFocusSpring, clock: clock);

  /// The spring the navigation bar, its large title and the page rise on, out
  /// of the way, as the toolbar's search takes the focus: damping 0.8, response
  /// 0.34.
  ///
  /// The bar is back at rest in the first frame of a cancel.
  ///
  /// Fitted to an iPhone 16 Pro: it is the in-place search bar's spring
  /// ([SearchTuning.stackedSpring]). NEAR: a 27.2 simulator film of the
  /// toolbar's search fits 0.30 / 0.82 on its tail.
  static const toolbarBarSpring = Spring.response(0.34, dampingRatio: 0.8);

  /// The spring the navigation bar's items and inline title fade back in on
  /// after a cancel of the toolbar's search, from [toolbarFadeInDelay] after
  /// it.
  ///
  /// Source not recorded.
  static const toolbarFadeInSpring = Spring.response(0.34, dampingRatio: 0.8);

  /// Seconds the items wait after the cancel before they fade back in.
  ///
  /// Source not recorded.
  static const double toolbarFadeInDelay = 0.06;
}

/// The geometry of a bottom search bar in one configuration: the field,
/// the close button and the toolbar items around the field.
///
/// See also:
///
///  * [searchBarLayout], which lays it out.
///  * [SearchMotion], which moves between two of them.
@immutable
class SearchBarGeometry {
  /// Creates a geometry.
  const SearchBarGeometry({
    required this.field,
    required this.close,
    required this.leading,
    required this.trailing,
  });

  /// The field's capsule.
  final Rect field;

  /// Where the close button sits in this configuration.
  final Rect close;

  /// The items before the field, in order.
  final List<Rect> leading;

  /// The items after the field, in order.
  final List<Rect> trailing;

  /// The height of the field, the close button and the toolbar's items.
  ///
  /// Measured (search passport, "Spec - bottom search toolbar").
  static const double fieldHeight = 48;

  /// The space between the screen's sides and the bar at rest, and between the
  /// screen's bottom and the bar.
  ///
  /// Measured (search passport, "Spec - bottom search toolbar").
  static const double restInset = 28;

  /// The space between the keyboard (or the screen's bottom) and the
  /// focused bar.
  ///
  /// Measured (search passport, "Spec - bottom search toolbar").
  static const double keyboardGap = 10;

  /// The space between the field and its neighbours.
  ///
  /// Measured (search passport, "Spec - bottom search toolbar").
  static const double gap = 12;
}

/// Lays out a bottom search bar [width] wide whose capsules' bottom edge is at
/// [bottom]: at rest ([focused] false) the [leading] and [trailing] item widths
/// around a flexible field, [SearchBarGeometry.restInset] from the sides;
/// focused, the field and the close button, [SearchTuning.focusedSideInset]
/// from the sides.
///
/// Items absent from a configuration still get the slot they would take there,
/// so they can arrive from it. [rtl] mirrors everything.
///
/// See also:
///
///  * [SearchBarGeometry], what it returns.
///  * [searchTabLayout], a tab bar's search.
SearchBarGeometry searchBarLayout({
  required double width,
  required double bottom,
  required bool focused,
  List<double> leading = const [],
  List<double> trailing = const [],
  bool rtl = false,
}) {
  const h = SearchBarGeometry.fieldHeight;
  const gap = SearchBarGeometry.gap;
  final inset = focused
      ? SearchTuning.focusedSideInset
      : SearchBarGeometry.restInset;
  final top = bottom - h;
  final lead = <Rect>[];
  var x = inset;
  for (final w in leading) {
    lead.add(Rect.fromLTWH(x, top, w, h));
    x += w + gap;
  }
  final trail = <Rect>[];
  var right = width - inset;
  for (final w in trailing.reversed) {
    trail.insert(0, Rect.fromLTWH(right - w, top, w, h));
    right -= w + gap;
  }
  final close = Rect.fromLTWH(width - inset - h, top, h, h);
  final Rect field;
  if (focused) {
    field = Rect.fromLTRB(inset, top, close.left - gap, bottom);
  } else {
    final left = leading.isEmpty ? inset : lead.last.right + gap;
    final end = trailing.isEmpty ? width - inset : trail.first.left - gap;
    field = Rect.fromLTRB(left, top, end, bottom);
  }
  if (!rtl) {
    return SearchBarGeometry(
      field: field,
      close: close,
      leading: lead,
      trailing: trail,
    );
  }
  Rect mirror(Rect r) =>
      Rect.fromLTRB(width - r.right, r.top, width - r.left, r.bottom);
  return SearchBarGeometry(
    field: mirror(field),
    close: mirror(close),
    leading: [for (final r in lead) mirror(r)],
    trailing: [for (final r in trail) mirror(r)],
  );
}
