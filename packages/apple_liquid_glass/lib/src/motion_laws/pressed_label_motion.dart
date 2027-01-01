import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:meta/meta.dart';

/// How far the label of a glass control has dimmed under a finger, 0 at rest
/// to 1 ([dim]), whatever the opacity it dims to.
///
/// It dims at the touch and comes back after the finger, a button's a moment
/// after it, on an S, and a bar item's at once, slower. Under Reduce Motion it
/// goes the same: nothing moves, and the label answers the finger.
///
/// Times are seconds on the motion's timeline.
///
/// Fitted to the iOS 27.3 simulator, with and without Reduce Transparency: the
/// springs, and the wait of a button's label. NEAR: a bar item's label comes
/// back whole here, where the last of it came back in one frame there, 0.6 s
/// after the finger.
@internal
final class PressedLabelMotion._({
  required final Spring _returns,
  required final double _wait,
  super.clock,
}) extends Motion {
  /// The label of a glass button.
  PressedLabelMotion.button({MotionClock? clock})
    : this._(
        returns: const Spring.response(0.33),
        wait: 0.06,
        clock: clock,
      );

  /// The glyph or the label of a bar item.
  PressedLabelMotion.barItem({MotionClock? clock})
    : this._(returns: const Spring.response(0.68), wait: 0, clock: clock);

  /// The opacity of a label under a finger on regular glass, on clear glass
  /// and in a bar.
  ///
  /// Measured on the iOS 27.3 simulator, as the mean of what it read with and
  /// without Reduce Transparency, 0.03 to 0.04 apart.
  static const double glassOpacity = 0.67;
  static const double clearOpacity = 0.57;
  static const double barOpacity = 0.59;

  static const _dims = Spring.response(0.11);

  late final _dim = own(
    MotionValue<double>(0, converter: MotionConverter.opacity),
  );

  /// How far the label has dimmed, 0 to 1.
  double get dim => _dim.valueAt(now).clamp(0.0, 1.0);

  /// At [t] the control is pressed under a finger, or no longer.
  void press(double t, {required bool pressed}) {
    advance(t);
    unschedule(#back);
    if (pressed) {
      _dim.retarget(t, 1, spring: _dims);
    } else {
      at(t + _wait, (t) => _dim.retarget(t, 0, spring: _returns), slot: #back);
    }
  }
}
