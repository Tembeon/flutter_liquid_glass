import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/src/motion_laws/slider_motion.dart';
import 'package:flutter/foundation.dart';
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

  for (final (name, ticks, snaps) in [
    ('a continuous slider', 0, true),
    ('a slider of five stops', 5, true),
    ('a slider whose ticks only catch the value', 5, false),
  ]) {
    test('$name stands where it stood as a finger comes, starts to drag, '
        'lifts or is taken, and as the app sends it to a value', () {
      for (var seed = 0; seed < 400; seed++) {
        final random = math.Random(seed);
        final slider = _slider(ticks: ticks, snaps: snaps);
        final (:motion, :clock, events: _) = slider;
        double? finger;
        final done = <String>[];
        void stands(String what, VoidCallback act) {
          final thumb = motion.thumbCenter;
          final stretch = motion.stretch;
          act();
          done.add(what);
          final reason = 'seed $seed: ${done.join(', ')}';
          expect(motion.thumbCenter, closeTo(thumb, 1e-6), reason: reason);
          expect(motion.stretch, closeTo(stretch, 1e-6), reason: reason);
        }

        for (var k = 0; k < 10; k++) {
          final held = finger;
          switch (random.nextInt(4)) {
            case 0 when held == null:
              final x = finger = motion.thumbCenter;
              stands('down', () => motion.pointerDown(clock.now, x));
            case 1 when held != null:
              final taken = random.nextInt(4) == 0;
              stands(
                taken ? 'cancel' : 'up',
                () => taken
                    ? motion.pointerCancel(clock.now)
                    : motion.pointerUp(clock.now, held),
              );
              finger = null;
            case 2 when ticks == 0 || !snaps:
              final to = random.nextDouble();
              stands(
                'to $to',
                () => motion.setValue(clock.now, to, animated: true),
              );
            case 3 when held != null:
              final way = random.nextDouble() * 12 - 6;
              var x = held;
              for (var i = 0; i < 12; i++) {
                x += way;
                if (motion.isDragging) {
                  motion.pointerMove(clock.now, x);
                } else {
                  stands('move', () => motion.pointerMove(clock.now, x));
                }
                _run(slider, 1 / 120);
              }
              done.add('by ${way * 12}');
              finger = x;
          }
          _run(slider, random.nextDouble() * 0.2);
        }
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

  test('a drag another gesture takes from a slider given stops meanwhile puts '
      'the value back at the stop nearest to where the drag picked it up', () {
    final slider = _slider(value: 0.33);
    final motion = slider.motion;
    motion.pointerDown(0, motion.thumbCenter);
    for (var i = 1; i <= 20; i++) {
      motion.pointerMove(slider.clock.now, 100 + 10.0 * i);
      _run(slider, 1 / 120);
    }
    motion.ticks = 5;
    motion.pointerCancel(slider.clock.now, revert: true);
    _run(slider, 2);
    expect(motion.value, 0.25);
    expect(motion.position, closeTo(0.25, 1e-9));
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

  test('bounds narrowed at any time of a drag and its glide hold every value '
      'said from there on, and the thumb goes to them without a jump', () {
    for (final (ticks, snaps) in [(0, true), (5, true), (5, false)]) {
      for (var seed = 0; seed < 60; seed++) {
        final random = math.Random(seed);
        final slider = _slider(ticks: ticks, snaps: snaps);
        final (:motion, :clock, :events) = slider;
        var x = motion.thumbCenter;
        motion.pointerDown(clock.now, x);
        for (var i = 0; i < 6; i++) {
          x += 14;
          motion.pointerMove(clock.now, x);
          _run(slider, 1 / 120);
        }
        final narrowed = random.nextInt(3);
        final most = 0.25 + random.nextDouble() / 2;
        void narrow() {
          motion
            ..enabledMin = 0.2
            ..enabledMax = most;
          events.clear();
        }

        if (narrowed == 0) narrow();
        switch (random.nextInt(4)) {
          case 0:
            motion.pointerCancel(clock.now);
          default:
            motion.pointerUp(clock.now, x);
        }
        _run(slider, random.nextInt(20) / 120);
        if (narrowed == 1) narrow();
        // Caught on its way, in some runs.
        if (random.nextBool()) {
          motion.pointerDown(clock.now, motion.thumbCenter);
          x = motion.thumbCenter;
          if (narrowed == 2) narrow();
          motion
            ..pointerMove(clock.now, x + SliderMotion.panSlop)
            ..pointerMove(clock.now, x + SliderMotion.panSlop + 1)
            ..pointerUp(clock.now, x + SliderMotion.panSlop + 1);
        } else if (narrowed == 2) {
          narrow();
        }
        final reason = 'ticks $ticks, snaps $snaps, seed $seed';
        var shown = motion.position;
        for (var i = 0; i < 240; i++) {
          _run(slider, 1 / 120);
          expect(
            (motion.position - shown).abs(),
            lessThan(0.2),
            reason: reason,
          );
          shown = motion.position;
        }
        final said = [
          for (final event in events)
            if (event
                case SliderChanged(:final value) ||
                    SliderChangeEnded(:final value))
              value,
        ];
        expect(
          said,
          everyElement(inInclusiveRange(0.2 - 1e-9, most + 1e-9)),
          reason: reason,
        );
      }
    }
  });

  test('the thumb of a stepped slider caught as it settles moves with the '
      'finger from where it shows', () {
    for (var frame = 1; frame < 12; frame++) {
      final slider = _slider(ticks: 5, value: 0.25);
      final (:motion, :clock, events: _) = slider;
      final x = motion.thumbCenter;
      motion
        ..pointerDown(clock.now, x)
        ..pointerMove(clock.now, x + SliderMotion.panSlop);
      _run(slider, 0.1);
      motion.pointerMove(clock.now, x + SliderMotion.panSlop + 0.12 * _width);
      _run(slider, 0.1);
      motion.pointerUp(clock.now, x + SliderMotion.panSlop + 0.12 * _width);
      _run(slider, frame / 120);
      final caught = motion.thumbCenter;
      motion.pointerDown(clock.now, caught);
      final shown = motion.position;
      motion.pointerMove(clock.now, caught + SliderMotion.panSlop);
      expect(motion.position, closeTo(shown, 1e-9), reason: '$frame');
      motion.pointerMove(clock.now, caught + SliderMotion.panSlop + 0.01);
      expect(motion.position, closeTo(shown, 1e-3), reason: '$frame');
    }
  });

  group('the stretch past an end goes back without a jump', () {
    // Dragged 60 points past the end, or let go there and [after] seconds on
    // its way back.
    _Slider pulled({double? after}) {
      final slider = _slider(value: 0.9);
      final (:motion, :clock, events: _) = slider;
      final from = motion.thumbCenter;
      motion.pointerDown(clock.now, from);
      for (var i = 1; i <= 20; i++) {
        motion.pointerMove(clock.now, from + 5 * i);
        _run(slider, 1 / 120);
      }
      if (after != null) {
        _run(slider, 0.1);
        motion.pointerUp(clock.now, from + 100);
        _run(slider, after);
      }
      return slider;
    }

    // What the stretch does from here to its rest, a millisecond a step.
    void returns(_Slider slider, String reason) {
      final (:motion, :clock, events: _) = slider;
      var last = motion.stretch;
      for (var i = 0; i < 1500; i++) {
        clock.advanceTo(clock.now + 0.001);
        motion.advance(clock.now);
        expect(motion.stretch, closeTo(last, 0.35), reason: '$reason, $i ms');
        last = motion.stretch;
      }
      expect(last, closeTo(0, 1e-6), reason: reason);
    }

    test('under a finger that catches the thumb, held or dragged back', () {
      for (final after in [0.0, 0.01, 0.05, 0.1, 0.2]) {
        for (final drags in [true, false]) {
          final reason = '$after s after the release, drags: $drags';
          final slider = pulled(after: after);
          final (:motion, :clock, events: _) = slider;
          final stretch = motion.stretch;
          expect(stretch, greaterThan(0.5), reason: reason);
          final x = motion.thumbCenter;
          motion.pointerDown(clock.now, x);
          expect(motion.stretch, closeTo(stretch, 1e-9), reason: reason);
          if (drags) {
            motion
              ..pointerMove(clock.now, x - SliderMotion.panSlop)
              ..pointerMove(clock.now, x - SliderMotion.panSlop - 1);
            expect(motion.isDragging, isTrue);
            expect(motion.value, lessThan(1));
            expect(motion.stretch, closeTo(stretch, 1e-9), reason: reason);
          }
          returns(slider, reason);
        }
      }
    });

    test('under a finger that catches a fling as it bounces off the end', () {
      for (var frame = 1; frame <= 30; frame++) {
        final slider = _slider(value: 0.667);
        final (:motion, :clock, events: _) = slider;
        final from = motion.thumbCenter;
        motion.pointerDown(clock.now, from);
        for (var i = 1; i <= 30; i++) {
          _run(slider, 1 / 120);
          motion.pointerMove(clock.now, from + i * 400 / 120);
        }
        motion.pointerUp(clock.now, from + 100);
        _run(slider, frame / 120);
        final stretch = motion.stretch;
        final shown = motion.position;
        motion.pointerDown(clock.now, motion.thumbCenter);
        expect(motion.stretch, closeTo(stretch, 1e-9), reason: '$frame');
        expect(motion.position, closeTo(shown, 1e-9), reason: '$frame');
        returns(slider, 'frame $frame');
      }
    });

    test('beside a thumb the app sends to another value', () {
      for (final after in [null, 0.0, 0.05, 0.1]) {
        final slider = pulled(after: after);
        final (:motion, :clock, events: _) = slider;
        final stretch = motion.stretch;
        expect(stretch, greaterThan(0.5));
        motion.setValue(clock.now, 0.3, animated: true);
        expect(motion.stretch, closeTo(stretch, 1e-9), reason: '$after');
        returns(slider, '$after');
        expect(motion.position, closeTo(0.3, 1e-6));
      }
    });

    test('and goes at once with a thumb the app puts elsewhere', () {
      final slider = pulled();
      slider.motion.setValue(slider.clock.now, 0.3);
      expect(slider.motion.position, 0.3);
      expect(slider.motion.stretch, 0);
    });
  });
}
