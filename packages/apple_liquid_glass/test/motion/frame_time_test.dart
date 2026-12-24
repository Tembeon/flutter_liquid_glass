import 'package:apple_liquid_glass/src/motion/animation/frame_time.dart';
import 'package:apple_liquid_glass/src/motion/input/pan_velocity.dart';
import 'package:flutter_test/flutter_test.dart';

Duration _us(num micros) => Duration(microseconds: micros.round());

class _Engine() {
  Duration now = Duration.zero;
  Duration offset = Duration.zero;
  double dilation = 1;

  FrameTime frames() => FrameTime(
    engineNow: () => now,
    pointerClockOffset: () => offset,
    dilation: () => dilation,
    frameRate: () => 60,
    stopwatch: () => watched ? _Watch(() => tested) : null,
  );

  /// The time a test fakes, which a doze under a fake frame clock counts.
  Duration tested = Duration.zero;
  bool watched = true;
}

class _Watch(final Duration Function() _now) extends Fake implements Stopwatch {
  late Duration _from;

  @override
  void start() => _from = _now();

  @override
  Duration get elapsed => _now() - _from;
}

void main() {
  const frame = 1e6 / 60;

  test('frames advance on the grid, and the same stamp twice counts once', () {
    final engine = _Engine();
    final frames = engine.frames();
    final times = <double>[];
    for (var i = 0; i < 12; i++) {
      final stamp = _us(i * frame);
      engine.now = stamp;
      frames.advance(stamp, stamp);
      frames.advance(stamp, stamp);
      times.add(frames.time);
    }
    expect(times.first, 0);
    for (var i = 2; i < times.length; i++) {
      expect(times[i] - times[i - 1], closeTo(1 / 60, 1e-6));
    }
    expect(frames.period, closeTo(1 / 60, 1e-6));
  });

  test('an input between frames gets the time from the latest frame to its '
      'own stamp', () {
    final engine = _Engine();
    final frames = engine.frames();
    for (var i = 0; i < 4; i++) {
      final stamp = _us(i * frame);
      engine.now = stamp;
      frames.advance(stamp, stamp);
    }
    final tick = frames.time;
    final touch = _us(3 * frame + 5000);
    engine.now = _us(3 * frame + 8000);
    expect(frames.stamp(touch), closeTo(tick + 0.005, 1e-4));
  });

  test('a finger keeps its speed as a build holds up the frame and its '
      'moves', () {
    for (final held in [40, 60, 200, 400, 800]) {
      final engine = _Engine();
      final frames = engine.frames();
      for (var i = 0; i < 4; i++) {
        final stamp = _us(i * frame);
        engine.now = stamp;
        frames.advance(stamp, stamp);
      }
      // A finger that moves 1000 points a second, heard once the build is over,
      // as is the frame that waited with its moves.
      final finger = PanVelocityTracker();
      void hear(int micros) => finger.addPosition(
        frames.stamp(_us(micros)),
        Offset(micros / 1000, 0),
      );
      final from = (3 * frame).round();
      final until = from + held * 1000;
      engine.now = _us(until);
      final late = _us(4 * frame);
      frames.advance(late, late);
      for (var at = from + 2000; at < until; at += 8000) {
        hear(at);
      }
      engine.now = _us(until + 9000);
      hear(until + 8000);
      expect(finger.velocity.dx, closeTo(1000, 1), reason: '$held ms');
    }
  });

  test('a doze keeps time running where the stamps agree', () {
    final engine = _Engine();
    final frames = engine.frames();
    for (var i = 0; i < 3; i++) {
      final stamp = _us(i * frame);
      engine.now = stamp;
      frames.advance(stamp, stamp);
    }
    final dozedAt = frames.time;
    final last = _us(2 * frame);
    frames.dozed();
    engine.now = last + const Duration(milliseconds: 500);
    expect(frames.read(), closeTo(dozedAt + 0.5, 1e-6));
    final inFrame = last + const Duration(milliseconds: 300);
    expect(frames.read(frameStamp: inFrame), closeTo(dozedAt + 0.3, 1e-6));
    final woken = last + const Duration(milliseconds: 500);
    frames.advance(woken, woken);
    expect(frames.time, closeTo(dozedAt + 0.5, 1e-4));
    engine.now = woken + const Duration(seconds: 1);
    expect(frames.read(), frames.time);
  });

  test('a doze under a fake frame clock runs on the time the test fakes, for '
      'a change, an input and the frame that ends it', () {
    final engine = _Engine();
    final frames = engine.frames();
    for (var i = 0; i < 3; i++) {
      final stamp = _us(i * frame);
      frames.advance(stamp, stamp);
      engine.now = stamp + const Duration(seconds: 10);
    }
    final dozedAt = frames.time;
    final last = _us(2 * frame);
    frames.dozed();
    engine
      ..tested = const Duration(seconds: 3)
      ..now = const Duration(minutes: 1);
    expect(frames.read(), closeTo(dozedAt + 3, 1e-6));
    expect(frames.stamp(Duration.zero), closeTo(dozedAt + 3, 1e-6));
    final inFrame = last + const Duration(seconds: 3);
    expect(frames.read(frameStamp: inFrame), closeTo(dozedAt + 3, 1e-6));
    frames.advance(inFrame, inFrame);
    expect(frames.time, closeTo(dozedAt + 3, 1e-4));
    engine.tested = const Duration(seconds: 9);
    expect(frames.read(), frames.time);
  });

  test('asleep under a fake frame clock the time the test fakes counts, and '
      'the first frame after a change starts where the change was made', () {
    final engine = _Engine();
    final frames = engine.frames();
    for (var i = 0; i < 3; i++) {
      final stamp = _us(i * frame);
      frames.advance(stamp, stamp);
      engine.now = stamp + const Duration(seconds: 10);
    }
    final slept = frames.time;
    frames.sleep();
    expect(frames.read(), slept);
    engine.tested = const Duration(seconds: 3);
    expect(frames.read(), closeTo(slept + 3, 1e-6));
    frames.wake();
    engine.tested += _us(frame);
    expect(frames.read(), closeTo(slept + 3, 1e-6));
    final woken = _us(3 * frame) + const Duration(seconds: 3);
    frames.advance(woken, woken);
    expect(frames.time, closeTo(slept + 3, 1e-4));
    // The frame that started from the change took no time of its own.
    frames.sleep();
    expect(frames.read(), closeTo(slept + 3 + frame / 1e6, 1e-4));
  });

  test('under a fake frame clock the wait counts on after an input that moved '
      'nothing', () {
    final engine = _Engine();
    final frames = engine.frames();
    for (var i = 0; i < 3; i++) {
      final stamp = _us(i * frame);
      frames.advance(stamp, stamp);
      engine.now = stamp + const Duration(seconds: 10);
    }
    final slept = frames.time;
    frames.sleep();
    engine.tested = const Duration(seconds: 1);
    expect(frames.stamp(Duration.zero), closeTo(slept + 1, 1e-6));
    frames
      ..wake()
      ..sleep();
    engine.tested = const Duration(seconds: 3);
    expect(frames.read(), closeTo(slept + 3, 1e-6));
    // A change made now starts in its first frame, not at the input.
    frames.wake();
    engine.tested += _us(frame);
    const stamp = Duration(seconds: 5);
    frames.advance(stamp, stamp);
    expect(frames.time, closeTo(slept + 3, 1e-4));
  });

  for (final slept in [true, false]) {
    test(
      'under a fake frame clock the frame after an input counts from the '
      'input ${slept ? 'that woke the clock' : 'before the first frame'}',
      () {
        final engine = _Engine();
        final frames = engine.frames();
        if (slept) {
          for (var i = 0; i < 3; i++) {
            final stamp = _us(i * frame);
            frames.advance(stamp, stamp);
            engine.now = stamp + const Duration(seconds: 10);
          }
          frames.sleep();
        } else {
          engine.now = const Duration(seconds: 10);
        }
        engine.tested = const Duration(seconds: 3);
        final landed = frames.stamp(Duration.zero);
        expect(landed, closeTo(slept ? 3 + 2 * frame / 1e6 : 0, 1e-4));
        frames.wake();
        engine.tested += const Duration(milliseconds: 600);
        const stamp = Duration(seconds: 4);
        frames.advance(stamp, stamp);
        expect(frames.time, closeTo(landed + 0.6, 1e-3));
        // Later frames count from that one.
        engine.tested += _us(frame);
        frames.advance(stamp + _us(frame), stamp + _us(frame));
        expect(frames.time, closeTo(landed + 0.6 + frame / 1e6, 1e-3));

        // A change made after a rest starts in its first frame, whatever was
        // heard before the rest.
        frames
          ..stamp(Duration.zero)
          ..sleep();
        engine.tested += const Duration(seconds: 1);
        final changed = frames.read();
        frames.wake();
        engine.tested += const Duration(milliseconds: 100);
        const later = Duration(seconds: 6);
        frames.advance(later, later);
        expect(frames.time, closeTo(changed, 1e-3));
      },
    );
  }

  test('a clock that slept in a frame wakes later in it at the time of the '
      'frame', () {
    final engine = _Engine();
    final frames = engine.frames();
    for (var i = 0; i < 3; i++) {
      final stamp = _us(i * frame);
      frames.advance(stamp, stamp);
      engine.now = stamp + const Duration(seconds: 10);
    }
    frames.sleep();
    engine.tested = const Duration(seconds: 3);
    // A change made between two frames, whose frame starts from it.
    frames.wake();
    engine.tested += _us(frame);
    final stamp = _us(3 * frame) + const Duration(seconds: 3);
    frames.advance(stamp, stamp);
    final drawn = frames.time;
    // Nothing moves yet, and the layout of that frame starts what does.
    frames.sleep();
    expect(frames.read(frameStamp: stamp), drawn);
    frames.wake(frameStamp: stamp);
    expect(frames.time, drawn);
    frames.origin = stamp;
    frames.advance(stamp + _us(frame), stamp + _us(frame));
    expect(frames.time, closeTo(drawn + frame / 1e6, 1e-4));
  });

  test('without a stopwatch of its own a sleep under a fake frame clock '
      'counts no time', () {
    final engine = _Engine()..watched = false;
    final frames = engine.frames();
    for (var i = 0; i < 3; i++) {
      final stamp = _us(i * frame);
      frames.advance(stamp, stamp);
      engine.now = stamp + const Duration(seconds: 10);
    }
    final slept = frames.time;
    frames.sleep();
    engine.tested = const Duration(seconds: 3);
    expect(frames.read(), slept);
  });

  test('asleep where the stamps agree, the wait counts and a touch held '
      'still keeps its time', () {
    final engine = _Engine();
    final frames = engine.frames();
    for (var i = 0; i < 3; i++) {
      final stamp = _us(i * frame);
      engine.now = stamp;
      frames.advance(stamp, stamp);
    }
    final slept = frames.time;
    frames.sleep();
    engine.now = _us(2 * frame) + const Duration(seconds: 3);
    expect(frames.read(), closeTo(slept + 3, 1e-6));
    expect(frames.stamp(engine.now), closeTo(slept + 3, 1e-4));
  });

  test('time does not run back as timeDilation changes while it sleeps', () {
    final engine = _Engine();
    final frames = engine.frames();
    for (var i = 0; i < 3; i++) {
      final stamp = _us(i * frame);
      engine.now = stamp;
      frames.advance(stamp, stamp);
    }
    // A finger held still for five seconds lets go, and what its release sets
    // off slows time down.
    final slept = _us(2 * frame);
    frames.sleep();
    final lift = slept + const Duration(seconds: 5);
    engine.now = lift;
    final released = frames.stamp(lift);
    engine.dilation = 5;
    expect(frames.read(), greaterThanOrEqualTo(released));
    // The scheduler's frame stamps leave out the wait before the change.
    engine.now = lift + _us(frame);
    frames.advance(slept, engine.now);
    expect(frames.time, greaterThanOrEqualTo(released));
    expect(frames.time, lessThan(released + 0.05));
    final next = frames.time;
    engine.now += _us(frame);
    frames.advance(slept + _us(frame / 5), engine.now);
    expect(frames.time, closeTo(next + 1 / 300, 1e-4));
  });

  test('touches before the first frame keep their spacing, slowed by '
      'dilation, and the clock never runs backwards after the wake', () {
    final engine = _Engine();
    engine.dilation = 2;
    final frames = engine.frames();
    final down = frames.stamp(const Duration(seconds: 100));
    final up = frames.stamp(const Duration(seconds: 100, milliseconds: 80));
    expect(up - down, closeTo(0.04, 1e-9));
    const first = Duration(seconds: 7);
    frames.advance(first, first);
    expect(frames.time, greaterThanOrEqualTo(up));
  });
}
