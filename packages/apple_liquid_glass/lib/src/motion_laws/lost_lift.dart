import 'dart:ui' show Size;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion_laws/flex_spec.dart';
import 'package:meta/meta.dart';

/// How much is [left] of the lift of a press in what a change took off the body
/// the press lifts: that goes home as glass does which a finger lets go of.
///
/// Not measured: what UIKit makes of a capsule that comes apart under a finger.
@internal
final class LostLift({super.clock}) extends Motion {
  late final _left = own(
    MotionValue<double>(0, converter: MotionConverter.opacity),
  );

  /// 1 as it went, 0 once it is home, and past that as the spring swings.
  double get left => _left.valueAt(now);

  /// A change at [t] takes it off a body of [size].
  void lose(double t, Size size) => _left
    ..snap(t, 1)
    ..animate(t, 0, animation: FlexSpec.forSize(size).scaleSpring);
}
