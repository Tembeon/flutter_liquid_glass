import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/src/motions/bar_frames.dart';
import 'package:apple_liquid_glass/src/motions/search_motion.dart';
import 'package:flutter/painting.dart';
import 'package:meta/meta.dart';

/// The geometry of a bar's glass buttons, in points.
///
/// Fidelity: a value from another source says so on itself.
///
/// Measured: the view frames iOS 27 lays out on an iPhone 16 Pro (402
/// points) and on the iPhone 18 Pro Max simulator (440 points) (bars
/// passport, "Spec - metrics").
///
/// See also:
///
///  * [GlassBarButtonSpec] and [GlassBarCapsuleSpec], what it sizes.
///  * [layoutGlassBar], which lays a bar out with it.
@immutable
class GlassBarMetrics {
  /// Creates metrics from explicit values.
  const GlassBarMetrics({
    required this.capsuleHeight,
    required this.buttonHeight,
    required this.capsulePadding,
    required this.buttonGap,
    required this.labelPadding,
    required this.iconPadding,
    required this.iconSize,
    this.groupGap = 12,
    this.backChevronInset = 12,
    this.backChevronWidth = 16.33,
    this.backChevronGap = 6,
    this.backTrailingPadding = 17,
    this.loneIconHugsGlyph = false,
  });

  /// The height of a capsule; no capsule is narrower.
  final double capsuleHeight;

  /// The height of a button inside its capsule.
  final double buttonHeight;

  /// The space between a capsule's edge and its first and last buttons.
  final double capsulePadding;

  /// The space between two buttons of one capsule.
  final double buttonGap;

  /// The space between two capsules of one run.
  final double groupGap;

  /// The space on each side of a button's label.
  final double labelPadding;

  /// The space on each side of a button's icon.
  final double iconPadding;

  /// The box icons are laid out in: a lone icon's capsule is round, the
  /// button [iconSize] plus twice [iconPadding] wide.
  final double iconSize;

  /// The space between a back button's leading edge and its chevron.
  final double backChevronInset;

  /// The width of the back chevron.
  final double backChevronWidth;

  /// The space between the back chevron and its label.
  final double backChevronGap;

  /// The space after the back button's label.
  final double backTrailingPadding;

  /// Whether a lone icon's capsule stays round while its glyph fits its button,
  /// and a wider glyph widens it unpadded: true for navigation bars.
  ///
  /// Toolbars pad a lone icon as any other (no toolbar read).
  ///
  /// Measured on the iOS 27.2 iPad Pro 11 inch simulator.
  final bool loneIconHugsGlyph;

  /// The narrowest a button gets: as wide as a lone icon's.
  double get minButtonWidth => iconSize + 2 * iconPadding;

  /// These metrics with the given fields replaced.
  GlassBarMetrics copyWith({
    double? capsuleHeight,
    double? buttonHeight,
    double? capsulePadding,
    double? buttonGap,
    double? labelPadding,
    double? iconPadding,
    double? iconSize,
    double? groupGap,
    double? backChevronInset,
    double? backChevronWidth,
    double? backChevronGap,
    double? backTrailingPadding,
    bool? loneIconHugsGlyph,
  }) => GlassBarMetrics(
    capsuleHeight: capsuleHeight ?? this.capsuleHeight,
    buttonHeight: buttonHeight ?? this.buttonHeight,
    capsulePadding: capsulePadding ?? this.capsulePadding,
    buttonGap: buttonGap ?? this.buttonGap,
    labelPadding: labelPadding ?? this.labelPadding,
    iconPadding: iconPadding ?? this.iconPadding,
    iconSize: iconSize ?? this.iconSize,
    groupGap: groupGap ?? this.groupGap,
    backChevronInset: backChevronInset ?? this.backChevronInset,
    backChevronWidth: backChevronWidth ?? this.backChevronWidth,
    backChevronGap: backChevronGap ?? this.backChevronGap,
    backTrailingPadding: backTrailingPadding ?? this.backTrailingPadding,
    loneIconHugsGlyph: loneIconHugsGlyph ?? this.loneIconHugsGlyph,
  );

