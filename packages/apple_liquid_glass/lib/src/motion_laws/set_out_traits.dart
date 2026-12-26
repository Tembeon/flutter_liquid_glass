import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:flutter/foundation.dart';

/// The preferences a presentation's look is worn under: those it set out with.
///
/// A look that Reduce Motion takes the scale from has none to go on from where
/// the setting is switched on its way: the scale would be gone, or there, from
/// one frame to the next. So it ends its way as it began, as the animations
/// under it do, and one that rests takes the setting as it sets out again.
///
/// Its motion tells it of each advance ([Motion.didAdvance]), which every
/// command begins with.
@internal
final class SetOutTraits(final PresentedProgress _motion) {
  MotionTraits? _traits;

  /// Whether the look is worn as under Reduce Motion.
  bool get reduceMotion => worn.reduceMotion;

  /// The traits to wear the look under.
  MotionTraits get worn => _traits ?? _motion.traits;

  /// The motion has advanced.
  void advanced() {
    switch (_motion.presence) {
      case PresenceStatus.hidden || PresenceStatus.shown:
        _traits = _motion.traits;
      case PresenceStatus.opening || PresenceStatus.leaving:
        _traits ??= _motion.traits;
    }
  }
}
