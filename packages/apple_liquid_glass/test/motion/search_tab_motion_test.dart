import 'dart:math' as math;

import 'package:apple_liquid_glass/kinesis.dart';
import 'package:apple_liquid_glass/kinesis/testing.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:flutter_test/flutter_test.dart';

double _criticalShare(double response, double t) {
  final omega = 2 * math.pi / response;
  return 1 - (1 + omega * t) * math.exp(-omega * t);
}

void main() {
  tearDown(() => MotionTraits.debugPlatformOverride = null);

  test('under Reduce Motion the bar turns into the field on the reduced '
      'morph, critically damped at 0.15 s', () {
    MotionTraits.debugPlatformOverride = const MotionTraits(
      reduceMotion: true,
    );
    final motion = SearchTabMotion(
      open: false,
      clock: ManualMotionClock(frameRate: 60),
    );
    motion.turn(1, open: true);
    motion.advance(1.05);
    expect(
      motion.morph,
      moreOrLessEquals(_criticalShare(0.15, 0.05), epsilon: 1e-3),
    );
  });
}
