import 'package:apple_liquid_glass/kinesis/testing.dart';
import 'package:apple_liquid_glass/src/motions/small_lens.dart';
import 'package:apple_liquid_glass/src/motions/switch_motion.dart';

import 'onset.dart';

/// A switch thumb's lens at the iOS metrics, on a clock of [frameRate].
SmallLens thumbLens({double frameRate = 60}) => SmallLens(
  restSize: GlassSwitchMetrics.ios.thumbSize,
  liftedSize: GlassSwitchMetrics.ios.liftedThumbSize,
  clock: ManualMotionClock(frameRate: frameRate),
);

/// Seconds a switch thumb's lens lift needs to reach [progress].
double timeToLift(double progress) {
  final lens = thumbLens();
  lens.lift(0);
  return timeToReach(lens.progress, progress);
}
