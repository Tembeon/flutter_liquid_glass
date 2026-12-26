import 'package:apple_liquid_glass/motion/animation.dart';

/// How a law answers from state of its own.
extension FollowedState on Motion {
  /// [state], read so that what asks for it follows the motion.
  ///
  /// What tracks its reads, a [MotionSelection] or a `MotionDriven`, follows a
  /// motion through [Motion.now] alone: a getter that answers from a flag
  /// without it leaves what is made from the flag standing when the flag
  /// changes. A getter that returns early reads [Motion.now] first instead.
  T followed<T>(T state) {
    final _ = now;
    return state;
  }
}
