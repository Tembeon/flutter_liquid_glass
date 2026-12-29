import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Matcher near(double value) => moreOrLessEquals(value, epsilon: 1e-9);

  // How far each frame goes along with a layout that takes [steps].
  List<double> goes(List<double> steps, {int fps = 60}) {
    var carry = const LayoutCarry();
    return [
      for (final (i, step) in steps.indexed)
        () {
          final along = carry.along(step, i / fps);
          carry = carry.went(along, i / fps);
          return along;
        }(),
    ];
  }

  test('goes along from the second step on, as fast as it picks speed up', () {
    expect(goes([3, 3, 3]), [0, near(3), near(3)]);
    expect(goes(List.filled(6, 90)), [
      0,
      near(400 / 60),
      near(800 / 60),
      near(1600 / 60),
      near(3200 / 60),
      near(90),
    ]);
  });

  test('speeds up as much in a time at 120 Hz, and in a dropped frame', () {
    // It sets off half a frame earlier there.
    final slow = goes(List.filled(5, 1000));
    final fast = goes(List.filled(9, 1000), fps: 120);
    for (var frame = 1; frame < 5; frame++) {
      expect(fast[2 * frame] * 2, near(slow[frame] * math.sqrt2));
    }
    final carry = const LayoutCarry().went(0, 0).went(10, 1 / 60);
    expect(carry.along(1000, 3 / 60), near(2400 * 2 / 60));
  });

  test('a step after a rest is a first one again', () {
    final carry = const LayoutCarry().went(0, 1).went(20, 1 + 1 / 60);
    expect(carry.along(20, 1 + 2 / 60), 20);
    expect(carry.along(20, 1.2), 0);
  });

  test('the steps of one frame go as far together as one step would', () {
    const frame = 1 / 60;
    final whole = const LayoutCarry().went(0, 0);
    final first = whole.went(whole.along(5, frame), frame);
    expect(first.along(90, frame), near(400 / 60 - 5));

    final both = first.went(first.along(90, frame), frame);
    expect(both.along(90, frame), near(0));
    expect(both.speed, near(400));
    expect(both.along(90, 2 * frame), near(800 / 60));

    expect(both.went(-400 / 60, frame).along(5, frame), 5);
    expect(both.past(frame).along(90, 2 * frame), near(400 / 60));
  });

  test('a change with an animation takes a frame, and no speed', () {
    final carry = const LayoutCarry().went(0, 1).went(20, 1 + 1 / 60);
    expect(carry.past(1 + 2 / 60).along(30, 1 + 3 / 60), 30);
    expect(carry.past(5), const LayoutCarry(at: 5));
  });

  test('says what it holds', () {
    expect(
      const LayoutCarry(at: 1, speed: 400).toString(),
      'LayoutCarry(at: 1.0, speed: 400.0)',
    );
    expect(
      const LayoutCarry(at: 1, speed: 400).hashCode,
      const LayoutCarry(at: 1, speed: 400).hashCode,
    );
  });
}
