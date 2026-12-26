import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion_laws/followed.dart';

/// How a tab bar's circle, a prominent tab's or an action's, comes and goes
/// beside the bar: it slides in from half its width toward the trailing side
/// while it fades in, on a critically damped 0.3 s spring, as UIKit's
/// `setProminentTabIdentifier(_:animated:)` brings its circle in while the
/// platter shrinks.
///
/// It goes as the mirror (not captured).
///
/// Fitted to the iOS 27.2 simulator (tab-bar passport, "Hiding, tabs,
/// prominence and badges").
///
/// See also:
///
///  * `TabBarHidingMotion`, the bar fading away.
///  * `GlassTabBar`, the bar it stands beside.
final class TabCircleMotion({required bool shown, super.clock}) extends Motion {
  /// Creates the motion of a circle that [shown] or not.
  this : _shown = MotionValue<double>(shown ? 1 : 0) {
    own(_shown);
  }

  /// How far the circle shows, from 0 gone to 1 in place.
  double get shown => _shown.valueAt(now);
  final MotionValue<double> _shown;

  /// How far the circle stands from its place along the bar, in points.
  double get slide => _slide.valueAt(now);
  late final _slide = own(MotionValue<double>(0));

  /// The circle comes or goes at time [t]; [away] is where it stands when
  /// gone, half its width toward the trailing side.
  void show(double t, {required bool shown, required double away}) {
    advance(t);
    final target = shown ? 1.0 : 0.0;
    if (_shown.target == target) return;
    if (shown && _shown.valueAt(t) == 0) _slide.snap(t, away);
    _shown.retarget(t, target, spring: _spring);
    _slide.retarget(t, shown ? 0 : away, spring: _spring);
  }

  /// Whether the circle has gone.
  bool get isGone =>
      followed(_shown.target == 0 && shown <= MotionRest.opacity);
}

const Spring _spring = Spring.response(0.3);
