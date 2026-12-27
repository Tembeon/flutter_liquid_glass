import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/src/motion_laws/date_picker_motion.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const fade = DatePickerTuning.reducedMotionDuration;

  DatePickerMotion opened({bool reduced = false}) =>
      DatePickerMotion(clock: ManualMotionClock())
        ..traits = MotionTraits(reduceMotion: reduced)
        ..open(0);

  for (final reduced in [false, true]) {
    test('an open overlay whose page goes fades at once and in full size, '
        'reduced: $reduced', () {
      final motion = opened(reduced: reduced)..advance(2);
      expect(motion.standsStill, isFalse);
      expect(motion.leaveWithPage(2), isTrue);
      expect(motion.standsStill, isTrue);
      expect(motion.isOpen, isFalse);
      expect(motion.presence, PresenceStatus.leaving);
      motion.advance(2 + fade / 2);
      expect(motion.opacity, closeTo(0.5, 0.01));
      expect(motion.scale, closeTo(1, 1e-3));
      expect(motion.height(300), closeTo(300, 0.5));
      motion.advance(2 + fade);
      expect(motion.opacity, 0);
      expect(motion.presence, PresenceStatus.hidden);
    });
  }

  test('one that still opens goes on from where it is as it fades', () {
    const at = DatePickerTuning.openDelay + 0.08;
    final motion = opened()..advance(at);
    final (scale, opacity) = (motion.scale, motion.opacity);
    expect(opacity, inExclusiveRange(0.1, 0.9));
    motion.leaveWithPage(at);
    expect((motion.scale, motion.opacity), (scale, opacity));
    motion.advance(at + 0.01);
    expect(motion.scale, greaterThan(scale));
    expect(motion.opacity, closeTo(opacity, 0.12));
    motion.advance(at + fade);
    expect(motion.isClosed, isTrue);
  });

  test('one that has not begun to show is gone at once', () {
    final motion = opened()..advance(0.05);
    expect(motion.leaveWithPage(0.05), isFalse);
    expect(motion.presence, PresenceStatus.hidden);
    motion.advance(1);
    expect(motion.opacity, 0);
  });

  test('one that closes already goes on to', () {
    final motion = opened()
      ..advance(2)
      ..leave(2)
      ..advance(2.1);
    expect(motion.leaveWithPage(2.1), isTrue);
    expect(motion.standsStill, isFalse);
    motion.advance(3);
    expect(motion.presence, PresenceStatus.hidden);
  });
}
