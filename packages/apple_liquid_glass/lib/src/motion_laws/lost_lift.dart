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

  /// A change at [t] takes it off a body of [size], or off none, with a lift
  /// that is on its way home: it goes on from there as before.
  void lose(double t, Size? size) {
    if (size != null) _home = FlexSpec.forSize(size).scaleSpring;
    _left
      ..snap(t, 1)
      ..animate(t, 0, animation: _home);
  }

  late Spring _home;
}
