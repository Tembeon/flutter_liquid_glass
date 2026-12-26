import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

const _animations = <MotionAnimation>[
  Spring.response(0.3),
  Spring.response(0.4, dampingRatio: 0.6),
  TimingCurve(duration: 0.25),
];

// A column of some of six items, in any order and of any heights.
Map<Object, Rect> _column(math.Random random) {
  final ids = [for (var i = 0; i < 6; i++) i]..shuffle(random);
  final rects = <Object, Rect>{};
  var y = 0.0;
  for (final id in ids.take(random.nextInt(7))) {
    final height = 20.0 + random.nextInt(40);
    rects[id] = Rect.fromLTWH(0, y, 100.0 + random.nextInt(50), height);
    y += height;
  }
  return rects;
}

void main() {
  test('whatever is laid out, held, dropped and moved in the middle of a '
      'change, no item jumps without being told to and each comes to rest '
      'where it was laid out last', () {
    for (var seed = 0; seed < 300; seed++) {
      final random = math.Random(seed);
      final motion = LayoutMotion();
      var laid = _column(random);
      motion.layout(0, laid);
      final log = StringBuffer('seed $seed:');
      var t = 0.0;
      // Held through any layout, an item that left and came back too.
      void release() {
        for (final id in motion.ids.where(motion.isHeld).toList()) {
          motion.releaseItem(t, id, animation: _animations.first);
        }
      }

      for (var k = 0; k < 12; k++) {
        t += random.nextDouble() * 0.3;
        motion.advance(t);
        final drawn = {for (final id in motion.ids) id: motion.item(id).rect};
        final id = laid.isEmpty
            ? null
            : laid.keys.elementAt(random.nextInt(laid.length));
        var jumps = false;
        switch (random.nextInt(5)) {
          case 0 || 1:
            log.write(' animate');
            motion.layout(
              t,
              laid = _column(random),
              animation: _animations[random.nextInt(_animations.length)],
            );
          case 2:
            log.write(' lay out');
            jumps = true;
            motion.layout(t, laid = _column(random));
          case 3 when id != null:
            log.write(' hold $id');
            jumps = true;
            motion.holdItem(
              t,
              id,
              laid[id]!.shift(Offset(0, random.nextDouble() * 80 - 40)),
            );
          case 4:
            log.write(' release');
            release();
        }
        if (jumps) continue;
        for (final MapEntry(:key, :value) in drawn.entries) {
          if (!motion.contains(key)) continue;
          expect(
            motion.item(key).rect,
            rectMoreOrLessEquals(value, epsilon: 1e-6),
            reason: '$key of $log at $t',
          );
        }
      }
      release();
      motion.advance(t + 10);
      expect(motion.isSettled, isTrue, reason: '$log');
      expect(motion.ids.toSet(), laid.keys.toSet(), reason: '$log');
      for (final MapEntry(:key, :value) in laid.entries) {
        final item = motion.item(key);
        final reason = '$key of $log';
        expect(
          item.rect,
          rectMoreOrLessEquals(value, epsilon: 0.1),
          reason: reason,
        );
        expect(item.pose.opacity, closeTo(1, 0.01), reason: reason);
        expect(motion.isLeaving(key), isFalse, reason: reason);
      }
    }
  });
}
