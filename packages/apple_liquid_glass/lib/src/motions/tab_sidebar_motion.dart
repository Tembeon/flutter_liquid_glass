import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/src/motions/liquid_morph_tuning.dart';

/// How a tab scaffold's chrome on a regular width moves: the glass of the
/// sidebar's button becoming the tab sidebar and back, and the side folding
/// into its rail.
///
/// See also:
///
///  * `ColumnFold`, the drag that folds a side.
///  * `GlassTabScaffold`, the scaffold that runs it.
abstract final class TabSidebarMotion() {
  /// Moves the glass between the sidebar's button and the sidebar: [across],
  /// how far its place and width have gone from the button's to the sidebar's,
  /// and [down], how far its top and height have, each 0 at the button and 1 at
  /// the sidebar.
  ///
  /// As UIKit moves it from its bar at the top on an iPad: to the sidebar it
  /// widens across first and grows down 0.105 s later, back to the bar it
  /// shrinks up first and narrows 0.13 s later. A change before a stage starts
  /// drops that stage. Under Reduce Motion each stage runs on the liquid
  /// morph's reduced form, critically damped at 0.15 s.
  ///
  /// It retargets the two values at their clock's time and opens no
  /// transaction, so the layout of the frame it runs in keeps the spring and
  /// the start the app's change gave it: a `MotionLayout` changed with the
  /// sidebar does not wait for the second stage.
  ///
  /// Fitted to the iOS 27.2 simulator (tab-sidebar-api passport, "A split
  /// view in each tab"). From UIKit's code: the Reduce Motion spring
  /// (liquid-morph-transitions passport, "Spec").
  static void morph(
    MotionValue<double> across,
    MotionValue<double> down, {
    required bool toSidebar,
  }) {
    final to = toSidebar ? 1.0 : 0.0;
    void aim(MotionValue<double> value, Spring spring, [double delay = 0]) =>
        value.retarget(value.clock.now, to, spring: spring, delay: delay);
    if (toSidebar) {
      aim(across, _showAcross);
      aim(down, _showDown, _showDelay);
    } else {
      aim(down, _hideDown);
      aim(across, _hideAcross, _hideDelay);
    }
  }

  /// Moves the side's [width] to [to] as it folds into the rail or out of it:
  /// the package's own spring, critically damped with a 0.2 s response.
  ///
  /// A hand that moves on while it runs aims it again on the same spring.
  static void fold(MotionValue<double> width, {required double to}) =>
      withSpring(_fold, () => width.target = to);
}

const Spring _fold = Spring.response(0.2, dampingRatio: 1);

const Spring _showAcross = Spring.response(
  0.198,
  dampingRatio: 1,
  reduced: LiquidMorphTuning.reduced,
);
const Spring _showDown = Spring.response(
  0.4,
  dampingRatio: 0.9,
  reduced: LiquidMorphTuning.reduced,
);
const double _showDelay = 0.105;
const Spring _hideDown = Spring.response(
  0.287,
  dampingRatio: 0.83,
  reduced: LiquidMorphTuning.reduced,
);
const Spring _hideAcross = Spring.response(
  0.447,
  dampingRatio: 1,
  reduced: LiquidMorphTuning.reduced,
);
const double _hideDelay = 0.13;
