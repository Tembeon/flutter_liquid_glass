import 'dart:ui';

import 'package:flutter/foundation.dart';

part 'package:apple_liquid_glass/src/foundation/bar_metrics.style.g.dart';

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
///  * `GlassBarButtonSpec` and `GlassBarCapsuleSpec`, what it sizes.
///  * `layoutGlassBar`, which lays a bar out with it.
@immutable
final class const GlassBarMetrics({
  /// The height of a capsule; no capsule is narrower.
  required final double capsuleHeight,

  /// The height of a button inside its capsule.
  required final double buttonHeight,

  /// The space between a capsule's edge and its first and last buttons.
  required final double capsulePadding,

  /// The space between two buttons of one capsule.
  required final double buttonGap,

  /// The space on each side of a button's label.
  required final double labelPadding,

  /// The space on each side of a button's icon.
  required final double iconPadding,

  /// The box icons are laid out in: a lone icon's capsule is round, the
  /// button [iconSize] plus twice [iconPadding] wide.
  required final double iconSize,

  /// The space between two capsules of one run.
  final double groupGap = 12,

  /// The space between a back button's leading edge and its chevron.
  final double backChevronInset = 12,

  /// The width of the back chevron.
  final double backChevronWidth = 16.33,

  /// The space between the back chevron and its label.
  final double backChevronGap = 6,

  /// The space after the back button's label.
  final double backTrailingPadding = 17,

  /// Whether a lone icon's capsule stays round while its glyph fits its button,
  /// and a wider glyph widens it unpadded: true for navigation bars.
  ///
  /// Toolbars pad a lone icon as any other (no toolbar read).
  ///
  /// Measured on the iOS 27.2 iPad Pro 11 inch simulator.
  final bool loneIconHugsGlyph = false,

  /// How far a selected item's capsule stands past its glyph at each side.
  ///
  /// Measured on the iOS 27.2 simulator.
  final double selectedIndicatorOutset = 7,

  /// The height of a selected item's capsule.
  ///
  /// Measured on the iOS 27.2 simulator.
  final double selectedIndicatorHeight = 35.33,

  /// Where a badge's center stands from its glyph's trailing top corner:
  /// [Offset.dx] past the trailing edge, [Offset.dy] above the top.
  ///
  /// Measured on the iOS 27.2 simulator.
  final Offset badgeOffset = const Offset(2.83, 2.5),

  /// The narrowest a navigation bar's title item gets before the bar's
  /// buttons have all folded into its overflow menu.
  ///
  /// NEAR: `glassBarTitleMinWidth`, the narrowest an inline title truncates
  /// to (iOS 27.2 simulator), reused for the item that stands in its place;
  /// a title item's own is not captured.
  final double titleItemMinWidth = glassBarTitleNarrowest,
}) with Diagnosticable, _$GlassBarMetrics {
  /// Creates metrics from explicit values.
  this;

  /// The narrowest a button gets: as wide as a lone icon's.
  double get minButtonWidth => iconSize + 2 * iconPadding;

  /// The metrics between [a] and [b] at [t]; a null end, and whether a lone
  /// icon hugs its glyph, jump to the other at the middle.
  static GlassBarMetrics? lerp(
    GlassBarMetrics? a,
    GlassBarMetrics? b,
    double t,
  ) => _$lerpGlassBarMetrics(a, b, t);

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
    capsuleHeight: glassSearchFieldHeight,
    buttonHeight: 38,
    capsulePadding: 5,
    buttonGap: 14,
    labelPadding: 11,
    iconPadding: 8,
    iconSize: 22,
  );

  /// A toolbar's buttons in a window compact in height, a phone in
  /// landscape: 44 point capsules holding 36 point buttons 4 in.
  ///
  /// Measured on the iOS 27.2 iPhone 16 Pro simulator (toolbar passport,
  /// "Which height when"). NEAR: its spacing and icons are [toolbar]'s, not
  /// measured there.
  static const compactToolbar = GlassBarMetrics(
    capsuleHeight: 44,
    buttonHeight: 36,
    capsulePadding: 4,
    buttonGap: 14,
    labelPadding: 11,
    iconPadding: 8,
    iconSize: 22,
  );
}

/// The height of a bottom search toolbar's field, its close button and its
/// items, and of a toolbar's capsules.
///
/// Measured (search passport, "Spec - bottom search toolbar").
@internal
const double glassSearchFieldHeight = 48;

/// The narrowest a navigation bar's title truncates to before it goes
/// whole, at every text size.
///
/// Measured on the iOS 27.2 simulator.
@internal
const double glassBarTitleNarrowest = 75;
