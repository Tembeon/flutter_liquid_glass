import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion/animation/frame_cadence.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/walk_from.dart';

const int _vsync = 16667;
const int _touch = 8000;

const _seeds = int.fromEnvironment('SEEDS', defaultValue: 12);

/// A device of 60 Hz under the test's clock, which the engine clock follows:
/// frames that come late or not at all, a finger heard at each vsync, and the
/// app's own time, slowed by `timeDilation`, beside the frame clock's.
class _Device(final WidgetTester tester, final math.Random random) {
  final MotionClock clock = MotionClock.instance;
  double app = 0;

  int get now => tester.binding.clock.now().microsecondsSinceEpoch;

  double _appAt(int at) => app + (at - now) / 1e6 / timeDilation;

  Future<void> goTo(int at) async {
    if (at <= now) return;
    app = _appAt(at);
    await tester.binding.delayed(Duration(microseconds: at - now));
  }

  Future<void> frame(int? stamp) async {
    tester.binding.handleBeginFrame(
      stamp == null ? null : Duration(microseconds: stamp),
    );
    await Future<void>.value();
    tester.binding.handleDrawFrame();
  }

  // The finger: when each move that waits happened, by the engine and the app.
  int? _next;
  final List<(int, double)> _waiting = [];
  final List<(double, double)> _heard = [];

  void press() {
    _next = _next == null ? now + _touch : null;
    _heard.clear();
  }

  Future<void> moveUntil(int at) async {
    while (true) {
      final next = _next;
      if (next == null || next >= at) break;
      await goTo(next);
      _waiting.add((next, _appAt(next)));
      _next = next + _touch;
    }
    await goTo(at);
  }

  /// Hears the moves that wait; returns the finger's speed by the clock over
  /// the last ones, by the app's time, or null before there are enough.
  double? hear() {
    for (final (at, app) in _waiting) {
      final time = clock.stamp(Duration(microseconds: at));
      clock.input(time, () => _heard.add((clock.now, app)));
    }
    _waiting.clear();
    if (_heard.length < 7) return null;
    _heard.removeRange(0, _heard.length - 7);
    final ((from, appFrom), (to, appTo)) = (_heard.first, _heard.last);
    return (to - from) / (appTo - appFrom);
  }
}

void main() {
  for (final (name, slows, reloads, limits) in [
    ('through late frames and builds that take long', false, false, false),
    ('as timeDilation changes', true, false, false),
    ('as the app reloads', false, true, false),
    ('as an app changes how often its motions step', false, false, true),
  ]) {
    testWidgets("the clock keeps the app's time and a finger its speed $name", (
      tester,
    ) async {
      Duration engineNow() => Duration(
        microseconds: tester.binding.clock.now().microsecondsSinceEpoch,
      );
      addTearDown(() {
        FrameCadence.instance.limitMotions(tester, null);
        timeDilation = 1;
        MotionClock.debugEngineNow = null;
        MotionClock.debugPointerClockOffset = null;
      });
      MotionClock.debugEngineNow = engineNow;
      MotionClock.debugPointerClockOffset = () => Duration.zero;
      for (var seed = walkFrom; seed < walkFrom + _seeds; seed++) {
        MotionClock.debugReset();
        timeDilation = 1;
        FrameCadence.instance.limitMotions(tester, limits ? 40 : null);
        final random = math.Random(seed);
        final device = _Device(tester, random);
        final clock = device.clock;
        final value = MotionValue<double>(0)..addListener(() {});
        void spring() => withSpring(
          const Spring.response(0.3),
          () => value.target = 1 - value.target.clamp(0, 1),
        );
        spring();
        final start = device.now;
        var latest = double.negativeInfinity;
        // Where the clock and the app's time were last seen together, and the
        // app's time of the latest epoch.
        (double, double)? together;
        var epoch = double.negativeInfinity;
        var busyUntil = 0;
        void read(String reason) {
          final time = clock.now;
          expect(time, greaterThanOrEqualTo(latest - 1e-3), reason: reason);
          latest = math.max(latest, time);
          if (together case (final from, final app)?) {
            final drift = (time - from) - (device.app - app);
            expect(drift, closeTo(0, 0.055), reason: reason);
          } else {
            together = (time, device.app);
          }
        }

        for (var k = 1; k < 240; k++) {
          final reason = '$name, seed $seed, frame $k';
          final vsync = start + k * _vsync;
          await device.moveUntil(vsync);
          if (vsync < math.max(busyUntil, device.now)) continue;
          final speed = device.hear();
          if (speed != null && device.app - epoch > 0.15) {
            // The frame grid moves a frame's time by up to a millisecond, a
            // larger share of a time that passes slower.
            final off = 0.02 * math.max(1.0, timeDilation);
            expect(speed, closeTo(1, off), reason: reason);
          }
          final late = random.nextInt(4) == 0 ? 9000 : 500;
          await device.goTo(vsync + random.nextInt(late));
          if (tester.binding.hasScheduledFrame) {
            await device.frame(vsync);
            if (k > 6) read(reason);
          }
          if (k < 12) continue;
          switch (random.nextInt(12)) {
            case 0:
              spring();
            case 1:
              value.retarget(clock.now, value.target + 1, delay: 0.4);
            case 2 || 3:
              device.press();
            case 4 when clock.isIdle:
              read(reason);
            case 5:
              busyUntil = vsync + random.nextInt(300000);
            case 6 when slows:
              timeDilation = [1.0, 5.0, 0.5, 2.0][random.nextInt(4)];
              epoch = device.app;
              together = null;
            case 6 when limits:
              FrameCadence.instance.limitMotions(
                tester,
                [null, 60.0, 40.0, 25.0, 20.0][random.nextInt(5)],
              );
            case 6 when reloads:
              await device.moveUntil(device.now + random.nextInt(400000));
              await device.frame(null);
              tester.binding
                ..resetEpoch()
                ..scheduleFrame();
              epoch = double.infinity;
              together = null;
            case _:
          }
          if (epoch.isInfinite && epoch > 0) epoch = device.app;
        }
        value.snap(clock.now, 0);
        // It stands there from now on, which only a frame after now can show.
        await device.goTo(device.now + _vsync);
        if (tester.binding.hasScheduledFrame) await device.frame(device.now);
        expect(clock.isIdle, isTrue, reason: '$name, seed $seed, at rest');
      }
    });
  }
}
