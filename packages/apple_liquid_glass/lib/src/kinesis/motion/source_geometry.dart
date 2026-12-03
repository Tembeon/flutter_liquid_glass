import 'package:apple_liquid_glass/src/kinesis/motion/motion.dart';
import 'package:flutter/painting.dart';
import 'package:meta/meta.dart';

/// Where a presentation grows from, in global coordinates.
///
/// See also:
///
///  * [Sourced], a motion that is told the geometry.
///  * `MotionSource`, which says where the source is.
@immutable
final class SourceGeometry {
  /// Creates the geometry of a source at [rect] with [borderRadius].
  const SourceGeometry({
    required this.rect,
    this.borderRadius = BorderRadius.zero,
  });

  /// The source's bounds, in global coordinates.
  final Rect rect;

  /// The source's corners.
  final BorderRadius borderRadius;

  @override
  bool operator ==(Object other) =>
      other is SourceGeometry &&
      other.rect == rect &&
      other.borderRadius == borderRadius;

  @override
  int get hashCode => Object.hash(rect, borderRadius);
}

/// A motion that grows out of a source and back into it: the shell tells
/// it where the source is when it commits and in every frame's resolve
/// phase after that, before paint.
///
/// See also:
///
///  * [SourceGeometry], what it is told.
///  * `Presented`, what a shell needs from the motion it presents.
base mixin Sourced on Motion {
  /// The source is at [geometry] at time [t]; null once nothing shows it
  /// (its widget went away), and the motion decides how to end without it.
  void sourceMoved(double t, SourceGeometry? geometry);
}
