import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/src/motion_laws/slider_motion.dart';
import 'package:flutter_test/flutter_test.dart';

// A slider 300 wide whose thumb a finger takes at its center and moves to
// [to], a share of the width away from where it started.
double _dragged(SliderMotion motion, double from, double to) {
  final x = motion.thumbCenter;
  motion.pointerDown(0, x);
  motion.pointerMove(0.016, x + 20);
  motion.pointerMove(0.032, x + 10 + (to - from) * motion.width);
  return motion.value;
}

void main() {
  SliderMotion slider({double value = 0.3}) => SliderMotion(
    width: 300,
    value: value,
    ticks: 5,
    clock: ManualMotionClock(frameRate: 60),
  );

  test('with snapsToTicks off the value tracks the finger and a tick '
      'takes it only within 0.05 of the track', () {
    final free = slider()..snapsToTicks = false;
    expect(_dragged(free, 0.25, 0.38), moreOrLessEquals(0.38, epsilon: 1e-9));
    final caught = slider()..snapsToTicks = false;
    expect(_dragged(caught, 0.25, 0.46), 0.5);
    final snapping = slider();
    expect(_dragged(snapping, 0.25, 0.38), 0.5);
  });

  test('a tick that only catches holds the thumb on its detent curve: no '
      'jump into its zone or out of it, at any speed of the finger', () {
    final free = slider(value: 0.25)..snapsToTicks = false;
    final x = free.thumbCenter;
    free
      ..pointerDown(0, x)
      ..pointerMove(0.016, x + SliderMotion.panSlop);
    double at(double place) {
      free.pointerMove(
        0.1,
        x + SliderMotion.panSlop + (place - 0.25) * free.width,
      );
      return free.position;
    }

    for (final (place, shown, value) in const [
      (0.38, 0.38, 0.38),
      (0.4499, 0.4499, 0.4499),
      // The stop at 0.5 plus 0.05 of the fifth power of the share of the
      // zone the finger is in.
      (0.451, 0.5 - 0.05 * 0.903921, 0.5),
      (0.475, 0.5 - 0.05 / 32, 0.5),
      (0.5, 0.5, 0.5),
      (0.54, 0.5 + 0.05 * 0.32768, 0.5),
      (0.5501, 0.5501, 0.5501),
      (0.96, 1 - 0.05 * 0.32768, 1.0),
      (0.02, 0.05 * 0.01024, 0.0),
    ]) {
      expect(at(place), closeTo(shown, 1e-6), reason: '$place');
      expect(free.value, closeTo(value, 1e-9), reason: '$place');
    }
    var last = at(0);
    for (var i = 1; i <= 1000; i++) {
      final shown = at(i / 1000);
      expect(shown - last, inInclusiveRange(-1e-9, 0.0051), reason: '$i');
      last = shown;
    }
  });

  test('a release among ticks that only catch springs on from where the '
      'finger left the thumb, without a jump, onto a stop in its zone', () {
    for (final (place, speed, cancel, rest) in [
      (0.47, 0.0, false, 0.5),
      (0.47, 0.0, true, 0.5),
      (0.53, 200.0, false, 0.53 + 0.099 * 200 / 300),
      (0.38, 0.0, false, 0.38),
      (0.38, 260.0, false, 0.5),
      (0.44, 0.0, true, 0.44),
    ]) {
      final reason = '$place $speed $cancel';
      final events = <SliderEvent>[];
      final motion = SliderMotion(
        width: 300,
        value: 0.25,
        ticks: 5,
        snapsToTicks: false,
        onEvent: events.add,
        clock: ManualMotionClock(frameRate: 120),
      )..advance(0);
      final x = motion.thumbCenter;
      final end = x + SliderMotion.panSlop + (place - 0.25) * 300;
      motion
        ..pointerDown(0, x)
        ..pointerMove(0.1, x + SliderMotion.panSlop);
      for (var i = 4; i >= 0; i--) {
        motion.pointerMove(0.5 - i / 100, end - speed * i / 100);
      }
      var shown = motion.position;
      if (cancel) {
        motion.pointerCancel(0.5);
      } else {
        motion.pointerUp(0.5, end);
      }
      expect(motion.position, closeTo(shown, 1e-9), reason: reason);
      for (var i = 1; i <= 240; i++) {
        motion.advance(0.5 + i / 120);
        expect((motion.position - shown).abs(), lessThan(0.03), reason: reason);
        shown = motion.position;
      }
      expect(shown, closeTo(rest, 2e-3), reason: reason);
      expect(motion.value, closeTo(shown, 1e-9), reason: reason);
      expect(
        events.whereType<SliderChanged>().last.value,
        motion.value,
        reason: reason,
      );
      expect(
        [
          for (final event in events.whereType<SliderChangeEnded>())
            event.value,
        ],
        [motion.value],
        reason: reason,
      );
    }
  });

  test('a drag takes the thumb where it stands in the zone of a tick, set '
      'there or on its way to a value set from outside, without a jump', () {
    for (final moving in [false, true]) {
      final free = slider(value: 0.25)..snapsToTicks = false;
      var t = 0.0;
      free.setValue(t, moving ? 0.7 : 0.47, animated: moving);
      while (free.position < 0.47) {
        free.advance(t += 0.001);
      }
      final shown = free.position;
      var x = free.thumbCenter;
      free
        ..pointerDown(t, x)
        ..pointerMove(t += 0.016, x += SliderMotion.panSlop);
      expect(free.position, closeTo(shown, 1e-6));
      free.pointerMove(t += 0.016, x += 0.1);
      expect(free.value, 0.5);
      expect(free.position, closeTo(shown, 0.002));
      final dragged = free.position;
      free.pointerUp(t += 0.1, x);
      expect(free.position, closeTo(dragged, 0.002));
    }
  });

  test('a flick of a single move leaves the thumb of a stepped slider on its '
      'track', () {
    final stepped = slider(value: 0.75);
    final x = stepped.thumbCenter;
    stepped
      ..pointerDown(0, x)
      ..pointerMove(0.004, x + 17)
      ..pointerUp(0.008, x + 17);
    for (var t = 0.008; t < 1; t += 0.004) {
      stepped.advance(t);
      expect(stepped.position, inInclusiveRange(0, 1));
    }
  });

  test('a drag another gesture took leaves the thumb on its value, caught '
      'between two stops or set beside a tick', () {
    final stepped = slider(value: 0.25)..advance(0);
    final x = stepped.thumbCenter;
    stepped
      ..pointerDown(0, x)
      ..pointerMove(0.1, x + SliderMotion.panSlop)
      ..pointerMove(0.2, x + SliderMotion.panSlop + 0.12 * 300)
      ..pointerUp(0.3, x + SliderMotion.panSlop + 0.12 * 300);
    stepped.advance(0.32);
    expect(stepped.position, isNot(closeTo(0.25, 1e-3)));
    final caught = stepped.thumbCenter;
    stepped
      ..pointerDown(0.32, caught)
      ..pointerMove(0.33, caught + SliderMotion.panSlop)
      ..pointerMove(0.34, caught + SliderMotion.panSlop + 30)
      ..pointerCancel(0.35, revert: true);
    stepped.advance(3);
    expect(stepped.position, closeTo(stepped.value, 1e-9));

    final free = slider(value: 0.52)..snapsToTicks = false;
    free
      ..setValue(0, 0.52)
      ..advance(0)
      ..pointerDown(0, free.thumbCenter)
      ..pointerMove(0.1, free.thumbCenter + SliderMotion.panSlop)
      ..pointerMove(0.2, free.thumbCenter + 100)
      ..pointerCancel(0.3, revert: true);
    expect(free.value, 0.52);
    expect(free.position, 0.52);
  });

  test('enabled bounds stop a drag short of the track ends', () {
    final bounded = slider()
      ..snapsToTicks = false
      ..enabledMin = 0.2
      ..enabledMax = 0.6;
    expect(_dragged(bounded, 0.25, 0.9), moreOrLessEquals(0.6));
    final low = slider()
      ..snapsToTicks = false
      ..enabledMin = 0.15
      ..enabledMax = 0.6;
    expect(_dragged(low, 0.25, 0.05), moreOrLessEquals(0.15));
  });

  test('a slider made stepped shows its dragged value at the nearest stop, '
      'without a flex of the lens', () {
    final motion = SliderMotion(
      width: 300,
      value: 0.2,
      clock: ManualMotionClock(frameRate: 120),
    );
    motion.advance(0);
    final x = motion.thumbCenter;
    motion.pointerDown(0.1, x);
    motion.pointerMove(0.2, x + SliderMotion.panSlop);
    // Two still moves: the pan's speed is its newest two moves.
    for (final t in const [0.3, 0.35, 0.4]) {
      motion.pointerMove(t, x + SliderMotion.panSlop + 0.5 * 300);
    }
    motion.pointerUp(0.4, x + SliderMotion.panSlop + 0.5 * 300);
    for (var i = 1; i <= 120; i++) {
      motion.advance(0.4 + i / 120);
    }
    expect(motion.value, closeTo(0.7, 1e-9));
    motion.ticks = 5;
    motion.advance(1.5);
    expect(motion.position, closeTo(0.75, 1e-9));
    expect(motion.thumbCenter, closeTo(18.5 + 0.75 * motion.travel, 1e-9));
    for (var i = 1; i <= 40; i++) {
      motion.advance(1.5 + i / 120);
      expect(motion.lens.scaleX(motion.now), closeTo(1, 1e-10));
    }
  });

  test('a slider told to snap to its ticks shows the nearest stop at once', () {
    final motion = slider()..snapsToTicks = false;
    motion.setValue(0, 0.3);
    expect(motion.position, closeTo(0.3, 1e-9));
    motion.snapsToTicks = true;
    expect(motion.position, 0.25);
  });
}
