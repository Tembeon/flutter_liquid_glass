import 'package:apple_liquid_glass/src/motion/animation/converter.dart';
import 'package:apple_liquid_glass/src/motion/animation/motion.dart';
import 'package:apple_liquid_glass/src/motion/animation/value.dart';
import 'package:meta/meta.dart';

/// One value as a motion, for a widget that keeps a single value: held in a
/// `MotionScope` the value moves by the motion preferences of its place,
/// which a value no motion owns cannot know.
@internal
final class ValueMotion<T>(
  T initial, {
  MotionConverter<T>? converter,
  super.clock,
}) extends Motion {
  /// Creates the motion of a value that starts at [initial].
  this : value = MotionValue(initial, converter: converter) {
    own(value);
  }

  /// The value.
  final MotionValue<T> value;
}
