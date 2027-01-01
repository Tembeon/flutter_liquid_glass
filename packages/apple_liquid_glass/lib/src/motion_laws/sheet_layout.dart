import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart' show GlassSizeClass;
import 'package:apple_liquid_glass/src/foundation/sheet_detent.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

export 'package:apple_liquid_glass/foundation.dart'
    show GlassSheetDetent, GlassSizeClass;

/// The gap of a sheet that rests below the large detent
/// (`SheetMotion.floatingInset`).
@internal
const double sheetFloatingInset = 8;

/// What a sheet's host tells its law (`SheetMotion.layout`): the room the
/// sheet has and the detents it rests at.
///
/// See also:
///
///  * `SheetMotion`, the law it is told to.
///  * [GlassSheetDetent], the heights it lists.
///  * [SheetStance], where a sheet stands in its window.
@immutable
final class const SheetLayout({
  /// The container the sheet is laid out in, in pixels.
  required final Size size,

  /// The sheet's detents, in the app's order.
  required final List<GlassSheetDetent> detents,

  /// The detent the app's sheet rests at: the sheet's first layout rests
  /// there, and the sheet returns there when a keyboard hides.
  required final GlassSheetDetent selected,

  /// The safe area of the container; only its top and bottom count.
  final EdgeInsets padding = EdgeInsets.zero,

  /// The height of the keyboard over the container's bottom, 0 without
  /// one.
  final double keyboard = 0,

  /// The height of the content a [GlassSheetDetent.fitted] detent follows,
  /// null until the content has laid out.
  final double? fittedHeight,

  /// The largest detent that leaves the page undimmed, or null when every
  /// detent dims.
  final GlassSheetDetent? largestUndimmed,

  /// How the sheet stands in its window: hung from the bottom edge (the
  /// default), hung from it short of the window's sides, floating clear of the
  /// window's edges, a form sheet's card or full screen.
  final SheetStance stance = const EdgeAttachedSheetStance(),

  /// UIKit's top offset, in points: how far below a docked sheet's top a
  /// sheet stacked on it docks, so a band of the lower one shows above it,
  /// and how far short of the large detent a drag finishes docking the
  /// sheet ([topOffsetFor]).
  final double topOffset = phoneTopOffset,

  /// The tallest value [GlassSheetDetent.medium] takes, as
  /// [mediumBelowCrease] gives it, or null where nothing holds it under its
  /// share of the [maximum].
  final double? mediumMaximum,

  /// How much room the sheet's window has across, which a custom detent
  /// reads ([GlassSheetDetentContext.horizontalSizeClass]).
  final GlassSizeClass horizontalSizeClass = GlassSizeClass.compact,

  /// How much room the sheet's window has from top to bottom, which a
  /// custom detent reads ([GlassSheetDetentContext.verticalSizeClass]).
  final GlassSizeClass verticalSizeClass = GlassSizeClass.regular,
}) {
  /// Creates a layout.
  this;

  /// Whether the sheet covers the whole container at every detent, as
  /// UIKit's does where the window is compact in height (a phone in
  /// landscape): docked, its corners the display's, no drag handle.
  bool get fullScreen => stance is FullScreenSheetStance;

  /// Whether the sheet hangs from the container's bottom edge across it, as
  /// every sheet on a phone does (UIKit's edge-attached sheet), iPhone Duo's
  /// too, whose container is its frame across ([insetFrame]); false for a sheet
  /// that stands clear of the window's edges ([detachedFrame]), whose container
  /// is the sheet's frame across and the window from its top to its bottom.
  ///
  /// Such a sheet stands on the container's bottom safe area, rests at its
  /// detents with no bottom safe area under it, never docks and keeps glass and
  /// [detachedRadius] at every corner. A full-screen sheet is edge-attached.
  bool get edgeAttached => stance.edgeAttached;

  /// Whether the sheet is a form sheet's card ([FormSheetStance]).
  bool get form => stance is FormSheetStance;

  /// The height of the keyboard over the sheet's bottom edge: [keyboard],
  /// less the bottom safe area a sheet that is not [edgeAttached] stands
  /// above.
  double get keyboardOverSheet =>
      edgeAttached ? keyboard : math.max<double>(0, keyboard - padding.bottom);

  /// [topOffset] on a phone with a home indicator, compact in width.
  ///
  /// Measured.
  static const double phoneTopOffset = 10;

  /// UIKit's top offset for a window: [phoneTopOffset] on a phone with a
  /// home indicator ([homeIndicator]), compact in width; 8 where the window
  /// is compact in height; 20 elsewhere, on a tablet, a phone with a Home
  /// button or iPhone Duo's inner display ([innerDisplay]), in portrait too,
  /// where it is compact in width.
  ///
  /// Measured; the inner display in both orientations and half open as a book
  /// on the iOS 27.3 simulator.
  static double topOffsetFor({
    required bool phone,
    required bool homeIndicator,
    required bool compactWidth,
    required bool compactHeight,
    bool innerDisplay = false,
  }) {
    if (compactHeight) return 8;
    return phone && homeIndicator && compactWidth && !innerDisplay
        ? phoneTopOffset
        : 20;
  }

  /// How far the band of the crease of iPhone Duo's inner display reaches to
  /// each side of its middle, in points.
  ///
  /// Measured on the iOS 27.3 simulator.
  static const double _creaseReach = 20;

  /// The tallest value [GlassSheetDetent.medium] takes where the crease of
  /// iPhone Duo's inner display runs across the middle of a window [height]
  /// points tall with the safe area [padding], as in portrait: what the band of
  /// the crease leaves of the lower half above the safe area. The sheet floats
  /// 8 points up, so it stands 12 points below the middle.
  ///
  /// Measured on the iOS 27.3 simulator: unfolded flat in portrait, where it is
  /// 421.5 points, and half open in the laptop posture.
  static double mediumBelowCrease(double height, EdgeInsets padding) =>
      math.max(
        0,
        height / 2 - _creaseReach - padding.bottom,
      );

  /// The width of a detached sheet's content at the default text size, in
  /// points: the sheet is this and a margin each side wide (936 with 20, 928
  /// with 16).
  ///
  /// Measured on the iOS 27.2 simulator's iPad windows.
  static const double _detachedContentWidth = 896;

  /// The least room, in points, a detached sheet leaves to each side of
  /// the window past its side safe areas: a window narrower than the sheet
  /// and twice this hangs the sheet from its bottom edge across it.
  ///
  /// Measured.
  static const double detachedWindowMargin = 25;

  /// The radius of the top corners of a sheet that hangs from the window's
  /// bottom edge ([edgeAttached]), at every detent but a capsule's.
  ///
  /// Measured (sheets passport, "Spec - corners").
  static const double attachedTopRadius = 38;

  /// The radius of every corner of a detached sheet.
  ///
  /// Measured on a form sheet on the iOS 27.2 simulator (sheets passport,
  /// "Spec - laws").
  static const double detachedRadius = 32;

  /// How much lower, in points, a detached sheet's top stands in a window
  /// wider than tall, under the safe area's top it takes in portrait.
  ///
  /// Measured on the iOS 27.2 simulator's iPad windows.
  static const double _detachedLandscapeDrop = 44;

  /// The frame, in a window of [size] with the safe area [padding], of a
  /// page sheet that stands clear of the window's edges, as iOS 27.2 draws
  /// it in a tablet's window regular in width and height; null where the
  /// sheet hangs from the window's bottom edge across it instead.
  ///
  /// The sheet is 896 points and a margin each side wide: 16 in a window wider
  /// than tall and at least 1024 points tall, or with a safe area at both
  /// sides, 20 otherwise. It stands clear where that width fits the window less
  /// its side safe areas and [detachedWindowMargin] each side, centered in that
  /// room; so the iPad Pro 11's 834 point window in portrait hangs its sheet
  /// across. Its top is the safe area's, 44 points lower in a window wider than
  /// tall, and its bottom the safe area's, flush with the window's bottom where
  /// it has none.
  ///
  /// Measured on the iOS 27.2 simulator's iPad windows. A window with a
  /// safe area at both sides and one with no bottom safe area were not
  /// measured.
  static Rect? detachedFrame(Size size, EdgeInsets padding) {
    final landscape = size.width > size.height;
    final margin =
        (landscape && size.height >= 1024) ||
            (padding.left > 0 && padding.right > 0)
        ? 16.0
        : 20.0;
    final width = _detachedContentWidth + 2 * margin;
    final room = size.width - padding.horizontal - 2 * detachedWindowMargin;
    if (room < width) return null;
    final left = padding.left + detachedWindowMargin + (room - width) / 2;
    final top = padding.top + (landscape ? _detachedLandscapeDrop : 0);
    return Rect.fromLTRB(
      left,
      top,
      left + width,
      math.max(top, size.height - padding.bottom),
    );
  }

  /// The width, in points, past which a sheet on iPhone Duo does not grow with
  /// a window that is not compact in height.
  ///
  /// Measured on the iOS 27.2 simulator (fold passport, "Presentations and the
  /// crease").
  static const double _insetMaxWidth = 653;

  /// The frame, in iPhone Duo's window of [size] with the safe area [padding],
  /// of a sheet at its large detent: [sheetFloatingInset] in from the window's
  /// sides, 653 points wide at most where the window is not [compactHeight] and
  /// in the middle, from the safe area's top, [sheetFloatingInset] down at
  /// least, to the window's bottom.
  ///
  /// So it is 450 points wide on the cover display, 662 in landscape, and 653
  /// on the inner one in both orientations. Half open as a book the window is
  /// the part at the left of the crease, and the sheet 459.5 wide.
  ///
  /// Measured on the iOS 27.2 simulator, the page and the form sheet alike
  /// (fold passport, "Presentations and the crease"; sheets passport, "Wide
  /// windows and the Duo"), and the cover display in landscape on iOS 27.3's.
  static Rect insetFrame(
    Size size,
    EdgeInsets padding, {
    bool compactHeight = false,
  }) {
    final room = math.max<double>(0, size.width - 2 * sheetFloatingInset);
    final width = compactHeight ? room : math.min(room, _insetMaxWidth);
    final top = math.max(padding.top, sheetFloatingInset);
    return Rect.fromLTRB(
      (size.width - width) / 2,
      top,
      (size.width + width) / 2,
      math.max(top, size.height),
    );
  }

  /// The radius of the corners of a sheet on iPhone Duo, but of those that
  /// stand in the display's ([concentricRadius]).
  ///
  /// Measured on both displays, half open too, on the iOS 27.3 simulator.
  static const double insetRadius = 40;

  /// The least radius of a corner of a sheet on iPhone Duo.
  ///
  /// Measured on the iOS 27.3 simulator at the side of the cover display's
  /// hinge, 8 and 18 points from its corner alike.
  static const double _leastInsetRadius = 8;

  /// The radius of a corner of a sheet on iPhone Duo that stands [gap] points,
  /// the farther of its two sides, from a corner of the display that has the
  /// radius [display]: concentric with it, and 8 points at least; [insetRadius]
  /// where [display] is 0, as it is for a corner that stands in none.
  ///
  /// Measured on the iOS 27.3 simulator: 51 and 41 at 8 and 18 points from the
  /// cover display's 59, 47 and 27 at 8 and 28 from the inner one's 55.
  static double concentricRadius(double display, double gap) =>
      display <= 0 ? insetRadius : math.max(_leastInsetRadius, display - gap);

  /// The share of the page's dim a stacked sheet lays over the sheet it
  /// stacks on, in step with its own dim: 0.12 under the page's 0.2.
  ///
  /// Measured (sheets passport, "Spec - sheet on sheet, dimming, Reduce
  /// Motion").
  static const double stackCover = 0.6;

  /// The share of the page's dim over a sheet two levels below the top: as
  /// a third sheet comes in, the cover of the lowest one deepens from
  /// [stackCover] to this in step with the third one's dim, 0.16 under the
  /// page's 0.2.
  ///
  /// Measured (sheets passport, "Spec - sheet on sheet, dimming, Reduce
  /// Motion").
  static const double deepStackCover = 0.8;

  /// The side margin a docked sheet [width] wide recedes by on each side
  /// behind a sheet stacked on it that is all the way in: 16 points, or 20
  /// on a phone wider than 402 points whose window does not have a safe area
  /// on both of its sides ([insetBothSides]) and whose sheet does not stand
  /// [clearOfSides], as iPhone Duo's does.
  ///
  /// Measured; the 16 also on a 402 point phone (sheets passport, "Spec - sheet
  /// on sheet, dimming, Reduce Motion") and on both displays of the Duo, on the
  /// iOS 27.3 simulator.
  static double _recedeMargin(
    double width, {
    required bool insetBothSides,
    required bool clearOfSides,
  }) => width > 402 && !insetBothSides && !clearOfSides ? 20 : 16;

  /// How far a docked sheet recedes behind a sheet stacked on it that a
  /// finger holds [depth] of its way in docked, 0 to 1: UIKit's perspective
  /// law 2 (1 - 0.5^depth), 0.586 half way.
  ///
  /// Measured (a perspective ratio of 0.5); a drag of a sheet stacked on a
  /// large one on the iOS 27.2 simulator follows it to 0.0001 of the scale
  /// (sheets passport, "Spec - sheet on sheet, dimming, Reduce Motion").
  static double perspective(double depth) =>
      2 * (1 - math.pow(0.5, depth.clamp(0.0, 1.0)).toDouble());

  /// How a docked sheet [width] wide whose top is at [top], [fullTop] at rest,
  /// recedes behind a sheet stacked on it that has come [depth] of its way in,
  /// 0 to 1, and presses it back by [recede]: a uniform scale about its
  /// horizontal center of 1 - 2 m [recede] / width, m the margin it leaves, and
  /// a shift that keeps its top at [fullTop] while [recede] rides [depth], so
  /// the stacked one shows a [topOffset] band of it.
  ///
  /// Where [recede] runs ahead of [depth], as while a finger holds the
  /// stacked sheet, the top rises by [topOffset] times the lead. A [banded]
  /// sheet, one that already rests a [topOffset] band below another docked
  /// sheet, rises by [topOffset] times [recede] instead, so the band above
  /// the sheet stacked on it shows this one. [insetBothSides] says whether
  /// the window has a safe area on both of its sides, and [clearOfSides]
  /// whether the sheet stands in from them ([InsetSheetStance]).
  ///
  /// Measured; the scale and the top on the iOS 27.2 simulator (sheets
  /// passport, "Spec - sheet on sheet, dimming, Reduce Motion").
  static SheetRecede recede({
    required double depth,
    required double recede,
    required double width,
    required double top,
    required double fullTop,
    required double topOffset,
    bool banded = false,
    bool insetBothSides = false,
    bool clearOfSides = false,
  }) {
    final margin = _recedeMargin(
      width,
      insetBothSides: insetBothSides,
      clearOfSides: clearOfSides,
    );
    final s = width <= 0 ? 1.0 : 1 - 2 * margin * recede / width;
    final rise = banded
        ? topOffset * recede
        : topOffset * (recede - depth.clamp(0.0, 1.0));
    final newTop = s * top + (1 - s) * fullTop - rise;
    return SheetRecede(
      scale: s,
      shift: Offset(width / 2 * (1 - s), newTop - s * top),
    );
  }

  /// The release speed down, in points per second, from which a drag on a
  /// form sheet dismisses it, however short.
  ///
  /// Measured on the iOS 27.2 simulator: releases up to 984 points a second
  /// returned, and from 1032 they dismissed.
  static const double _formDismissVelocity = 1000;

  /// The travel down, in points past the drag's slop, from which a drag on a
  /// form sheet dismisses it, however slow the release.
  ///
  /// Measured on the iOS 27.2 simulator on a 580 x 660 card.
  static const double _formDismissTravel = 450;

  /// Whether a drag on a form sheet, which never follows the finger, dismisses
  /// it when the finger lifts [travel] points down past the slop moving
  /// [velocity] points per second down: at 1000 or faster, or at 450 points or
  /// further, each on its own (no sum of travel and velocity separates the
  /// measured releases).
  static bool formReleaseDismisses({
    required double travel,
    required double velocity,
  }) => velocity >= _formDismissVelocity || travel >= _formDismissTravel;

  /// The largest detent value: the container less its top and bottom safe
  /// areas.
  double get maximum =>
      math.max<double>(0, size.height - padding.top - padding.bottom);

  /// The height of a sheet at [maximum], bottom safe area included where
  /// the sheet is [edgeAttached].
  double get fullHeight => maximum + (edgeAttached ? padding.bottom : 0);

  /// A copy with the given fields replaced.
  SheetLayout copyWith({
    EdgeInsets? padding,
    double? keyboard,
    GlassSheetDetent? selected,
  }) => SheetLayout(
    size: size,
    padding: padding ?? this.padding,
    keyboard: keyboard ?? this.keyboard,
    fittedHeight: fittedHeight,
    detents: detents,
    selected: selected ?? this.selected,
    largestUndimmed: largestUndimmed,
    stance: stance,
    topOffset: topOffset,
    mediumMaximum: mediumMaximum,
    horizontalSizeClass: horizontalSizeClass,
    verticalSizeClass: verticalSizeClass,
  );

  /// The tallest detent, in points, that draws as a capsule: no bottom
  /// safe area under it, floating 28 points from the sides and the bottom,
  /// its corners half its height.
  ///
  /// Measured (sheets passport, "Spec - laws").
  static const double capsuleHeight = 100;

  /// The detents resolved for this layout: their heights in pixels, ascending,
  /// each raised by the keyboard up to the maximum as UIKit's sheet raises it,
  /// the bottom safe area included but under a capsule or a sheet that is not
  /// [edgeAttached]. A sheet that floats at its detent takes no more than
  /// leaves its top below the top safe area in a window much wider than tall.
  ///
  /// A custom detent its resolver turns inactive has no height, nor has
  /// [GlassSheetDetent.medium] where the window is compact in height and the
  /// sheet does not cover it, as on iPhone Duo's cover display in landscape
  /// (measured on the iOS 27.3 simulator). Where every
  /// detent is inactive, each stands at the maximum, so the sheet still has a
  /// height; a sheet keeps the heights it resolved last instead.
  ///
  /// In [fullScreen] every height is the container's and none is a capsule, in
  /// the order the detents take otherwise, as UIKit resolves every detent to
  /// the maximum there. Only an edge-attached sheet has capsules and docks.
  ///
  /// Measured on the iOS 27 simulator and an iPhone 16 Pro: the keyboard's
  /// rise (sheets passport, "Spec - keyboard and scrolling").
  SheetDetentHeights resolve() {
    late final GlassSheetDetentContext context;
    double? valueOf(GlassSheetDetent detent) {
      if (detent == GlassSheetDetent.medium &&
          verticalSizeClass == GlassSizeClass.compact &&
          !fullScreen) {
        return null;
      }
      final value = detent.valueIn(context, fittedHeight: fittedHeight);
      return switch (mediumMaximum) {
        final most? when value != null && detent == GlassSheetDetent.medium =>
          math.min(value, most),
        _ => value,
      };
    }

    context = GlassSheetDetentContext(
      maximum: maximum,
      container: size,
      horizontalSizeClass: horizontalSizeClass,
      verticalSizeClass: verticalSizeClass,
      resolvedValueOf: valueOf,
    );
    final resolved = [for (final d in detents) valueOf(d)];
    final active = resolved.any((r) => r != null);
    final raw = [
      for (final r in resolved)
        if (active) r else maximum,
    ];
    final raise = keyboardOverSheet;
    // A detent the keyboard raises past the capsule height is a sheet
    // again, and comes back a capsule when it goes.
    final capsule = [
      for (final r in raw)
        r != null &&
            edgeAttached &&
            math.min(r + raise, maximum) <= capsuleHeight,
    ];
    // A sheet that floats is drawn [sheetFloatingInset] above the bottom and
    // narrower by it on each side, its height in proportion: in a window much
    // wider than tall that takes less than the inset off the height, and its
    // top would stand over the safe area's.
    final floats = stance.fitsIn(size.width, sheetFloatingInset)
        ? math.max(0, size.height - padding.top - sheetFloatingInset) /
              stance.scaleIn(size.width, sheetFloatingInset)
        : double.infinity;
    // NEAR: the safe area a capsule goes without comes in under it with the
    // keyboard, point for point. Only the sheet over a whole keyboard is
    // measured, as UIKit announces its own.
    double safeAreaUnder(double height) =>
        math.min(height, maximum) <= capsuleHeight
        ? math.min(raise, padding.bottom)
        : padding.bottom;
    double hung(int i, double height) => math.min(
      math.min(height + raise, maximum) + safeAreaUnder(height),
      capsule[i] || detents[i].isLarge ? double.infinity : floats,
    );
    final values = [
      for (var i = 0; i < raw.length; i++)
        if (raw[i] case final r?)
          if (edgeAttached) hung(i, r) else math.min(r + raise, maximum)
        else
          0.0,
    ];
    final order = [
      for (var i = 0; i < detents.length; i++)
        if (raw[i] != null) i,
    ];
    order.sort((a, b) => values[a].compareTo(values[b]));
    final docked = edgeAttached
        ? order.indexWhere((i) => detents[i].isLarge)
        : -1;
    final undimmed = largestUndimmed;
    final undimmedAt = undimmed == null
        ? -1
        : order.indexWhere((i) => detents[i] == undimmed);
    return SheetDetentHeights(
      heights: fullScreen
          ? List.filled(order.length, size.height)
          : [for (final i in order) values[i]],
      capsules: [for (final i in order) !fullScreen && capsule[i]],
      order: order,
      docked: docked < 0 ? null : docked,
      undimmed: undimmedAt < 0 ? null : undimmedAt,
      active: active,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SheetLayout &&
      other.size == size &&
      other.padding == padding &&
      other.keyboard == keyboard &&
      other.fittedHeight == fittedHeight &&
      listEquals(other.detents, detents) &&
      other.selected == selected &&
      other.largestUndimmed == largestUndimmed &&
      other.stance == stance &&
      other.topOffset == topOffset &&
      other.mediumMaximum == mediumMaximum &&
      other.horizontalSizeClass == horizontalSizeClass &&
      other.verticalSizeClass == verticalSizeClass;

  @override
  int get hashCode => Object.hash(
    size,
    padding,
    keyboard,
    fittedHeight,
    Object.hashAll(detents),
    selected,
    largestUndimmed,
    stance,
    topOffset,
    mediumMaximum,
    horizontalSizeClass,
    verticalSizeClass,
  );

  @override
  String toString() =>
      'SheetLayout($size, detents: $detents, selected: $selected, '
      'stance: $stance, keyboard: $keyboard)';
}

/// What a keyboard does to a sheet.
@internal
extension SheetLayoutKeyboard on SheetLayout {
  /// Whether the keyboard raises the sheet to its largest detent: one across
  /// the full screen stands there already.
  bool get raised => keyboardOverSheet > 0 && !fullScreen;
}

/// A sheet's detents as [SheetLayout.resolve] resolves them: their heights,
/// ascending, and what each height is.
///
/// [capsules] and [order] run parallel to [heights]; [docked] and
/// [undimmed] index into it.
@immutable
final class const SheetDetentHeights({
  /// The heights, in pixels, ascending.
  required final List<double> heights,

  /// Whether each height draws as a capsule.
  required final List<bool> capsules,

  /// The position in [SheetLayout.detents] of each height's detent; a detent
  /// its resolver turns inactive has no height, and its position is left out.
  required final List<int> order,

  /// The index in [heights] of the large detent, where an edge-attached
  /// sheet docks; null where it has none.
  required final int? docked,

  /// The index in [heights] of [SheetLayout.largestUndimmed]; null where it
  /// has none.
  required final int? undimmed,

  /// Whether any detent is active; where none is, each stands at the
  /// maximum.
  required final bool active,
}) {
  /// Creates the resolved detents.
  this;

  @override
  bool operator ==(Object other) =>
      other is SheetDetentHeights &&
      listEquals(other.heights, heights) &&
      listEquals(other.capsules, capsules) &&
      listEquals(other.order, order) &&
      other.docked == docked &&
      other.undimmed == undimmed &&
      other.active == active;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(heights),
    Object.hashAll(capsules),
    Object.hashAll(order),
    docked,
    undimmed,
    active,
  );

  @override
  String toString() =>
      'SheetDetentHeights($heights, capsules: $capsules, order: $order, '
      'docked: $docked, undimmed: $undimmed, active: $active)';
}

/// How a docked sheet recedes behind a sheet stacked on it: drawn at
/// [scale], then moved by [shift].
///
/// See also:
///
///  * [SheetLayout.recede], which answers it.
@immutable
final class const SheetRecede({
  /// The uniform scale of the sheet.
  required final double scale,

  /// How far the scaled sheet moves, in points.
  required final Offset shift,
}) {
  /// Creates the recede.
  this;

  @override
  bool operator ==(Object other) =>
      other is SheetRecede && other.scale == scale && other.shift == shift;

  @override
  int get hashCode => Object.hash(scale, shift);

  @override
  String toString() => 'SheetRecede($scale, $shift)';
}

/// Where a sheet stands in its window, decided in one place from the window
/// and what the sheet asks for, as UIKit's sheet presentation decides it.
///
/// One of [EdgeAttachedSheetStance], [InsetSheetStance],
/// [FloatingSheetStance], [FormSheetStance] and [FullScreenSheetStance];
/// [SheetStance.of] picks it.
///
/// See also:
///
///  * [SheetLayout], what the sheet's law is told afterwards.
///  * `GlassSheetPlacement`, the placement an app asks for.
@immutable
sealed class const SheetStance._() {
  /// The stance of a sheet in a [window] with the safe area [padding] and
  /// the view's padding [viewPadding], on a [phone] or not, and on an iPhone
  /// [duo], whose display has [displayCorners] in the window's, 0 where a
  /// corner of the window is none of the display's; [regularWidth] and
  /// [regularHeight] are the window's size classes, regular across and down or
  /// compact.
  ///
  /// A [card] asks for the form sizing with a card of that size, UIKit's
  /// ([formSize]) or the app's, which a phone or a window compact in either
  /// size class turns into the page sizing; it stands over a keyboard
  /// [keyboard] points tall.
  ///
  /// A form sheet floats at [formFrame]; else on iPhone Duo it hangs from the
  /// bottom edge at [SheetLayout.insetFrame]; else a window compact in height
  /// shows the sheet full screen; else a tablet window regular in width
  /// floats it where [SheetLayout.detachedFrame] gives it room; else it
  /// hangs from the bottom edge across the window.
  factory SheetStance.of({
    required Size window,
    required EdgeInsets padding,
    required EdgeInsets viewPadding,
    required bool regularWidth,
    required bool regularHeight,
    required bool phone,
    bool duo = false,
    BorderRadius displayCorners = BorderRadius.zero,
    Size? card,
    double keyboard = 0,
  }) {
    if (card != null && !phone && regularWidth && regularHeight) {
      return FormSheetStance(
        formFrame(window, padding, card, keyboard: keyboard),
      );
    }
    if (duo) {
      final frame = SheetLayout.insetFrame(
        window,
        padding,
        compactHeight: !regularHeight,
      );
      return InsetSheetStance(
        frame,
        displayCorners: _cornersAround(frame, displayCorners),
      );
    }
    if (!regularHeight) return const FullScreenSheetStance();
    if (regularWidth && !phone) {
      final frame = SheetLayout.detachedFrame(window, viewPadding);
      if (frame != null) return FloatingSheetStance(frame);
    }
    return const EdgeAttachedSheetStance();
  }

  // Those of [display] that the corners of a sheet at [frame] stand in: the
  // sheet reaches its floating inset from the window's edges on both sides of
  // them.
  static BorderRadius _cornersAround(Rect frame, BorderRadius display) {
    if (frame.left > sheetFloatingInset) return BorderRadius.zero;
    if (frame.top <= sheetFloatingInset) return display;
    return BorderRadius.only(
      bottomLeft: display.bottomLeft,
      bottomRight: display.bottomRight,
    );
  }

  /// A form sheet's card on a screen whose longer side is [screen] points:
  /// UIKit's sizes, 540 x 600 up to 1024, 580 x 640 up to 1590 and
  /// 620 x 680 past it, each drawn 20 points taller.
  ///
  /// Measured.
  static Size formSize(double screen) => screen <= 1024
      ? const Size(540, 620)
      : screen < 1590
      ? const Size(580, 660)
      : const Size(620, 700);

  /// The card of [size] in a [window] with [padding], over a keyboard
  /// [keyboard] tall: inside the window less its side insets and the larger
  /// of its top and bottom ones on both, centered, its center raised to
  /// half the keyboard's top while that is higher, and kept inside.
  static Rect formFrame(
    Size window,
    EdgeInsets padding,
    Size size, {
    double keyboard = 0,
  }) {
    final margin = math.max(padding.top, padding.bottom);
    final room = Rect.fromLTRB(
      padding.left,
      margin,
      math.max(padding.left, window.width - padding.right),
      math.max(margin, window.height - margin),
    );
    final width = math.min(room.width, size.width);
    final height = math.min(room.height, size.height);
    var center = room.center.dy;
    if (keyboard > 0) {
      center = math.min(center, (window.height - keyboard) / 2);
    }
    // A card that fills the room's height leaves one place for its center;
    // rounding may put the bounds a hair apart the wrong way.
    final low = room.top + height / 2;
    center = center.clamp(low, math.max(low, room.bottom - height / 2));
    return Rect.fromCenter(
      center: Offset(room.center.dx, center),
      width: width,
      height: height,
    );
  }
}

/// What follows from where a sheet stands in its window.
@internal
extension SheetStancePlace on SheetStance {
  /// The sheet's frame in the window, or null where it takes the window's
  /// width.
  Rect? get frame => switch (this) {
    InsetSheetStance(:final frame) ||
    FloatingSheetStance(:final frame) ||
    FormSheetStance(:final frame) => frame,
    EdgeAttachedSheetStance() || FullScreenSheetStance() => null,
  };

  /// Whether the sheet hangs from the window's bottom edge
  /// ([SheetLayout.edgeAttached]).
  bool get edgeAttached => switch (this) {
    EdgeAttachedSheetStance() ||
    InsetSheetStance() ||
    FullScreenSheetStance() => true,
    FloatingSheetStance() || FormSheetStance() => false,
  };

  /// How far a sheet that floats [inset] from the window's edges stands in from
  /// the sides of its container: less by what the container itself does.
  double sideInsetOf(double inset) => switch (this) {
    InsetSheetStance(:final frame) => math.max(0, inset - frame.left),
    EdgeAttachedSheetStance() ||
    FloatingSheetStance() ||
    FormSheetStance() ||
    FullScreenSheetStance() => inset,
  };

  /// Whether a container [width] wide has room for a sheet that floats [inset]
  /// from the window's edges: a window that shrinks to nothing, as a minimized
  /// one does, has none, and the sheet fills it unscaled.
  bool fitsIn(double width, double inset) => width > 2 * sideInsetOf(inset);

  /// The scale of a sheet that floats [inset] from the window's edges in a
  /// container [width] wide.
  double scaleIn(double width, double inset) =>
      fitsIn(width, inset) ? 1 - 2 * sideInsetOf(inset) / width : 1;
}

/// A sheet that hangs from the window's bottom edge across it, as an iPhone's
/// does in portrait (UIKit's edge-attached sheet).
final class const EdgeAttachedSheetStance() extends SheetStance {
  /// Creates the stance.
  this : super._();

  @override
  bool operator ==(Object other) => other is EdgeAttachedSheetStance;

  @override
  int get hashCode => (EdgeAttachedSheetStance).hashCode;

  @override
  String toString() => 'EdgeAttachedSheetStance()';
}

/// A sheet that hangs from the window's bottom edge as an
/// [EdgeAttachedSheetStance]'s does, at its detents and docked at the large
/// one, short of the window's sides, as every sheet on iPhone Duo does.
final class const InsetSheetStance(
  /// Where the sheet stands in the window at its large detent
  /// ([SheetLayout.insetFrame]).
  final Rect frame, {

  /// The radii of the display's corners that the sheet's own stand in, the
  /// bottom ones as it floats and the top ones at its large detent: each is
  /// concentric with its own ([SheetLayout.concentricRadius]). 0 for a corner
  /// that stands in none.
  final BorderRadius displayCorners = BorderRadius.zero,
}) extends SheetStance {
  /// Creates the stance.
  this : super._();

  @override
  bool operator ==(Object other) =>
      other is InsetSheetStance &&
      other.frame == frame &&
      other.displayCorners == displayCorners;

  @override
  int get hashCode => Object.hash(InsetSheetStance, frame, displayCorners);

  @override
  String toString() =>
      'InsetSheetStance($frame, displayCorners: $displayCorners)';
}

/// A sheet with detents that stands clear of the window's edges at [frame],
/// every corner [SheetLayout.detachedRadius], as a page sheet does in a
/// tablet's wide window and a form sheet with detents in a regular one.
final class const FloatingSheetStance(
  /// Where the sheet stands in the window.
  final Rect frame,
) extends SheetStance {
  /// Creates the stance.
  this : super._();

  @override
  bool operator ==(Object other) =>
      other is FloatingSheetStance && other.frame == frame;

  @override
  int get hashCode => Object.hash(FloatingSheetStance, frame);

  @override
  String toString() => 'FloatingSheetStance($frame)';
}

/// A form sheet's card at [frame] ([SheetStance.formFrame]): it stands clear
/// of the window's edges, never follows a finger and leaves on
/// [SheetLayout.formReleaseDismisses].
final class const FormSheetStance(
  /// Where the card stands in the window.
  final Rect frame,
) extends SheetStance {
  /// Creates the stance.
  this : super._();

  @override
  bool operator ==(Object other) =>
      other is FormSheetStance && other.frame == frame;

  @override
  int get hashCode => Object.hash(FormSheetStance, frame);

  @override
  String toString() => 'FormSheetStance($frame)';
}

/// A sheet that covers the window at every detent, as UIKit's sheet does
/// where the window is compact in height (a phone in landscape).
final class const FullScreenSheetStance() extends SheetStance {
  /// Creates the stance.
  this : super._();

  @override
  bool operator ==(Object other) => other is FullScreenSheetStance;

  @override
  int get hashCode => (FullScreenSheetStance).hashCode;

  @override
  String toString() => 'FullScreenSheetStance()';
}
