import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';

// Whatever an app asks a MotionAnimator for, in whatever order, its values
// move from where they are and end exactly where they were sent.
void main() {
  test('a delayed start holds every value for the delay, then runs whole; a '
      'delay below zero is none', () {
    for (final (delay, held) in [(0.25, 0.25), (0.0, 0.0), (-1.0, 0.0)]) {
      final clock = ManualMotionClock();
      final x = MotionValue<double>(20, clock: clock);
      final animator = MotionAnimator(
        animation: const TimingCurve.linear(duration: 0.5),
        clock: clock,
      )..addAnimation<double>(x, 120);
      addTearDown(animator.dispose);
      animator.start(delay: delay);
      clock.advanceTo(held / 2);
      if (held > 0) expect(x.value, 20, reason: 'halfway through $delay');
      clock.advanceTo(held + 0.25);
      expect(x.value, closeTo(70, 1e-9), reason: 'halfway after $delay');
      expect(animator.isRunning, isTrue);
      clock.advanceTo(held + 0.5);
      expect(x.value, 120, reason: 'at the end after $delay');
      expect(animator.isRunning, isFalse);
    }
  });

  test('turned around where it paused at its end, it runs back in its own '
      'time, however the end was reached', () {
    final reaches = <String, void Function(MotionAnimator)>{
      'by continueWith with nothing left': (animator) => animator
        ..scrub(1)
        ..continueWith(),
      'by continueWith at once': (animator) => animator
        ..scrub(0.4)
        ..continueWith(durationFactor: 0),
      'by continueWith over its last tenth': (animator) => animator
        ..scrub(0.9)
        ..continueWith(),
    };
    for (final MapEntry(key: way, value: reach) in reaches.entries) {
      final clock = ManualMotionClock();
      final x = MotionValue<double>(0, clock: clock);
      final animator = MotionAnimator(
        animation: const TimingCurve.linear(duration: 0.5),
        clock: clock,
        pausesOnCompletion: true,
      )..addAnimation<double>(x, 100);
      addTearDown(animator.dispose);
      reach(animator);
      clock.advanceTo(1);
      expect(x.value, 100, reason: way);
      expect(animator.isRunning, isFalse, reason: way);
      animator
        ..isReversed = true
        ..start();
      expect(x.value, 100, reason: way);
      clock.advanceTo(1.25);
      expect(x.value, closeTo(50, 1e-9), reason: way);
      clock.advanceTo(1.5);
      expect(x.value, 0, reason: way);
    }
  });

  testWidgets('no frame is drawn while a delayed start waits', (tester) async {
    final x = MotionValue<double>(0);
    final animator = MotionAnimator(
      animation: const TimingCurve.linear(duration: 0.5),
    )..addAnimation<double>(x, 100);
    addTearDown(animator.dispose);
    animator.start(delay: 1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(SchedulerBinding.instance.hasScheduledFrame, isFalse);
    expect(x.value, 0);
    await tester.pump(const Duration(milliseconds: 950));
    await tester.pump(const Duration(milliseconds: 250));
    expect(x.value, inExclusiveRange(30, 80));
    expect(SchedulerBinding.instance.hasScheduledFrame, isTrue);
    await tester.pump(const Duration(milliseconds: 500));
    expect(x.value, 100);
  });

  test('a run of no time is over as it starts, and after its delay when it '
      'has one', () {
    final clock = ManualMotionClock();
    final x = MotionValue<double>(0, clock: clock);
    final ends = <MotionAnimatorPosition>[];
    final animator =
        MotionAnimator(
            animation: const TimingCurve.linear(duration: 0),
            clock: clock,
          )
          ..addAnimation<double>(x, 100)
          ..addCompletion(ends.add);
    addTearDown(animator.dispose);
    animator.start();
    expect(x.value, 100);
    expect(ends, [MotionAnimatorPosition.end]);

    x.snap(clock.now, 0);
    animator.start(delay: 0.5);
    clock.advanceTo(0.4);
    expect(x.value, 0);
    clock
      ..advanceTo(0.5)
      ..advanceTo(0.51);
    expect(x.value, 100);
    expect(ends, hasLength(2));
  });
}
