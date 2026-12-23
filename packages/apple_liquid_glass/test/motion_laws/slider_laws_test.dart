import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/src/motion_laws/slider_motion.dart';
import 'package:flutter_test/flutter_test.dart';

const double _width = 300;

typedef _Slider = ({
  SliderMotion motion,
  ManualMotionClock clock,
  List<SliderEvent> events,
});

_Slider _slider({int ticks = 0, bool snaps = true, double value = 0.3}) {
  final events = <SliderEvent>[];
  final clock = ManualMotionClock();
  final motion = SliderMotion(
    width: _width,
    value: value,
    ticks: ticks,
    snapsToTicks: snaps,
    onEvent: events.add,
    clock: clock,
  );
  return (motion: motion, clock: clock, events: events);
}

void _run(_Slider slider, double seconds) {
  for (final end = slider.clock.now + seconds; slider.clock.now < end;) {
    slider.clock.advanceTo(slider.clock.now + 1 / 120);
    slider.motion.advance(slider.clock.now);
  }
}

// What holds of a slider whatever fingers and code do to it, beside the
// recordings slider_test.dart replays.
void main() {
  for (final (name, ticks, snaps) in [
    ('a continuous slider', 0, true),
    ('a slider of five stops', 5, true),
    ('a slider whose ticks only catch the value', 5, false),
  ]) {
    test('$name comes to rest with its thumb on its value, in its bounds, '
        'and says so once a drag', () {
      for (var seed = 0; seed < 120; seed++) {
        final random = math.Random(seed);
        final slider = _slider(ticks: ticks, snaps: snaps);
        final (:motion, :clock, :events) = slider;
        if (seed.isOdd) {
          motion
            ..enabledMin = 0.25
            ..enabledMax = 0.75;
        }
        var drags = 0;
        for (var k = 0; k < 8; k++) {
          if (random.nextInt(4) == 0) {
            motion.setValue(
              clock.now,
              0.25 + random.nextDouble() / 2,
              animated: random.nextBool(),
            );
          } else {
            var x = motion.thumbCenter;
            motion.pointerDown(clock.now, x);
            final way = (random.nextDouble() - 0.5) * 60;
            for (var i = 0; i < 8; i++) {
              x += way;
              motion.pointerMove(clock.now, x);
              _run(slider, 1 / 120);
            }
            if (motion.isDragging) drags++;
            switch (random.nextInt(3)) {
              case 0:
                motion.pointerUp(clock.now, x);
              case 1:
                motion.pointerCancel(clock.now);
              case 2:
                motion.pointerCancel(clock.now, revert: true);
            }
          }
          _run(slider, random.nextDouble() * 0.3);
        }
        _run(slider, 5);
        final reason = 'seed $seed';
        expect(motion.position, closeTo(motion.value, 1e-9), reason: reason);
        expect(motion.stretch, closeTo(0, 1e-9), reason: reason);
        if (ticks > 0 && snaps) {
          final stops = motion.value * (ticks - 1);
          expect(stops, closeTo(stops.roundToDouble(), 1e-9), reason: reason);
        }
        final low = seed.isOdd ? 0.25 : 0.0;
        expect(motion.value, inInclusiveRange(low, 1 - low), reason: reason);
        expect(
          events.whereType<SliderChangeEnded>(),
          hasLength(lessThanOrEqualTo(drags)),
          reason: reason,
        );
      }
    });
  }

  test('a drag another gesture takes puts the value back where the drag '
      'picked it up', () {
    for (final ticks in [0, 5]) {
      final slider = _slider(ticks: ticks, value: 0.5);
      final motion = slider.motion;
      motion.pointerDown(0, motion.thumbCenter);
      for (var i = 1; i <= 20; i++) {
        motion.pointerMove(slider.clock.now, 150 + 10.0 * i);
        _run(slider, 1 / 120);
      }
      expect(motion.value, greaterThan(0.9));
      motion.pointerCancel(slider.clock.now, revert: true);
      expect(motion.value, 0.5);
      expect(slider.events.last, isA<SliderChangeEnded>());
      _run(slider, 2);
      expect(motion.value, 0.5);
      expect(motion.position, closeTo(0.5, 1e-9));
      expect(motion.stretch, closeTo(0, 1e-9));
    }
  });

  test('neither a drag, a fling nor a tick takes the value past an enabled '
      'bound that lies between two stops', () {
    for (final snaps in [true, false]) {
      for (final fling in [true, false]) {
        final slider = _slider(ticks: 5, snaps: snaps, value: 0.5);
        final motion = slider.motion..enabledMax = 0.96;
        motion.pointerDown(0, motion.thumbCenter);
        for (var i = 1; i <= 16; i++) {
          motion.pointerMove(slider.clock.now, 150 + 10.0 * i);
          _run(slider, 1 / 120);
          expect(motion.value, lessThanOrEqualTo(0.96));
        }
        if (!fling) _run(slider, 0.5);
        motion.pointerUp(slider.clock.now, 310);
        _run(slider, 3);
        expect(motion.value, snaps ? 0.75 : 0.96);
        expect(motion.position, closeTo(motion.value, 1e-9));
      }
    }
  });
}
