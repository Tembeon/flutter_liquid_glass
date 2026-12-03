import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// One of the two children of an arrangement.
///
/// UIKit: `UIArrangementViewController.ViewPlacement`.
enum GlassArrangementPlacement {
  /// The child that leads, on top in an overlay, and survives a collapse
  /// unless the secondary has the higher layout priority.
  primary,

  /// The other child.
  secondary,
}

/// A length of a child along an axis of its arrangement.
///
/// UIKit: `UISplitArrangement.Dimension`.
///
/// See also:
///
///  * [GlassDimensionRange], the bounds built from them.
///  * [GlassSplitProperties], how a child takes its share.
@immutable
sealed class GlassDimension {
  const GlassDimension();

  /// [fraction] of the arrangement's length along the axis.
  const factory GlassDimension.fractional(double fraction) = _Fractional;

  /// [points] long.
  const factory GlassDimension.absolute(double points) = _Absolute;

  /// The arrangement's own choice: equal halves where it splits.
  static const GlassDimension automatic = _Automatic();

  /// The child's own size along the axis, its intrinsic width or height.
  static const GlassDimension intrinsic = _Intrinsic();

  // The length in [extent], [intrinsic] the child's own, or null where the
  // dimension leaves it to the arrangement.
  double? _resolve(double extent, double Function() intrinsic);
}

final class _Automatic extends GlassDimension {
  const _Automatic();

  @override
  double? _resolve(double extent, double Function() intrinsic) => null;
}

final class _Intrinsic extends GlassDimension {
  const _Intrinsic();

  @override
  double? _resolve(double extent, double Function() intrinsic) => intrinsic();
}

final class _Fractional extends GlassDimension {
  const _Fractional(this.fraction);

  final double fraction;

  @override
  double? _resolve(double extent, double Function() intrinsic) =>
      extent * fraction;

  @override
  bool operator ==(Object other) =>
      other is _Fractional && other.fraction == fraction;

  @override
  int get hashCode => fraction.hashCode;
}

final class _Absolute extends GlassDimension {
  const _Absolute(this.points);

  final double points;

  @override
  double? _resolve(double extent, double Function() intrinsic) => points;

  @override
  bool operator ==(Object other) =>
      other is _Absolute && other.points == points;

  @override
  int get hashCode => points.hashCode;
}

/// The least, preferred and most length of a child along an axis: the
/// preferred length, held to the most and then to the least, the least
/// winning.
///
/// UIKit: `UISplitArrangement.DimensionRange`.
///
/// See also:
///
///  * [GlassDimension], one of its bounds.
///  * [GlassSplitProperties], which holds a range per axis.
@immutable
final class GlassDimensionRange {
  /// A range; every bound automatic by default.
  const GlassDimensionRange({
    this.minimum = GlassDimension.automatic,
    this.preferred = GlassDimension.automatic,
    this.maximum = GlassDimension.automatic,
  });

  /// The least length.
  final GlassDimension minimum;

  /// The length the child asks for.
  final GlassDimension preferred;

  /// The most length.
  final GlassDimension maximum;

  // The length in [extent], or null where the range leaves it to the
  // arrangement.
  double? _resolve(double extent, double Function() intrinsic) {
    final preferred = this.preferred._resolve(extent, intrinsic);
    final maximum = this.maximum._resolve(extent, intrinsic);
    final minimum = this.minimum._resolve(extent, intrinsic);
    if (preferred == null && maximum == null && minimum == null) return null;
    var length = preferred ?? extent / 2;
    if (maximum != null) length = math.min(length, maximum);
    if (minimum != null) length = math.max(length, minimum);
    return length.clamp(0.0, extent);
  }

  @override
  bool operator ==(Object other) =>
      other is GlassDimensionRange &&
      other.minimum == minimum &&
      other.preferred == preferred &&
      other.maximum == maximum;

  @override
  int get hashCode => Object.hash(minimum, preferred, maximum);
}

/// How a child of a split arrangement takes its share.
///
/// UIKit: `UISplitArrangement.ViewProperties`.
///
/// See also:
///
///  * [GlassSplitArrangement], whose children take them.
///  * [GlassDimensionRange], the width and height they hold.
@immutable
final class GlassSplitProperties {
  /// The properties; the arrangement's own choices by default.
  const GlassSplitProperties({
    this.width = const GlassDimensionRange(),
    this.height = const GlassDimensionRange(),
    this.layoutPriority = 0,
  });

  /// The child's width where the children stand side by side.
  final GlassDimensionRange width;

  /// The child's height where the children stack.
  final GlassDimensionRange height;

  /// Which child survives where the arrangement shows only one: the higher.
  final double layoutPriority;

  @override
  bool operator ==(Object other) =>
      other is GlassSplitProperties &&
      other.width == width &&
      other.height == height &&
      other.layoutPriority == layoutPriority;

  @override
  int get hashCode => Object.hash(width, height, layoutPriority);
}

/// How an arrangement places its two children.
///
/// UIKit: `UIArrangementViewController.Arrangement`.
///
/// See also:
///
///  * [resolveGlassArrangement], which places the children.
@immutable
sealed class GlassArrangementLayout {
  const GlassArrangementLayout();

