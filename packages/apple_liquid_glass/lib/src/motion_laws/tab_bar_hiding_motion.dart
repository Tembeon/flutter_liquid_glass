import 'dart:ui' show Offset;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:meta/meta.dart';

/// How a floating tab bar fades away for a page that hides it and comes back:
/// in place, on a critically damped 0.3 s spring, as UIKit's
/// `setTabBarHidden(_:animated:)` fades its floating bar, the page's safe area
/// following the same curve.
///
/// Fitted to the iOS 27.2 simulator's live values, where it is the layout
/// spring of the bar's other changes (tab-bar passport, "Hiding, tabs,
/// prominence and badges").
///
/// See also:
///
///  * `TabCircleMotion`, a tab bar's circle coming and going.
///  * `GlassTabBar`, the bar that hides.
abstract final class TabBarHidingMotion() {
  /// Moves [shown], how far the bar shows from 0 to 1, to its end for
  /// [hidden]. Nothing else in the frame moves on its spring: the islands of
  /// a page that takes the bar's place move on their container's own.
  static void hide(MotionValue<double> shown, {required bool hidden}) {
    final target = hidden ? 0.0 : 1.0;
    if (shown.target == target) return;
    shown.retarget(shown.clock.now, target, spring: _spring);
  }
}

const Spring _spring = Spring.response(0.3);

/// How the tabs of iPhone Duo's column of bars go for a page that hides them
/// and come back.
///
/// As such a page comes their glass stands empty at [away] from its place in
/// the first frame and fades out there, and as it goes they are back whole at
/// once, under Reduce Motion too. A page that hides or shows them as it stands
/// does so in one frame.
///
/// Measured on the iOS 27.3 simulator, on both displays. NEAR: the curve of the
/// fade.
@internal
abstract final class ColumnTabsHidingMotion() {
  /// How far from its place the glass goes out: toward the edge the column
  /// stands at, and down.
  static const away = Offset(24, 3);

  static const _fade = TimingCurve.linear(duration: 0.1);

  /// Moves [shown], how far the tabs show from 0 to 1, to its end for
  /// [hidden]: at once, but where the page that hides them [comes].
  static void hide(
    MotionValue<double> shown, {
    required bool hidden,
    required bool comes,
  }) {
    final target = hidden ? 0.0 : 1.0;
    if (shown.target == target) return;
    final now = shown.clock.now;
    if (hidden && comes) {
      shown.animate(now, target, animation: _fade);
    } else {
      shown.snap(now, target);
    }
  }
}
