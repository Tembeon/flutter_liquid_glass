import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Spring', () {
    test('maps duration and bounce to response and damping ratio', () {
      const spring = Spring(duration: 0.4, bounce: 0.25);
      expect(spring.response, 0.4);
      expect(spring.dampingRatio, 0.75);
      expect(spring.bounce, 0.25);
      expect(spring.duration, 0.4);
    });

    test('a damping spring settles in the duration it was made for, at '
        'or above critical damping and below it', () {
      for (final ratio in [0.3, 0.7, 1.0, 1.4]) {
        final spring = Spring.settling(duration: 0.6, dampingRatio: ratio);
        expect(spring.settlingDuration, closeTo(0.6, 1e-9), reason: '$ratio');
      }
    });

    test('a damping spring is the one UIKit solves, below critical damping '
        'too', () {
      for (final (ratio, stiffness, damping) in [
        (5.0, 341.02372, 36.933655),
        (1.5, 341.02372, 36.933655),
        (1.0, 341.02372, 36.933655),
        (0.999, 401.94903, 40.057236),
        (0.99, 320.10073, 35.424891),
        (0.95, 285.10596, 32.081654),
        (0.9, 287.69892, 30.531041),
        (0.85, 302.04015, 29.544814),
        (0.8, 323.58949, 28.781749),
        (0.7, 387.27458, 27.55101),
        (0.5, 646.87801, 25.433797),
        (0.2, 2828.8871, 21.274913),
        (0.1, 8501.5605, 18.440781),
        (0.05, 24501.949, 15.653098),
        (0.01, 212085.14, 9.2105404),
        (0.003, 536426.15, 4.3944672),
      ]) {
        final spring = Spring.settling(duration: 0.5, dampingRatio: ratio);
        expect(
          spring.stiffness,
          closeTo(stiffness, stiffness * 1e-7),
          reason: 'stiffness at $ratio',
        );
        expect(
          spring.damping,
          closeTo(damping, damping * 1e-7),
          reason: 'damping at $ratio',
        );
      }
    });

    test('a damping spring above critical damping is critically damped, and '
        'stands at its target as its duration ends', () {
      final critical = Spring.settling(duration: 0.5, dampingRatio: 1);
      for (final ratio in [1.4, 5.0, 600.0]) {
        final spring = Spring.settling(duration: 0.5, dampingRatio: ratio);
        expect(spring, critical, reason: '$ratio');
        final value = MotionValue<double>(0)..retarget(0, 1, spring: spring);
        expect(value.valueAt(0.5), closeTo(1, 0.0011), reason: '$ratio');
      }
    });

    test('a damping spring with next to no damping is stiffer the less it '
        'has', () {
      var last = 0.0;
      for (final ratio in [0.2, 0.05, 0.01, 0.003, 0.001, 1e-4]) {
        final spring = Spring.settling(duration: 0.5, dampingRatio: ratio);
        expect(spring.stiffness.isFinite, isTrue, reason: '$ratio');
        expect(spring.stiffness, greaterThan(last), reason: '$ratio');
        last = spring.stiffness;
      }
    });

    test("a spring below critical damping settles when UIKit's does", () {
      for (final (spring, seconds) in const [
        (Spring.bouncy, 0.863),
        (Spring(duration: 1, bounce: 0.15), 1.4733),
        (Spring(duration: 0.4, bounce: 0.2), 0.6171),
        (Spring.mass(stiffness: 300, damping: 20), 0.7443),
        (Spring.mass(stiffness: 387.2746, damping: 27.551), 0.551),
        (Spring.mass(stiffness: 646.878, damping: 25.4338), 0.579),
        (Spring.mass(stiffness: 2828.8872, damping: 21.2749), 0.6668),
      ]) {
        expect(
          spring.settlingDuration,
          closeTo(seconds, 1e-4),
          reason: '$spring',
        );
      }
    });

    test('a spring above critical damping settles within a thousandth of '
        'its target', () {
      for (final bounce in [-0.1, -0.3, -0.5, -0.9]) {
        final spring = Spring(bounce: bounce);
        final value = MotionValue<double>(0)..retarget(0, 1, spring: spring);
        final at = spring.settlingDuration;
        expect(1 - value.valueAt(at), closeTo(0.001, 1e-4), reason: '$bounce');
      }
    });

    test('the keyboard spring stands at its target when it settles, half a '
        'second on', () {
      expect(Spring.keyboard.settlingDuration, closeTo(0.5058, 1e-4));
      expect(Spring.keyboard.dampingRatio, closeTo(1, 1e-9));
      final value = MotionValue<double>(0)
        ..retarget(0, 1, spring: Spring.keyboard);
      expect(value.valueAt(0.1), closeTo(0.54, 0.01));
      expect(value.valueAt(0.5058), closeTo(1, 0.0011));
    });

    test('a damping spring keeps the time it settles in through copyWith and '
        'lerp', () {
      final spring = Spring.settling(duration: 0.5, dampingRatio: 0.7);
      final copy = spring.copyWith(impulse: 0.01);
      expect(copy.stiffness, spring.stiffness);
      expect(copy.settlingDuration, 0.5);
      expect(spring.copyWith(), spring);
      expect(spring.copyWith().hashCode, spring.hashCode);
      expect(
        spring,
        isNot(Spring.response(spring.response, dampingRatio: 0.7)),
        reason: 'the same motion that lasts another time',
      );
      final slower = Spring.settling(duration: 0.9, dampingRatio: 0.7);
      expect(
        Spring.lerp(spring, slower, 0.5)!.settlingDuration,
        moreOrLessEquals(0.7),
      );
      expect(
        Spring.lerp(spring, Spring.smooth, 0.5)!.settlingDuration,
        moreOrLessEquals((0.5 + Spring.smooth.settlingDuration) / 2),
      );
    });

    test('a negative bounce is overdamped as 1 / (1 + bounce)', () {
      const spring = Spring(bounce: -0.5);
      expect(spring.dampingRatio, 2);
      expect(const Spring.response(0.5, dampingRatio: 2).bounce, -0.5);
    });

    test('response and damping ratio map back to duration and bounce', () {
      const spring = Spring.response(0.35, dampingRatio: 0.8);
      expect(spring.duration, 0.35);
      expect(spring.bounce, moreOrLessEquals(0.2));
    });

    test('equal physics in either form are equal springs', () {
      const swiftUI = Spring(duration: 0.4, bounce: 0.25);
      const uiKit = Spring.response(0.4, dampingRatio: 0.75);
      expect(swiftUI, uiKit);
      expect(swiftUI.hashCode, uiKit.hashCode);
    });

    test('presets are SwiftUI springs', () {
      expect(Spring.smooth.response, 0.5);
      expect(Spring.smooth.dampingRatio, 1);
      expect(Spring.snappy.dampingRatio, moreOrLessEquals(0.85));
      expect(Spring.bouncy.dampingRatio, moreOrLessEquals(0.7));
      expect(Spring.interactive.response, 0.15);
      expect(Spring.interactive.dampingRatio, moreOrLessEquals(0.85));
    });

    test('stiffness and damping follow UIKit for a unit mass', () {
      const spring = Spring.response(0.3, dampingRatio: 0.99);
      const omega = 2 * math.pi / 0.3;
      expect(spring.stiffness, omega * omega);
      expect(spring.damping, 2 * 0.99 * omega);
      final description = spring.description;
      expect(description.mass, 1);
      expect(description.stiffness, spring.stiffness);
      expect(description.damping, spring.damping);
    });

    test('a ratio within 1e-9 of 1 is described as exactly critical', () {
      const spring = Spring.response(0.4, dampingRatio: 1 + 1e-12);
      const omega = 2 * math.pi / 0.4;
      expect(spring.description.damping, 2 * omega);
      final simulation = SpringSimulation(spring.description, 0, 1, 0);
      expect(simulation.x(10), moreOrLessEquals(1, epsilon: 1e-12));
    });

    test('a spring that takes no time puts the value at its target', () {
      for (final spring in const [
        Spring(duration: 0),
        Spring(duration: 0, bounce: 0.3),
        Spring.response(0, dampingRatio: 0.8),
      ]) {
        final value = MotionValue<double>(0)..retarget(0, 1, spring: spring);
        expect(value.valueAt(0.1), 1);
        expect(value.velocityAt(0.1), 0);
        expect(value.restsAt(0.1), isTrue);
      }
    });

    test('a bounce or a damping that no spring has is an error', () {
      for (final bounce in [-1.0, 1.1, double.nan]) {
        expect(() => Spring(bounce: bounce), throwsAssertionError);
      }
      for (final ratio in [-0.1, double.nan]) {
        expect(
          () => Spring.response(0.5, dampingRatio: ratio),
          throwsAssertionError,
        );
      }
    });

    test('resolves its Reduce Motion alternative and its tracking spring', () {
      const reduced = Spring.response(0.3);
      const tracking = Spring.response(0.15, dampingRatio: 0.86);
      const spring = Spring(tracking: tracking, reduced: reduced);
      expect(spring.resolve(reduceMotion: true), reduced);
      expect(spring.resolve(reduceMotion: false), spring);
      expect(spring.trackingSpring, tracking);
      expect(Spring.smooth.trackingSpring, Spring.smooth);
      expect(Spring.smooth.resolve(reduceMotion: true), Spring.smooth);
    });

    test('lerp interpolates response, damping ratio and impulse', () {
      final mid = Spring.lerp(
        const Spring.response(0.2, dampingRatio: 0.6, impulse: 0.02),
        const Spring.response(0.4),
        0.5,
      )!;
      expect(mid.response, moreOrLessEquals(0.3));
      expect(mid.dampingRatio, moreOrLessEquals(0.8));
      expect(mid.impulse, moreOrLessEquals(0.01));
    });

    test('lerp gives back equal ends and the ends at 0 and 1, and jumps at '
        'the middle from a null end', () {
      final keyboard = Spring.keyboard.copyWith(impulse: 0);
      expect(keyboard, isNot(same(Spring.keyboard)));
      expect(
        Spring.lerp(Spring.keyboard, keyboard, 0.3),
        same(Spring.keyboard),
      );
      expect(Spring.lerp(Spring.keyboard, Spring.smooth, 0), Spring.keyboard);
      expect(Spring.lerp(Spring.keyboard, Spring.smooth, 1), Spring.smooth);
      expect(Spring.lerp(null, Spring.smooth, 0.49), isNull);
      expect(Spring.lerp(null, Spring.smooth, 0.5), Spring.smooth);
      expect(Spring.lerp(null, null, 0.5), isNull);
    });

    test('lerp past its ends stops at no damping, as on a curve that '
        'overshoots', () {
      const lively = Spring.response(0.5, dampingRatio: 0.1);
      expect(Spring.lerp(Spring.smooth, lively, 1.2)!.dampingRatio, 0);
      expect(Spring.lerp(lively, Spring.smooth, -0.2)!.dampingRatio, 0);
    });

    test('lerp carries the tracking springs, a missing one standing for its '
        'spring, and the Reduce Motion alternatives', () {
      const tracking = Spring.response(0.1);
      const reduced = Spring.response(0.6);
      const a = Spring.response(0.2, tracking: tracking, reduced: reduced);
      const b = Spring.response(0.4);
      final early = Spring.lerp(a, b, 0.25)!;
      expect(early.tracking!.response, moreOrLessEquals(0.175));
      expect(early.reduced!.response, moreOrLessEquals(0.6));
      final late = Spring.lerp(a, b, 0.75)!;
      expect(late.tracking!.response, moreOrLessEquals(0.325));
      expect(late.reduced, isNull);
      expect(Spring.lerp(b, const Spring.response(0.6), 0.5)!.tracking, isNull);
    });

    test('copyWith keeps the physics', () {
      const spring = Spring.response(0.3, dampingRatio: 0.9);
      final copy = spring.copyWith(impulse: 0.016);
      expect(copy.response, 0.3);
      expect(copy.dampingRatio, 0.9);
      expect(copy.impulse, 0.016);
      expect(Spring.immediate.copyWith(impulse: 1), Spring.immediate);
    });
  });
}
