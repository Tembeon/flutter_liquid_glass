import 'package:apple_liquid_glass/kinesis/testing.dart';
import 'package:apple_liquid_glass/src/motions/small_lens.dart';
import 'package:apple_liquid_glass/src/motions/switch_motion.dart';

import 'onset.dart';

/// A switch knob's lens at the iOS metrics, on a clock of [frameRate].
SmallLens knobLens({double frameRate = 60}) => SmallLens(
  restSize: GlassSwitchMetrics.ios.knobSize,
  liftedSize: GlassSwitchMetrics.ios.liftedKnobSize,
  clock: ManualMotionClock(frameRate: frameRate),
);

/// Seconds a switch knob's lens lift needs to reach [progress].
double timeToLift(double progress) {
  final lens = knobLens();
  lens.lift(0);
  return timeToReach(lens.progress, progress);
}
