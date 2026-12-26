import 'dart:math' as math;
import 'dart:ui';

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_tuning.dart';
import 'package:apple_liquid_glass/src/motion_laws/zoom_frame.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show AxisDirection;
import 'package:meta/meta.dart';

/// The frame law of a finger that pulls a zoom open out of its source: the
/// drag that closes it ([ZoomFrame.dragFrame]) run the other way, for a page
/// and a sheet alike.
///
/// The edge of the frame that looks the way of the pull keeps under the
/// finger, from the source's to the target's, and the others come along by the
/// same share. Pulled back past the source, the frame resists on the drag's
/// rubber band. A release opens it as a drag's release closes it: past
/// [ZoomTuning.dismissThreshold] points of [Projection.fast], from where the
/// pull began. A finger on its way back is that closing drag itself, and
/// closes it as far from the target.
///
/// Not measured: iOS opens no zoom by a finger. What it shares with the drag
/// is measured there.
@internal
@immutable
final class const ZoomPull({
  /// Where the source stood as the pull began.
  required final Rect source,

  /// What the zoom opens into.
  required final Rect target,

  /// The way the finger pulls.
  required final AxisDirection direction,
}) {
  /// The pull that brings a frame from [source] to [target].
  this;

  /// The speed, in points a second, from which a finger that moves back
  /// against the pull means it: slower than that a release projects nothing
  /// ([SheetTuning.release]), and a finger that settled a little as it lifted
  /// has not turned.
  static final double _turned = SheetTuning.release.minSpeed;

  static const _exits = [
    ProjectionExit(threshold: ZoomTuning.dismissThreshold),
  ];

  /// How far the finger travels to bring the frame to the target, in points.
  ///
  /// At least [ZoomTuning.dismissThreshold], for a source whose edge lies
  /// next to the target's.
  double get reach => math.max(
    ZoomTuning.dismissThreshold,
    switch (direction) {
      AxisDirection.up => source.top - target.top,
      AxisDirection.down => target.bottom - source.bottom,
      AxisDirection.left => source.left - target.left,
      AxisDirection.right => target.right - source.right,
    },
  );

  /// How far [travel] of the finger has brought the frame, 0 at the source
  /// and 1 at the target.
  double shareAt(double travel) => (travel / reach).clamp(0.0, 1.0);

  /// The frame after [travel] of the finger.
  Rect frameAt(double travel) {
    if (travel >= 0) return Rect.lerp(source, target, shareAt(travel))!;
    final back = RubberBand(
      0,
      double.infinity,
      dimension: target.shortestSide,
    ).apply(travel);
    return source.shift(alongOf(direction) * back);
  }

  /// The opacity of what the zoom opens into after [travel]: all there halfway
  /// to where a release opens it, under the source's look ([lookAt]), so
  /// nothing behind the two shows through them wherever the finger rests.
  static double contentAt(double travel) =>
      Ramp.fraction(travel, 0, ZoomTuning.dismissThreshold / 2);

  /// The opacity of the source's look after [travel], over the content: gone
  /// where a release opens the zoom.
  static double lookAt(double travel) =>
      1 -
      Ramp.fraction(
        travel,
        ZoomTuning.dismissThreshold / 2,
        ZoomTuning.dismissThreshold,
      );

  /// Whether a finger let go after [travel] at [velocity], both along the
  /// pull, opens the zoom.
  bool opens(double travel, double velocity) => velocity <= -_turned
      ? Projection.fast.exitFor(reach - travel, -velocity, _exits) == null
      : Projection.fast.exitFor(travel, velocity, _exits) != null;

  /// The unit step toward [direction] on the screen.
  static Offset alongOf(AxisDirection direction) => switch (direction) {
    AxisDirection.up => const Offset(0, -1),
    AxisDirection.down => const Offset(0, 1),
    AxisDirection.left => const Offset(-1, 0),
    AxisDirection.right => const Offset(1, 0),
  };

  @override
  bool operator ==(Object other) =>
      other is ZoomPull &&
      other.source == source &&
      other.target == target &&
      other.direction == direction;

  @override
  int get hashCode => Object.hash(source, target, direction);

  @override
  String toString() => 'ZoomPull($source, $target, $direction)';
}
