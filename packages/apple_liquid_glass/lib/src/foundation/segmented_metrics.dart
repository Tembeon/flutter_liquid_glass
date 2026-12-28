import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

part 'package:apple_liquid_glass/src/foundation/segmented_metrics.style.g.dart';

/// The geometry of a segmented control: its height, the gap between its
/// track and the resting lens, and the padding a segment sized by its
/// content gives its item; iOS's by default.
///
/// A design system of another size gives a raw selector its own. The lens
/// rests by it and lifts over its segment by iOS's points, 24 wider and 16
/// taller; its rubber band, the finger's distances (the 70 points a release
/// may stray) and the springs keep iOS's values.
///
/// See also:
///
///  * `SegmentedSelectorLayout`, the layout that reads it.
///  * `GlassSegmentedControl`, the widget drawn at it.
@immutable
final class const GlassSegmentedControlMetrics({
  /// The height of the control.
  required final double height,

  /// The gap between the track and its resting lens.
  required final double inset,

  /// The padding on each side of a segment's item when segments size by
  /// content.
  required final double padding,
}) with Diagnosticable, _$GlassSegmentedControlMetrics {
  /// Describes a segmented control's geometry.
  this;

  /// iOS 27's `UISegmentedControl`: 32 points tall with the lens 2 points
  /// in, and 9.15 points a side around a segment's label when segments size
  /// by content (UIKit pads a label by 9; the rest covers Flutter's label
  /// widths).
  ///
  /// Fitted to a device's content-sized rows: the padding. Measured: the height
  /// and the inset (segmented-control passport, "Spec").
  static const ios = GlassSegmentedControlMetrics(
    height: 32,
    inset: 2,
    padding: 9.15,
  );

  /// The height of the resting lens.
  double get lensHeight => height - 2 * inset;

  /// What a segment of an item [item] wide claims: the item and its padding
  /// a side, at least the height.
  double claim(double item) => math.max(height, item + 2 * padding);

  /// The metrics between [a] and [b] at [t]; a null end jumps to the other
  /// at the middle.
  static GlassSegmentedControlMetrics? lerp(
    GlassSegmentedControlMetrics? a,
    GlassSegmentedControlMetrics? b,
    double t,
  ) => _$lerpGlassSegmentedControlMetrics(a, b, t);
}
