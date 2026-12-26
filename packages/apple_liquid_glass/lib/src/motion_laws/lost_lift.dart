import 'dart:math' as math;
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
  // In logical pixels, for what goes home the farthest: a lift of a hair is
  // there as soon as any length is.
  late final _far = own(
    MotionValue<double>(0, converter: MotionConverter.length),
  );
  double _reach = 1;

  /// 1 as it went, 0 once it is home, and past that as the spring swings.
  double get left => _far.valueAt(now) / _reach;

  /// A change at [t] takes it off a body of [size], or off none, with a lift
  /// that is on its way home: it goes on from there as before. The lift moves
  /// what it moves by up to [reach] pixels.
  void lose(double t, Size? size, {required double reach}) {
    if (size != null) _home = FlexSpec.forSize(size).scaleSpring;
    _reach = math.max(reach, MotionRest.length);
    _far
      ..snap(t, _reach)
      ..animate(t, 0, animation: _home);
  }

  /// At [t] the body has what it lifts after all: nothing goes home.
  void keep(double t) => _far.snap(t, 0);

  late Spring _home;
}
