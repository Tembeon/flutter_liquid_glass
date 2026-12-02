import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/painting.dart';

void main() {
  test('a materializing body starts larger by a fifth of its extent, at most '
      '16 points a side, and settles to its size', () {
    expect(GlassIslandMorph.materializeScale(40, 0), 1.2);
    expect(GlassIslandMorph.materializeScale(200, 0), 1 + 16 / 200);
    expect(GlassIslandMorph.materializeScale(200, 0.5), 1 + 8 / 200);
    expect(GlassIslandMorph.materializeScale(200, 1), 1);
  });

  test("an island grows out of a fifth of its size at its neighbour's "
      'center', () {
    final from = GlassIslandMorph.grownFrom(
      const Rect.fromLTWH(100, 0, 80, 40),
      const Rect.fromLTWH(0, 0, 40, 40),
    );
    expect(
      from,
      Rect.fromCenter(center: const Offset(20, 20), width: 16, height: 8),
    );
  });

  test('a body leaving without a neighbour fades out growing and is unseen '
      'once it rests', () {
    final motion = GlassIslandLeaveMotion();
    expect(motion.frame.opacity, 0);
    motion.leave(
      0,
      from: const Rect.fromLTWH(0, 0, 100, 40),
      into: null,
      shape: LiquidRoundedSuperellipse.capsule,
      tint: null,
      springs: const RectSprings.all(Spring.smooth),
    );
    motion.advance(0.1);
    final fading = motion.frame;
    expect(fading.opacity, inExclusiveRange(0, 1));
    expect(fading.scaleX, greaterThan(1));
    motion.advance(3);
    motion.hideAtRest(3);
    expect(motion.isActive, isFalse);
    expect(motion.frame.opacity, 0);
  });
}
