import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:flutter_test/flutter_test.dart';

double _spring(double seconds) {
  if (seconds <= 0) return 0;
  final angle = 2 * math.pi / 0.338 * seconds;
  return 1 - (1 + angle) * math.exp(-angle);
}

void main() {
  late ManualMotionClock clock;
  late TabSidebarMotion motion;

  setUp(() {
    clock = ManualMotionClock();
    motion = TabSidebarMotion(clock: clock, side: 280);
  });

  void at(double t) {
    clock.advanceTo(t);
    motion.advance(t);
  }

  for (final shown in [true, false]) {
    test('the side slides ${shown ? 'in' : 'out'} on a critically damped '
        "spring and the content goes beside it, at the side's edge", () {
      motion
        ..jump(0, shown: !shown, beside: !shown)
        ..show(0, shown: shown, beside: shown);
      for (final t in [0.0, 0.05, 0.1, 0.2, 0.4]) {
        at(t);
        expect(
          motion.reveal,
          moreOrLessEquals(
            shown ? _spring(t) : 1 - _spring(t),
            epsilon: 1e-3,
          ),
        );
        expect(motion.room, motion.reveal);
      }
      at(2);
      expect(motion.reveal, moreOrLessEquals(shown ? 1 : 0));
      expect(motion.isSettled, isTrue);
    });
  }

  test('the content goes back at once under a sidebar that grows out of its '
      'rail over it', () {
    motion
      ..jump(0, shown: true, beside: true)
      ..show(1, shown: true, beside: false);
    at(1.1);
    expect(motion.room, moreOrLessEquals(1 - _spring(0.1), epsilon: 1e-3));
    expect(motion.reveal, 1);
  });

  test('what goes to its place already goes on as it set off', () {
    motion
      ..show(0, shown: true, beside: true)
      ..show(0.1, shown: true, beside: true);
    at(0.2);
    expect(motion.reveal, moreOrLessEquals(_spring(0.2), epsilon: 1e-3));
  });

  test('a side turned back midway keeps its place and its speed', () {
    motion.show(0, shown: true, beside: true);
    at(0.099);
    final before = motion.reveal;
    at(0.1);
    final turned = motion.reveal;
    motion.show(0.1, shown: false, beside: false);
    expect(motion.reveal, turned);
    at(0.101);
    expect(
      motion.reveal - turned,
      moreOrLessEquals(turned - before, epsilon: 1e-3),
    );
    expect(motion.room, motion.reveal);
    at(2);
    expect(motion.reveal, moreOrLessEquals(0));
  });

  test('under Reduce Motion the side slides on a shorter spring, and the '
      'content with it', () {
    motion
      ..traits = const MotionTraits(reduceMotion: true)
      ..show(0, shown: true, beside: true);
    for (final t in [0.02, 0.05, 0.1]) {
      at(t);
      expect(motion.reveal, greaterThan(_spring(t)));
      expect(motion.room, motion.reveal);
    }
    at(0.15);
    expect(motion.reveal, greaterThan(0.98));
  });
}