  /// The metrics between [a] and [b] at [t]; a null end, and whether a lone
  /// icon hugs its glyph, jump to the other at the middle.
  static GlassBarMetrics? lerp(
    GlassBarMetrics? a,
    GlassBarMetrics? b,
    double t,
  ) {
    if (identical(a, b)) return a;
    if (a == null || b == null) return t < 0.5 ? a : b;
    double at(double Function(GlassBarMetrics m) value) =>
        lerpDouble(value(a), value(b), t)!;
    return GlassBarMetrics(
      capsuleHeight: at((m) => m.capsuleHeight),
      buttonHeight: at((m) => m.buttonHeight),
      capsulePadding: at((m) => m.capsulePadding),
      buttonGap: at((m) => m.buttonGap),
      labelPadding: at((m) => m.labelPadding),
      iconPadding: at((m) => m.iconPadding),
      iconSize: at((m) => m.iconSize),
      groupGap: at((m) => m.groupGap),
      backChevronInset: at((m) => m.backChevronInset),
      backChevronWidth: at((m) => m.backChevronWidth),
      backChevronGap: at((m) => m.backChevronGap),
      backTrailingPadding: at((m) => m.backTrailingPadding),
      loneIconHugsGlyph: t < 0.5 ? a.loneIconHugsGlyph : b.loneIconHugsGlyph,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GlassBarMetrics &&
      other.capsuleHeight == capsuleHeight &&
      other.buttonHeight == buttonHeight &&
      other.capsulePadding == capsulePadding &&
      other.buttonGap == buttonGap &&
      other.labelPadding == labelPadding &&
      other.iconPadding == iconPadding &&
      other.iconSize == iconSize &&
      other.groupGap == groupGap &&
      other.backChevronInset == backChevronInset &&
      other.backChevronWidth == backChevronWidth &&
      other.backChevronGap == backChevronGap &&
      other.backTrailingPadding == backTrailingPadding &&
      other.loneIconHugsGlyph == loneIconHugsGlyph;

  @override
  int get hashCode => Object.hash(
    capsuleHeight,
    buttonHeight,
    capsulePadding,
    buttonGap,
    labelPadding,
    iconPadding,
    iconSize,
    groupGap,
    backChevronInset,
    backChevronWidth,
    backChevronGap,
    backTrailingPadding,
    loneIconHugsGlyph,
  );

  /// A navigation bar's buttons: a lone icon's capsule is a round 44, which
  /// sets the 22 point icon box.
  ///
  /// An iPad's bar has the same buttons.
  ///
  /// Measured on an iPhone 16 Pro and the iOS 27.2 iPad Pro 11 inch
  /// simulator (bars passport, "Spec - metrics").
  static const navigation = GlassBarMetrics(
    capsuleHeight: 44,
    buttonHeight: 36,
    capsulePadding: 4,
    buttonGap: 16,
    labelPadding: 12,
    iconPadding: 7,
    iconSize: 22,
    loneIconHugsGlyph: true,
  );

  /// The buttons of iPhone Duo's taller navigation bar: 48 point capsules
  /// holding 40 point buttons 4 in, a lone icon's capsule a round 48, a
  /// label's 12 a side as in [navigation].
  ///
  /// Measured on the iOS 27.2 iPhone Duo simulator. NEAR: the 16 points
  /// between icons and their 9 point padding are read back from capsule
  /// widths, not item frames, and iOS widens an icon's button by its glyph,
  /// wider than the 22 point box here for most symbols, so its eight icons
  /// stand about 5 points wider and its ten about 10.
  static const tallNavigation = GlassBarMetrics(
    capsuleHeight: 48,
    buttonHeight: 40,
    capsulePadding: 4,
    buttonGap: 16,
    labelPadding: 12,
    iconPadding: 9,
    iconSize: 22,
    loneIconHugsGlyph: true,
  );

  /// A toolbar's buttons; a lone icon's capsule is round.
  ///
  /// Measured on an iPhone 16 Pro (bars passport, "Spec - metrics").
  static const toolbar = GlassBarMetrics(
    capsuleHeight: SearchBarGeometry.fieldHeight,
    buttonHeight: 38,
    capsulePadding: 5,
    buttonGap: 14,
    labelPadding: 11,
    iconPadding: 8,
    iconSize: 22,
  );

  /// A toolbar's buttons in a window compact in height, a phone in
  /// landscape: 44 point capsules.
  ///
  /// Measured on the iOS 27.2 iPhone 16 Pro simulator (toolbar passport,
  /// "Which height when"). NEAR: only the capsule's height is measured
  /// there; its buttons keep [toolbar]'s 5 points around them, 34 tall, and
  /// its spacing and icons.
  static const compactToolbar = GlassBarMetrics(
    capsuleHeight: 44,
    buttonHeight: 34,
    capsulePadding: 5,
    buttonGap: 14,
    labelPadding: 11,
    iconPadding: 8,
    iconSize: 22,
  );
}

/// What a bar button shows, which sets how its content is padded.
enum GlassBarButtonKind {
  /// An icon, padded by [GlassBarMetrics.iconPadding].
  icon,

  /// A label, padded by [GlassBarMetrics.labelPadding].
  label,

  /// The back button: a chevron and an optional label, alone in its
  /// capsule, which it fills.
  back,

  /// Content of the app's own, at its laid-out width.
  custom,
}

/// One button to lay out.
///
/// See also:
///
///  * [GlassBarCapsuleSpec], the capsule its buttons share.
///  * [layoutGlassBar], which places them.
@immutable
class GlassBarButtonSpec {
  /// A button [id] whose content is [contentWidth] wide.
  const GlassBarButtonSpec(this.id, this.contentWidth, this.kind);

  /// The button's identity across layouts.
  final Object id;

  /// The width of its content: the icon, the label, or for a back button
  /// its label alone (0 for none).
  final double contentWidth;

  /// What the button shows.
  final GlassBarButtonKind kind;
}

/// One capsule to lay out: adjacent buttons sharing one piece of glass.
///
/// See also:
///
///  * [GlassBarButtonSpec], one of its buttons.
///  * [layoutGlassBar], which places them.
@immutable
class GlassBarCapsuleSpec {
  /// A capsule of [buttons], [spaceBefore] further from the capsule before
  /// it than the bar's gap.
  const GlassBarCapsuleSpec(this.buttons, {this.spaceBefore = 0});

  /// The buttons, in reading order.
  final List<GlassBarButtonSpec> buttons;

  /// The room a fixed space leaves before the capsule, on top of the
  /// bar's gap.
  final double spaceBefore;
}

/// The identity of a button whose id another button of the same bar took
/// before it: the [index]-th repeat of [id] in reading order (from 1), as
/// UIKit's unique semantic id pairs a semantic id with an index.
@immutable
class GlassBarItemId {
  /// Identifies the [index]-th repeat of [id].
  const GlassBarItemId(this.id, this.index);

  /// The id the button carries.
  final Object id;

  /// How many buttons of the bar carry [id] before this one.
  final int index;

  @override
  bool operator ==(Object other) =>
      other is GlassBarItemId && other.id == id && other.index == index;

  @override
  int get hashCode => Object.hash(id, index);

  @override
  String toString() => 'GlassBarItemId($id, $index)';
}

/// The part of a bar a capsule belongs to: the run before the title, the
/// runs a toolbar's flexible spaces leave between the ends, or the run
/// after it.
///
/// It is the [GlassBarCapsuleLayout.segment] of a leading or trailing
/// capsule; a capsule of the center runs carries the pair of [center] and
/// the run's index, so a change pairs capsules only within one run.
enum GlassBarSegment {
  /// The run that starts at the leading side.
  leading,

  /// The runs between the leading and trailing ones.
  center,

  /// The run that ends at the trailing side.
  trailing,
}

/// Lays out a bar [width] wide with its capsules' top at [top]: [leading] from
/// [leadingInset], [trailing] ending [trailingInset] from the far side, and
/// each of [center], the runs a toolbar's flexible spaces leave between them,
/// centered in an equal share of the room between; capsules of a run
/// [GlassBarMetrics.groupGap] apart.
///
/// Capsules are anonymous, keyed by their place from their run's edge, so a
/// change pairs them by the nearest center within their segment, as UIKit's
/// bars pair their groups. [rtl] mirrors the bar.
///
/// See also:
///
///  * [overflowGlassNavigationBar] and [overflowGlassToolbar], which pick
///    what stays when a bar is too narrow.
List<GlassBarCapsuleLayout> layoutGlassBar({
  required List<GlassBarCapsuleSpec> leading,
  required List<GlassBarCapsuleSpec> trailing,
  required double width,
  required double top,
  required double leadingInset,
  required double trailingInset,
  required GlassBarMetrics metrics,
  List<List<GlassBarCapsuleSpec>> center = const [],
  bool rtl = false,
}) {
  final out = <GlassBarCapsuleLayout>[];
  var x = leadingInset;
  for (var i = 0; i < leading.length; i++) {
    x += leading[i].spaceBefore;
    final c = _capsule(leading[i], x, top, metrics, GlassBarSegment.leading, i);
    out.add(c);
    x = c.rect.right + metrics.groupGap;
  }
  final leadingEnd = leading.isEmpty ? leadingInset : x - metrics.groupGap;
  var right = width - trailingInset;
  for (var i = 0; i < trailing.length; i++) {
    final c = _capsule(
      trailing[trailing.length - 1 - i],
      0,
      top,
      metrics,
      GlassBarSegment.trailing,
      i,
    );
    final shifted = _shift(c, right - c.rect.width);
    out.add(shifted);
    right =
        shifted.rect.left -
        metrics.groupGap -
        trailing[trailing.length - 1 - i].spaceBefore;
  }
  final trailingStart = trailing.isEmpty
      ? width - trailingInset
      : right + metrics.groupGap;
  if (center.isNotEmpty) {
    final share = (trailingStart - leadingEnd) / center.length;
    for (var r = 0; r < center.length; r++) {
      final segment = (GlassBarSegment.center, r);
      final run = [
        for (var i = 0; i < center[r].length; i++)
          _capsule(center[r][i], 0, top, metrics, segment, i),
      ];
      if (run.isEmpty) continue;
      final runWidth = _runWidth(center[r], metrics);
      var cx = leadingEnd + share * r + (share - runWidth) / 2;
      for (var i = 0; i < run.length; i++) {
        cx += center[r][i].spaceBefore;
        out.add(_shift(run[i], cx));
        cx += run[i].rect.width + metrics.groupGap;
      }
    }
  }
  if (!rtl) return out;
  return [
    for (final c in out)
      GlassBarCapsuleLayoutInternal.withItems(
        c.id,
        _mirror(c.rect, width),
        [
          for (final i in c.items)
            GlassBarItemLayout(i.id, _mirror(i.rect, width)),
        ],
        segment: c.segment,
        anonymous: c.anonymous,
      ),
  ];
}

/// The space between two parts of a navigation bar that have width: its
/// leading items, its title and its trailing items.
const double _partSpacing = 12;

/// What a navigation bar's resolution leaves unfilled or overfilled
/// without counting it.
const double _slack = 1e-4;

/// The narrowest a navigation bar's title truncates to before it goes
/// whole, at every text size.
///
/// Measured on the iOS 27.2 simulator.
const double glassBarTitleMinWidth = 75;

/// Whether a navigation bar's title [natural] points wide shows in [room]
/// points, truncated where it does not fit, as iOS 27 decides: a title
/// wider than [glassBarTitleMinWidth] truncates down to it and then goes
/// whole; a narrower one truncates down to nothing.
///
/// Measured on the iOS 27.2 simulator.
bool glassBarTitleShows(double natural, double room) =>
    natural > glassBarTitleMinWidth
    ? room >= glassBarTitleMinWidth - _slack
    : room > 0;

/// Which buttons of a navigation bar keep their place in a bar [width]
/// wide, and which go into the overflow menu of [more], as iOS 27's bar
/// decides.
///
/// The bar's parts stand 12 points apart between [leadingInset] and
/// [trailingInset]: [fixed], the leading capsules that always stay (the
/// back button, a container's), the page's [leading] capsules, the title,
/// [title] points wide (0 for none), and the [trailing] capsules. Where
/// they do not fit, one part after another narrows by as much as the bar
/// still lacks, or whole where that saves no more or the part goes only
/// whole, and room a part frees is not handed to another: the title
/// truncates, to [glassBarTitleMinWidth] for a wider one, then goes; the
/// trailing side overflows, down to [more] alone; then the leading
/// capsules go into the menu, all of them at once. A title with a menu
/// ([titleMenu]) keeps its width until the trailing side is down to [more]
/// alone, and then gives it up before the leading capsules go; in a
/// [regularWidth] bar a wider one truncates to [glassBarTitleMinWidth]
/// first.
///
/// When a side overflows, or a title with a menu has no room left, [more]
/// takes its place at the trailing end first and the bar is resolved again
/// with it. A trailing side of one button never overflows on its own. Then
/// the trailing buttons come back
/// one by one, by [trailingPriorities] (higher first, one per button in
/// reading order) and then from the leading side, until one would make the
/// side wider than its room: it and every one after it go into the menu.
/// The kept buttons keep their order and capsules; [more] joins the last
/// capsule when that holds only icons and none of [apart], the buttons
/// that stand in a capsule of their own (a prominent one, one with no
/// shared glass), else stands alone in a round capsule.
///
/// Returns the leading and trailing sides as they show, the buttons in
/// the menu, the leading ones first, each side in the order its buttons
/// come back (by [leadingPriorities], then from the leading side): the
/// menu's order, none when all fit; the width the title resolves to, at or
/// below 0 where it has none; and whether [more] shows.
///
/// Measured on the iOS 27.2 simulator (bars passport, "Recheck: overflow,
/// styles, title menu, back modes").
///
/// See also:
///
///  * [overflowGlassToolbar], the toolbar's.
///  * [layoutGlassBar], which lays out what stays.
({
  List<GlassBarCapsuleSpec> leading,
  List<GlassBarCapsuleSpec> trailing,
  List<Object> overflowed,
  double title,
  bool more,
})
overflowGlassNavigationBar({
  required List<GlassBarCapsuleSpec> fixed,
  required List<GlassBarCapsuleSpec> leading,
  required List<GlassBarCapsuleSpec> trailing,
  required List<int> leadingPriorities,
  required List<int> trailingPriorities,
  required GlassBarButtonSpec more,
  required double width,
  required double leadingInset,
  required double trailingInset,
  required GlassBarMetrics metrics,
  double title = 0,
  bool titleMenu = false,
  bool regularWidth = false,
  Set<Object> apart = const {},
}) {
  final leadingButtons = [for (final c in leading) ...c.buttons];
  final trailingButtons = [for (final c in trailing) ...c.buttons];
  assert(
    leadingPriorities.length == leadingButtons.length &&
        trailingPriorities.length == trailingButtons.length,
    'one priority per button',
  );
  final available = width - leadingInset - trailingInset;
  final leadingWidth = _runWidth(leading, metrics);
  final trailingWidth = _runWidth(trailing, metrics);

  // The widths the leading side, the title and the trailing side resolve
  // to, the trailing side [full] points wide at rest and [least] at its
  // narrowest.
  ({double leading, double title, double trailing}) resolve(
    double full,
    double least,
  ) {
    const fixedPart = 0;
    const leadingPart = 1;
    const titlePart = 2;
    const trailingPart = 3;
    final parts = <int, _Part>{
      if (fixed.isNotEmpty)
        fixedPart: (width: _runWidth(fixed, metrics), gives: []),
      if (leading.isNotEmpty)
        leadingPart: (
          width: leadingWidth,
          gives: [(priority: titleMenu ? 26 : 10, width: 0.0, whole: true)],
        ),
      if (title > 0)
        titlePart: (
          width: title,
          gives: [
            if (title > glassBarTitleMinWidth)
              (
                priority: titleMenu && !regularWidth ? 20 : 6,
                width: glassBarTitleMinWidth,
                whole: false,
              ),
            (
              priority: titleMenu ? 25 : 7,
              width: 0.0,
              whole: title > glassBarTitleMinWidth,
            ),
          ],
        ),
      if (full > 0)
        trailingPart: (
          width: full,
          gives: [(priority: titleMenu ? 8 : 9, width: least, whole: false)],
        ),
    };
    final widths = _resolveWidths(parts, available);
    return (
      leading: widths[leadingPart] ?? 0,
      title: widths[titlePart] ?? 0,
      trailing: widths[trailingPart] ?? 0,
    );
  }

  final first = resolve(
    trailingWidth,
    trailingButtons.length < 2 ? trailingWidth : 0,
  );
  if (first.leading >= leadingWidth - _slack &&
      first.trailing >= trailingWidth - _slack &&
      (!titleMenu || title <= 0 || first.title > 0)) {
    return (
      leading: [...fixed, ...leading],
      trailing: trailing,
      overflowed: const <Object>[],
      title: first.title,
      more: false,
    );
  }
  final every = {for (var i = 0; i < trailingButtons.length; i++) i};
  final target = resolve(
    _runWidth(_keeping(trailing, every, more, apart), metrics),
    _runWidth(_keeping(trailing, const {}, more, apart), metrics),
  );
  final trailingOrder = _admission(trailingPriorities);
  var kept = <int>{};
  var shown = _keeping(trailing, kept, more, apart);
  for (final i in trailingOrder) {
    final next = {...kept, i};
    final run = _keeping(trailing, next, more, apart);
    if (_runWidth(run, metrics) > target.trailing + _slack) break;
    kept = next;
    shown = run;
  }
  final keepsLeading = target.leading >= leadingWidth - _slack;
  return (
    leading: [...fixed, if (keepsLeading) ...leading],
    trailing: shown,
    overflowed: [
      if (!keepsLeading)
        for (final i in _admission(leadingPriorities)) leadingButtons[i].id,
      for (final i in trailingOrder)
        if (!kept.contains(i)) trailingButtons[i].id,
    ],
    title: target.title,
    more: true,
  );
}

/// Which buttons of a toolbar keep their place in a bar [width] wide, and
/// which go into the overflow menu of [more], by iOS 27's element
/// priorities: the toolbar runs the navigation bar's priorities, its centre
/// elements overflowing first, then its trailing ones, then its leading
/// ones.
///
/// The runs stand between [leadingInset] and [trailingInset], 12 points
/// apart: [leading], the [center] runs and [trailing], each a run of
/// capsules [GlassBarMetrics.groupGap] apart. While they do not fit with
/// [more] at the end of the last run that shows, buttons go into the menu
/// one by one: the center runs' first, then the trailing run's, then the
/// leading run's, each run's in the reverse of the order they come back in
/// by [priorities] (one list per run, leading, center runs, trailing; higher
/// first, then from the leading side). The kept buttons keep their order
/// and capsules; [more] joins the last capsule when that holds only icons
/// and none of [apart], else stands alone in a round capsule.
///
/// Returns the runs as they show, the buttons in the menu in reading
/// order, none when all fit, and whether [more] shows.
///
/// From UIKit's code (toolbar passport, "Overflow, leading spill and centre
/// groups"). Not measured: the toolbar's own overflow.
///
/// See also:
///
///  * [overflowGlassNavigationBar], the navigation bar's.
///  * [layoutGlassBar], which lays out what stays.
({
  List<GlassBarCapsuleSpec> leading,
  List<List<GlassBarCapsuleSpec>> center,
  List<GlassBarCapsuleSpec> trailing,
  List<Object> overflowed,
  bool more,
})
overflowGlassToolbar({
  required List<GlassBarCapsuleSpec> leading,
  required List<List<GlassBarCapsuleSpec>> center,
  required List<GlassBarCapsuleSpec> trailing,
  required List<List<int>> priorities,
  required GlassBarButtonSpec more,
  required double width,
  required double leadingInset,
  required double trailingInset,
  required GlassBarMetrics metrics,
  Set<Object> apart = const {},
}) {
  final runs = [leading, ...center, trailing];
  final buttons = [
    for (final run in runs) [for (final c in run) ...c.buttons],
  ];
  assert(
    priorities.length == runs.length &&
        [
          for (var r = 0; r < runs.length; r++)
            priorities[r].length == buttons[r].length,
        ].every((ok) => ok),
    'one priority per button',
  );
  final available = width - leadingInset - trailingInset;
  final kept = [
    for (final run in buttons) {for (var i = 0; i < run.length; i++) i},
  ];

  // The runs as they show with [kept], [more] at the end of the last one
  // that shows when [withMore].
  List<List<GlassBarCapsuleSpec>> shown({required bool withMore}) {
    var last = -1;
    for (var r = 0; r < runs.length; r++) {
      if (kept[r].isNotEmpty) last = r;
    }
    if (withMore && last < 0) last = runs.length - 1;
    return [
      for (var r = 0; r < runs.length; r++)
        if (withMore && r == last)
          _keeping(runs[r], kept[r], more, apart)
        else
          _kept(runs[r], kept[r]),
    ];
  }

  bool fits(List<List<GlassBarCapsuleSpec>> runs) {
    var total = 0.0;
    var parts = 0;
    for (final run in runs) {
      if (run.isEmpty) continue;
      total += _runWidth(run, metrics);
      parts++;
    }
    return total + _partSpacing * math.max(0, parts - 1) <= available + _slack;
  }

  final all = shown(withMore: false);
  if (fits(all)) {
    return (
      leading: all.first,
      center: all.sublist(1, all.length - 1),
      trailing: all.last,
      overflowed: const <Object>[],
      more: false,
    );
  }
  final order = [
    for (var r = 1; r < runs.length - 1; r++) r,
    runs.length - 1,
    0,
  ];
  outer:
  for (final r in order) {
    for (final i in _admission(priorities[r]).reversed) {
      if (fits(shown(withMore: true))) break outer;
      kept[r].remove(i);
    }
  }
  final out = shown(withMore: true);
  return (
    leading: out.first,
    center: out.sublist(1, out.length - 1),
    trailing: out.last,
    overflowed: [
      for (var r = 0; r < runs.length; r++)
        for (var i = 0; i < buttons[r].length; i++)
          if (!kept[r].contains(i)) buttons[r][i].id,
    ],
    more: true,
  );
}

// [run] with only the buttons at [kept], in reading order, empty capsules
// left out.
List<GlassBarCapsuleSpec> _kept(List<GlassBarCapsuleSpec> run, Set<int> kept) {
  final out = <GlassBarCapsuleSpec>[];
  var i = 0;
  for (final capsule in run) {
    final buttons = [
      for (final button in capsule.buttons)
        if (kept.contains(i++)) button,
    ];
    if (buttons.isNotEmpty) {
      out.add(GlassBarCapsuleSpec(buttons, spaceBefore: capsule.spaceBefore));
    }
  }
  return out;
}

// The order buttons of [priorities] come back in: higher first, then from
// the leading side.
List<int> _admission(List<int> priorities) =>
    List<int>.generate(priorities.length, (i) => i)..sort((a, b) {
      final byPriority = priorities[b].compareTo(priorities[a]);
      return byPriority != 0 ? byPriority : a.compareTo(b);
    });

// A part of a navigation bar: its width at rest and the narrower widths it
// gives, each by priority, lower first; a whole one goes only whole.
typedef _Part = ({
  double width,
  List<({int priority, double width, bool whole})> gives,
});

// The width of each of [parts], keyed by their order across the bar, in
// [available] points, as iOS 27's bar resolves them (iOS 27.2 simulator):
// each part starts at rest, with 12 points after it unless it is the last
// or narrows to nothing; while the parts lack room, the narrower widths
// apply by priority, ties to the part that comes first: one that saves no
// more than the bar still lacks, or goes only whole, applies whole, else
// its part narrows by what the bar lacks, below nothing if need be.
Map<int, double> _resolveWidths(Map<int, _Part> parts, double available) {
  final keys = parts.keys.toList()..sort();
  final last = keys.isEmpty ? null : keys.last;
  double gap(int key, double width) =>
      width > 0 && key != last ? _partSpacing : 0;
  final resolved = {for (final key in keys) key: parts[key]!.width};
  final standing = {...resolved};
  var lacks = -available;
  for (final key in keys) {
    lacks += resolved[key]! + gap(key, standing[key]!);
  }
  final order =
      [
        for (final key in keys)
          for (final give in parts[key]!.gives) (key, give),
      ]..sort((a, b) {
        final byPriority = a.$2.priority.compareTo(b.$2.priority);
        return byPriority != 0 ? byPriority : a.$1.compareTo(b.$1);
      });
  for (final (key, give) in order) {
    if (lacks <= _slack) break;
    final now = resolved[key]!;
    if (give.width >= now) continue;
    final before = gap(key, standing[key]!);
    final saving = now - give.width - gap(key, give.width) + before;
    standing[key] = give.width;
    if (lacks >= saving || give.whole) {
      resolved[key] = give.width;
      lacks -= saving;
    } else {
      final narrowed = now - lacks;
      lacks -= before + now - narrowed - gap(key, narrowed);
      resolved[key] = narrowed;
    }
  }
  return resolved;
}

// [run] with only the buttons at [kept], in reading order, empty capsules
// left out, and [more] at its end.
List<GlassBarCapsuleSpec> _keeping(
  List<GlassBarCapsuleSpec> run,
  Set<int> kept,
  GlassBarButtonSpec more,
  Set<Object> apart,
) {
  final out = _kept(run, kept);
  final last = out.isEmpty ? null : out.last;
  if (last != null &&
      last.buttons.every(
        (b) => b.kind == GlassBarButtonKind.icon && !apart.contains(b.id),
      )) {
    out[out.length - 1] = GlassBarCapsuleSpec([
      ...last.buttons,
      more,
    ], spaceBefore: last.spaceBefore);
  } else {
    // Alone it is a round capsule, as any lone icon.
    out.add(
      GlassBarCapsuleSpec([
        GlassBarButtonSpec(more.id, 0, GlassBarButtonKind.icon),
      ]),
    );
  }
  return out;
}

double _runWidth(List<GlassBarCapsuleSpec> run, GlassBarMetrics metrics) {
  if (run.isEmpty) return 0;
  var total = metrics.groupGap * (run.length - 1);
  for (final capsule in run) {
    total += capsule.spaceBefore;
    total += _capsule(
      capsule,
      0,
      0,
      metrics,
      GlassBarSegment.trailing,
      0,
    ).rect.width;
  }
  return total;
}

/// The width of a button of [spec] in a bar of [metrics].
@internal
double glassBarButtonWidth(GlassBarButtonSpec spec, GlassBarMetrics metrics) =>
    switch (spec.kind) {
      GlassBarButtonKind.back =>
        metrics.backChevronInset +
            metrics.backChevronWidth +
            (spec.contentWidth <= 0
                ? metrics.backChevronInset
                : metrics.backChevronGap +
                      spec.contentWidth +
                      metrics.backTrailingPadding),
      GlassBarButtonKind.icon => math.max(
        metrics.minButtonWidth,
        spec.contentWidth + 2 * metrics.iconPadding,
      ),
      GlassBarButtonKind.label => math.max(
        metrics.minButtonWidth,
        spec.contentWidth + 2 * metrics.labelPadding,
      ),
      GlassBarButtonKind.custom => spec.contentWidth,
    };

/// The capsule of [spec] from [start], keyed by its [index] in its
/// [segment]'s run.
GlassBarCapsuleLayout _capsule(
  GlassBarCapsuleSpec spec,
  double start,
  double top,
  GlassBarMetrics metrics,
  Object segment,
  int index,
) {
  final buttons = spec.buttons;
  // A glyph wider than the button widens it unpadded (NEAR: no wider glyph
  // is read).
  final lone =
      metrics.loneIconHugsGlyph &&
      buttons.length == 1 &&
      buttons.first.kind == GlassBarButtonKind.icon;
  final widths = lone
      ? [math.max(metrics.minButtonWidth, buttons.first.contentWidth)]
      : [for (final b in buttons) glassBarButtonWidth(b, metrics)];
  // A back button fills its capsule: the chevron sits on the glass's edge.
  final fills =
      buttons.length == 1 && buttons.first.kind == GlassBarButtonKind.back;
  final inner =
      widths.fold<double>(0, (a, w) => a + w) +
      metrics.buttonGap * math.max(0, widths.length - 1);
  final total = math.max(
    metrics.capsuleHeight,
    fills ? inner : inner + 2 * metrics.capsulePadding,
  );
  final rect = Rect.fromLTWH(start, top, total, metrics.capsuleHeight);
  final itemHeight = fills ? metrics.capsuleHeight : metrics.buttonHeight;
  final itemTop = top + (metrics.capsuleHeight - itemHeight) / 2;
  var x = start + (total - inner) / 2;
  final items = <GlassBarItemLayout>[];
  for (var i = 0; i < widths.length; i++) {
    items.add(
      GlassBarItemLayout(
        buttons[i].id,
        Rect.fromLTWH(x, itemTop, widths[i], itemHeight),
      ),
    );
    x += widths[i] + metrics.buttonGap;
  }
  return GlassBarCapsuleLayoutInternal.withItems(
    (segment, index),
    rect,
    items,
    segment: segment,
    anonymous: true,
  );
}

GlassBarCapsuleLayout _shift(GlassBarCapsuleLayout c, double left) {
  final d = Offset(left - c.rect.left, 0);
  return GlassBarCapsuleLayoutInternal.withItems(
    c.id,
    c.rect.shift(d),
    [for (final i in c.items) GlassBarItemLayout(i.id, i.rect.shift(d))],
    segment: c.segment,
    anonymous: c.anonymous,
  );
}

Rect _mirror(Rect r, double width) =>
    Rect.fromLTRB(width - r.right, r.top, width - r.left, r.bottom);