  /// The children side by side, or stacked, as UIKit's split arrangement places
  /// them by its [axes] and the window's horizontal size class: along the
  /// horizontal axis a regular width stands them side by side, the primary
  /// leading, and a compact one shows only the child of the higher layout
  /// priority, the primary on a tie; along the vertical axis alone a compact
  /// width stacks them, the primary on top, and a regular one shows only the
  /// primary.
  ///
  /// Both axes split as the horizontal one.
  const factory GlassArrangementLayout.split({
    Set<Axis> axes,
    GlassSplitProperties primary,
    GlassSplitProperties secondary,
  }) = GlassSplitArrangement;

  /// Both children over the whole arrangement, the primary on top, as
  /// UIKit's overlay arrangement places them.
  const factory GlassArrangementLayout.overlay() = GlassOverlayArrangement;
}

/// [GlassArrangementLayout.split].
final class GlassSplitArrangement extends GlassArrangementLayout {
  /// Creates the split.
  const GlassSplitArrangement({
    this.axes = const {Axis.horizontal},
    this.primary = const GlassSplitProperties(),
    this.secondary = const GlassSplitProperties(),
  });

  /// The axes the children may split along.
  final Set<Axis> axes;

  /// How the primary takes its share.
  final GlassSplitProperties primary;

  /// How the secondary takes its share.
  final GlassSplitProperties secondary;

  @override
  bool operator ==(Object other) =>
      other is GlassSplitArrangement &&
      setEquals(other.axes, axes) &&
      other.primary == primary &&
      other.secondary == secondary;

  @override
  int get hashCode =>
      Object.hash(Object.hashAllUnordered(axes), primary, secondary);
}

/// [GlassArrangementLayout.overlay].
final class GlassOverlayArrangement extends GlassArrangementLayout {
  /// Creates the overlay.
  const GlassOverlayArrangement();

  @override
  bool operator ==(Object other) => other is GlassOverlayArrangement;

  @override
  int get hashCode => (GlassOverlayArrangement).hashCode;
}

/// Where an arrangement puts its children: a rect for each that shows,
/// null for one it hides, and whether the primary is drawn over the
/// secondary.
///
/// See also:
///
///  * [resolveGlassArrangement], which returns them.
typedef GlassArrangementFrames = ({
  Rect? primary,
  Rect? secondary,
  bool primaryOnTop,
});

/// The frames of [layout]'s children in an arrangement of [size], under a
/// regular horizontal size class when [regularWidth], mirrored when [rtl];
/// [intrinsic] answers a child's own length along an axis.
///
/// An automatic split takes equal halves; a fraction is of the arrangement, an
/// absolute length is in points, and the minimum wins over the preferred
/// length, the maximum clamping it.
///
/// Measured on the iOS 27.2 simulator (arrangement passport, "Split,
/// horizontal axis, regular width").
///
/// See also:
///
///  * [GlassArrangementLayout], the layout it resolves.
///  * [GlassArrangementFrames], what it returns.
GlassArrangementFrames resolveGlassArrangement(
  GlassArrangementLayout layout, {
  required Size size,
  required bool regularWidth,
  bool rtl = false,
  double Function(GlassArrangementPlacement placement, Axis axis)? intrinsic,
}) {
  final whole = Offset.zero & size;
  switch (layout) {
    case GlassOverlayArrangement():
      return (primary: whole, secondary: whole, primaryOnTop: true);
    case GlassSplitArrangement(:final axes, :final primary, :final secondary):
      final horizontal = axes.contains(Axis.horizontal);
      final splits = horizontal ? regularWidth : !regularWidth;
      if (!splits) {
        final secondaryWins =
            horizontal && secondary.layoutPriority > primary.layoutPriority;
        return secondaryWins
            ? (primary: null, secondary: whole, primaryOnTop: false)
            : (primary: whole, secondary: null, primaryOnTop: false);
      }
      final axis = horizontal ? Axis.horizontal : Axis.vertical;
      final extent = horizontal ? size.width : size.height;
      double own(GlassArrangementPlacement placement) =>
          intrinsic?.call(placement, axis) ?? 0;
      GlassDimensionRange range(GlassSplitProperties properties) =>
          horizontal ? properties.width : properties.height;
      final lead =
          range(primary)._resolve(
            extent,
            () => own(GlassArrangementPlacement.primary),
          ) ??
          switch (range(secondary)._resolve(
            extent,
            () => own(GlassArrangementPlacement.secondary),
          )) {
            final trail? => extent - trail,
            null => extent / 2,
          };
      if (!horizontal) {
        return (
          primary: Rect.fromLTWH(0, 0, size.width, lead),
          secondary: Rect.fromLTWH(0, lead, size.width, size.height - lead),
          primaryOnTop: false,
        );
      }
      return rtl
          ? (
              primary: Rect.fromLTWH(size.width - lead, 0, lead, size.height),
              secondary: Rect.fromLTWH(0, 0, size.width - lead, size.height),
              primaryOnTop: false,
            )
          : (
              primary: Rect.fromLTWH(0, 0, lead, size.height),
              secondary: Rect.fromLTWH(lead, 0, size.width - lead, size.height),
              primaryOnTop: false,
            );
  }
}
