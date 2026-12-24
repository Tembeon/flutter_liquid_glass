import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

double _rests(Simulation glide) {
  var t = 0.0;
  while (!glide.isDone(t)) {
    t += 1 / 1000;
    expect(t, lessThan(10), reason: 'a glide ends');
  }
  return t;
}

void main() {
  for (final (name, deceleration) in [
    ('normal', ScrollDeceleration.normal),
    ('fast', ScrollDeceleration.fast),
  ]) {
    test('a $name glide to where the throw lands by itself is that throw', () {
      const double from = 40;
      const double velocity = 1200;
      final to = deceleration.landingOffset(from, velocity);
      final glide = deceleration.glide().simulate(from, to, velocity);
      var step = const ScrollStep(
        offset: from,
        velocity: velocity,
        settled: false,
      );
      var t = 0.0;
      while (!step.settled) {
        // Small steps: the free scroll's own law sums its frames.
        step = deceleration.step(
          offset: step.offset,
          velocity: step.velocity,
          dt: 1 / 1000,
          min: -1000000,
          max: 1000000,
        );
        t += 1 / 1000;
        expect(glide.x(t), closeTo(step.offset, 1), reason: 'at $t');
      }
      expect(_rests(glide), closeTo(t, 0.02));
    });
  }

  test('any glide starts where the throw is at the speed it has, ends on its '
      'stop without a step, and reads the speed it moves at', () {
    final random = math.Random(7);
    for (var i = 0; i < 400; i++) {
      final from = random.nextDouble() * 1000 - 500;
      final to = from + (random.nextDouble() * 1200 - 600);
      final velocity = random.nextDouble() * 6000 - 3000;
      final glide =
          (i.isEven ? ScrollDeceleration.normal : ScrollDeceleration.fast)
              .glide()
              .simulate(from, to, velocity);
      final reason = 'from $from to $to at $velocity';
      expect(glide.x(0), closeTo(from, 1e-6), reason: reason);
      expect(glide.dx(0), closeTo(velocity, 1e-6), reason: reason);
      final rests = _rests(glide);
      expect(
        glide.x(rests),
        closeTo(to, ScrollDeceleration.edgeSnapDistance),
        reason: reason,
      );
      expect(
        glide.dx(rests).abs(),
        lessThan(1.5 * ScrollDeceleration.stopSpeed),
        reason: reason,
      );
      expect(rests, lessThan(3.7), reason: reason);
      for (var t = 0.01; t < rests; t += rests / 7) {
        final slope = (glide.x(t + 1e-5) - glide.x(t - 1e-5)) / 2e-5;
        expect(glide.dx(t), closeTo(slope, 0.05), reason: reason);
      }
    }
  });

  test('a glide passes its stop only when the stop is much nearer than the '
      'throw goes, as at the end of a row', () {
    double farthest(double to, double velocity) {
      final glide = ScrollDeceleration.normal.glide().simulate(0, to, velocity);
      final rests = _rests(glide);
      return [
        for (var i = 0; i <= 200; i++) glide.x(rests * i / 200),
      ].reduce(math.max);
    }

    for (final to in [150.0, 300.0, 494.0, 700.0, 1200.0]) {
      // _rests answers up to a millisecond late, at 10 points a second.
      expect(farthest(to, 1000), lessThanOrEqualTo(to + 0.01));
    }
    expect(farthest(20, 1000), greaterThan(25));
  });

  test('pointsPerUnit glides a value in stops as it glides in points', () {
    final points = ScrollDeceleration.normal.glide().simulate(0, 300, 900);
    final stops = ScrollDeceleration.normal
        .glide(pointsPerUnit: 50)
        .simulate(0, 6, 18);
    for (var t = 0.0; t < 1.5; t += 0.1) {
      expect(stops.x(t) * 50, closeTo(points.x(t), 1e-6));
      expect(stops.isDone(t), points.isDone(t));
    }
  });

  test('a value caught in its glide and sent to another stop goes on at its '
      'speed', () {
    final clock = ManualMotionClock();
    final value = MotionValue<double>(0, clock: clock)
      ..addListener(() {})
      ..velocity = 1000;
    withAnimation(ScrollDeceleration.normal.glide(), () => value.target = 500);
    clock.advanceTo(0.3);
    final (at, speed) = (value.value, value.velocity);
    expect(speed, inInclusiveRange(400, 700));
    withAnimation(ScrollDeceleration.normal.glide(), () => value.target = 100);
    expect(value.value, closeTo(at, 1e-6));
    expect(value.velocity, closeTo(speed, 1e-6));
    clock.advanceTo(0.4);
    // A finger that lands stops it.
    value.target = value.value;
    final caught = value.value;
    clock.advanceTo(1);
    expect(value.value, caught);
    withAnimation(ScrollDeceleration.normal.glide(), () => value.target = 100);
    clock.advanceTo(4);
    expect(value.value, 100);
    expect(value.velocity, 0);
  });

  test('two glides of the same values are equal, and Reduce Motion takes the '
      'one it is given', () {
    expect(
      ScrollDeceleration.normal.glide(),
      ScrollDeceleration.normal.glide(),
    );
    expect(
      ScrollDeceleration.normal.glide(),
      isNot(ScrollDeceleration.normal.glide(pointsPerUnit: 2)),
    );
    const calm = Spring(duration: 0.3);
    final glide = ScrollDeceleration.normal.glide(reduced: calm);
    expect(glide.resolve(reduceMotion: true), calm);
    expect(glide.resolve(reduceMotion: false), glide);
  });
}
