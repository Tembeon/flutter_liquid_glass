import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/src/motion_laws/progress_motion.dart';
import 'package:flutter_test/flutter_test.dart';

(double, double) _at(ProgressMotion motion, double t) {
  motion.advance(t);
  return (motion.fraction.valueAt(t), motion.opacity.valueAt(t));
}

void main() {
  test('a run goes at one speed from where it starts to where it ends, seen '
      'while there is any progress', () {
    for (final (from, to, seconds) in [
      (0.0, 1.0, 2.0),
      (1.0, 0.0, 2.0),
      (0.25, 0.75, 1.0),
      (0.75, 0.25, 1.0),
      (0.0, 0.5, 0.1),
      (0.5, 0.0, 0.1),
    ]) {
      final reason = '$from to $to in $seconds s';
      final motion = ProgressMotion(
        progress: 0.9,
        clock: ManualMotionClock(start: 5),
      )..run(5, from, to, seconds);
      const steps = 40;
      var before = -1.0;
      for (var i = 0; i <= steps; i++) {
        final share = i / steps;
        final (fraction, opacity) = _at(motion, 5 + seconds * share);
        expect(
          fraction,
          closeTo(from + (to - from) * share, 1e-9),
          reason: reason,
        );
        if (from > 0 && to > 0) expect(opacity, 1, reason: reason);
        // It fades in from an empty bar and out into one, never back.
        final seen = from > 0 ? 1 - opacity : opacity;
        expect(seen, greaterThanOrEqualTo(before - 1e-9), reason: reason);
        before = seen;
      }
      // The fade out ends with the run, the fade in after 0.2 s at most.
      final (_, atEnd) = _at(motion, 5 + seconds);
      expect(atEnd, to > 0 ? 1 : 0, reason: reason);
      if (seconds > ProgressMotion.fadeDuration) {
        final whole = ProgressMotion(
          progress: 0,
          clock: ManualMotionClock(start: 5),
        )..run(5, from, to, seconds);
        final (_, early) = _at(whole, 5 + ProgressMotion.fadeDuration);
        expect(early, 1, reason: reason);
      }
    }
  });

  test('a run of no time stands at its end at once', () {
    for (final (from, to) in [(0.0, 1.0), (1.0, 0.0), (0.2, 0.6)]) {
      final motion = ProgressMotion(progress: 0, clock: ManualMotionClock())
        ..run(0, from, to, 0);
      expect(_at(motion, 0), (to, to > 0 ? 1.0 : 0.0));
      expect(motion.isSettled, isTrue);
    }
  });

  test('a progress set takes a second for the whole bar, fading as it leaves '
      '0 and comes to it; one set without animation is there', () {
    final clock = ManualMotionClock();
    final motion = ProgressMotion(progress: 0, clock: clock)
      ..set(0.5, animated: true);
    expect(_at(motion, 0.25), (0.25, 0.5));
    clock.advanceTo(1);
    expect(_at(motion, 1), (0.5, 1.0));
    motion.set(0.8, animated: true);
    final (halfway, seen) = _at(motion, 1.15);
    expect(halfway, closeTo(0.65, 1e-9));
    expect(seen, 1);
    clock.advanceTo(2);
    motion.set(0, animated: false);
    expect(_at(motion, 2), (0.0, 0.0));
    motion.set(0.3, animated: false);
    expect(_at(motion, 2), (0.3, 1.0));
  });

  test('a progress set without animation to where it is going stops the way '
      'there', () {
    for (final (from, to, run) in [
      (0.0, 0.5, false),
      (0.8, 0.0, false),
      (0.2, 0.9, true),
    ]) {
      final clock = ManualMotionClock();
      final motion = ProgressMotion(progress: from, clock: clock);
      if (run) {
        motion.run(0, from, to, 4);
      } else {
        motion.set(to, animated: true);
      }
      clock.advanceTo(0.1);
      motion.set(to, animated: false);
      expect(_at(motion, 0.1), (to, to > 0 ? 1.0 : 0.0));
      expect(motion.isSettled, isTrue);
    }
  });

  test('a progress set during a run leaves the run where it stands and takes '
      'its own time from there', () {
    for (final (to, seconds) in [(0.2, 0.3), (0.9, 0.4), (1.0, 0.5)]) {
      final clock = ManualMotionClock();
      final motion = ProgressMotion(progress: 0, clock: clock)
        ..run(0, 0, 1, 60);
      clock.advanceTo(30);
      motion.set(to, animated: true);
      final (halfway, seen) = _at(motion, 30 + seconds / 2);
      expect(halfway, closeTo((0.5 + to) / 2, 1e-9));
      expect(seen, 1);
      final (fraction, _) = _at(motion, 30 + seconds);
      expect(fraction, closeTo(to, 1e-9));
      expect(motion.isSettled, isTrue);
    }
  });
}
