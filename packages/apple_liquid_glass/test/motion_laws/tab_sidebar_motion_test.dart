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

  double roomAt(double t) {
    clock.advanceTo(t);
    motion.advance(t);
    return motion.room;
  }

  test('the content makes room as the glass widens into the sidebar, and '
      'gives it back as the glass narrows, 0.13 s after it shrinks', () {
    motion.morph(0, toSidebar: true, beside: true);
    for (final t in [0.0, 0.05, 0.1, 0.2, 0.4]) {
      expect(roomAt(t), moreOrLessEquals(_spring(t), epsilon: 1e-3));
    }
    expect(roomAt(2), moreOrLessEquals(1, epsilon: 1e-3));
    motion.morph(2, toSidebar: false, beside: false);
    expect(roomAt(2.12), moreOrLessEquals(1, epsilon: 1e-3));
    expect(motion.down, lessThan(0.5));
    for (final t in [0.05, 0.1, 0.2, 0.4]) {
      expect(roomAt(2.13 + t), moreOrLessEquals(1 - _spring(t), epsilon: 1e-3));
    }
    expect(roomAt(4), moreOrLessEquals(0, epsilon: 1e-3));
  });

  test('the content goes back at once under a sidebar that grows out of its '
      'rail over it', () {
    motion.jump(0, toSidebar: true, beside: true);
    expect(roomAt(0), 1);
    motion.morph(1, toSidebar: true, beside: false);
    expect(roomAt(1.1), moreOrLessEquals(1 - _spring(0.1), epsilon: 1e-3));
  });

  test('what goes to its place already goes on as it set off', () {
    motion
      ..morph(0, toSidebar: true, beside: true)
      ..morph(0.1, toSidebar: true, beside: true);
    expect(roomAt(0.2), moreOrLessEquals(_spring(0.2), epsilon: 1e-3));
    motion.morph(0.2, toSidebar: false, beside: false);
    roomAt(0.3);
    motion.morph(0.3, toSidebar: false, beside: false);
    final waits = roomAt(0.33);
    expect(roomAt(0.4), lessThan(waits));
  });

  test('under Reduce Motion the content goes on the spring of the glass', () {
    motion
      ..traits = const MotionTraits(reduceMotion: true)
      ..morph(0, toSidebar: true, beside: true);
    for (final t in [0.02, 0.05, 0.1]) {
      expect(roomAt(t), moreOrLessEquals(motion.across, epsilon: 1e-6));
      expect(motion.room, greaterThan(_spring(t)));
    }
  });
}
