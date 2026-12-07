import 'package:apple_liquid_glass/kinesis/testing.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('spring-loading enforces 4-sample warmup, 0.8 s dwell, 0.4 s blink', () {
    final clock = ManualMotionClock();
    var activated = 0;
    final motion = SpringLoadingMotion(
      clock: clock,
      onActivate: () => activated += 1,
    );

    // First 3 samples stay inactive (warmup < 4).
    for (var i = 0; i < 3; i++) {
      final t = i * 0.016;
      clock.advanceTo(t);
      motion.sample(t, const Offset(100, 100));
      expect(motion.state, GlassSpringLoadingState.inactive);
    }

    // 4th sample below 20 pt/s enters possible.
    clock.advanceTo(0.048);
    motion.sample(0.048, const Offset(100, 100));
    expect(motion.state, GlassSpringLoadingState.possible);
    expect(motion.overlayOpacityAt(0.048), closeTo(0.2, 1e-6));

    // After 0.8 s enters activating and blinks twice (0.1 s half-period).
    const activateAt = 0.048 + SpringLoadingMotion.possibleDuration;
    clock.advanceTo(activateAt);
    motion.advance(activateAt);
    expect(motion.state, GlassSpringLoadingState.activating);
    expect(motion.overlayOpacityAt(activateAt), closeTo(0.2, 1e-6));
    expect(motion.overlayOpacityAt(activateAt + 0.1), closeTo(0.0, 1e-6));
    expect(motion.overlayOpacityAt(activateAt + 0.2), closeTo(0.2, 1e-6));
    expect(motion.overlayOpacityAt(activateAt + 0.3), closeTo(0.0, 1e-6));

    // After +0.4 s (total 1.2 s) fires onActivate once.
    const doneAt = activateAt + SpringLoadingMotion.activatingDuration;
    clock.advanceTo(doneAt);
    motion.advance(doneAt);
    expect(motion.state, GlassSpringLoadingState.activated);
    expect(activated, 1);
    expect(motion.overlayOpacityAt(doneAt), 0);
  });

  test(
    'drag lift motion uses symmetric mass 1 / stiffness 195 / damping 19.75',
    () {
      final clock = ManualMotionClock();
      final lift = DragLiftMotion(clock: clock);
      expect(lift.progress, 0);

      lift.lift(0);
      clock.advanceTo(0.2);
      lift.advance(0.2);
      expect(lift.progress, greaterThan(0.7));

      lift.cancel(0.2);
      clock.advanceTo(1.0);
      lift.advance(1.0);
      expect(lift.progress, closeTo(0, 0.01));
    },
  );
}
