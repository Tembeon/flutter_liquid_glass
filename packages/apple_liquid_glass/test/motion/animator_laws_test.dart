import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:flutter/animation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';

const _animations = <String, MotionAnimation>{
  'a linear run': TimingCurve.linear(duration: 0.5),
  'an eased run': TimingCurve(
    duration: 0.4,
    curve: Curves.easeInOutCubic,
  ),
  'a bouncing spring': Spring(duration: 0.4, bounce: 0.4),
};

// Whatever an app asks a MotionAnimator for, in whatever order, its values
// move from where they are and end exactly where they were sent.
void main() {
  for (final MapEntry(key: name, value: animation) in _animations.entries) {
    for (final scrubsLinearly in [true, false]) {
      test('$name never jumps, whatever it is asked and when, '
          'scrubbing ${scrubsLinearly ? 'linearly' : 'its curve'}', () {
        for (var seed = 0; seed < 40; seed++) {
          _roam(animation, seed, scrubsLinearly: scrubsLinearly);
        }
      });
    }
  }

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

// Forty commands at random times, over an app's end no double sums to.
void _roam(
  MotionAnimation animation,
  int seed, {
  required bool scrubsLinearly,
}) {
  final random = math.Random(seed);
  final clock = ManualMotionClock();
  final values = [
    MotionValue<double>(0.1, clock: clock),
    MotionValue<double>(-3.3, clock: clock),
  ];
  final starts = [for (final value in values) value.value];
  const ends = [0.7, 11.9];
  final animator = MotionAnimator(
    animation: animation,
    clock: clock,
    scrubsLinearly: scrubsLinearly,
    pausesOnCompletion: true,
  );
  for (final (i, value) in values.indexed) {
    animator.addAnimation<double>(value, ends[i], delayFactor: i * 0.4);
  }
  addTearDown(animator.dispose);
  animator.start();
  final log = <String>['start'];
  for (var k = 0; k < 40; k++) {
    clock.advanceTo(clock.now + random.nextDouble() * 0.12);
    final before = [for (final value in values) value.value];
    final fraction = animator.fractionComplete;
    switch (random.nextInt(5)) {
      case 0:
        log.add('pause');
        animator.pause();
      case 1:
        log.add('start');
        animator.start();
      case 2:
        log.add('reverse');
        animator.isReversed = !animator.isReversed;
      case 3:
        final factor = 0.3 + random.nextDouble();
        log.add('continueWith $factor');
        animator.continueWith(durationFactor: factor);
      case 4:
        log.add('scrub to where it is');
        animator.scrub(fraction);
    }
    final reason = 'seed $seed: ${log.join(', ')}';
    for (final (i, value) in values.indexed) {
      expect(value.value, closeTo(before[i], 1e-9), reason: reason);
    }
    expect(animator.fractionComplete, closeTo(fraction, 1e-9), reason: reason);
  }
  animator.start();
  clock.advanceTo(clock.now + 60);
  final reached = animator.isReversed ? starts : ends;
  expect([for (final value in values) value.value], reached);
  expect(animator.isRunning, isFalse);
  expect(animator.fractionComplete, animator.isReversed ? 0 : 1);
}
