import 'dart:math' as math;

import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _spring = Spring.response(40);

/// Counts the frames a display of [hz] draws and what shows in each, at stamps
/// that wander by up to [wander] seconds.
class _Display(
  final WidgetTester tester, {
  final double hz = 120,
  final double wander = 0,
}) {
  final List<double> times = [];
  int drawn = 0;

  Future<void> run(
    double seconds, {
    MotionValue<double>? watch,
    void Function(int vsync)? each,
  }) async {
    var shown = watch?.value;
    final from = tester.binding.clock.now();
    final random = math.Random(1);
    for (var i = 1; i <= (seconds * hz).round(); i++) {
      each?.call(i);
      final late = wander * random.nextDouble();
      final at = from.add(
        Duration(microseconds: ((i / hz + late) * 1e6).round()),
      );
      await tester.binding.delayed(at.difference(tester.binding.clock.now()));
      if (!tester.binding.hasScheduledFrame) continue;
      drawn++;
      await tester.pump();
      if (watch == null || watch.value == shown) continue;
      shown = watch.value;
      times.add(i / hz);
    }
  }
}

Widget _app({double? rate, Widget child = const SizedBox()}) =>
    FrameCadenceScope(maxMotionFrameRate: rate, child: child);

MotionValue<double> _moving() {
  final value = MotionValue<double>(0)..addListener(() {});
  withSpring(_spring, () => value.target = 1000);
  return value;
}

void main() {
  setUp(() {
    final display =
        TestWidgetsFlutterBinding.instance.platformDispatcher.displays.first
          ..refreshRate = 120;
    addTearDown(display.resetRefreshRate);
  });

  for (final (rate, holds) in [
    (null, {1}),
    (120.0, {1}),
    (109.0, {1, 2}),
    (90.0, {1, 2}),
    (75.0, {1, 2}),
    (60.0, {2}),
    (45.0, {2, 3}),
    (40.0, {3}),
  ]) {
    testWidgets(
      'motions step ${rate?.round() ?? 'at every frame, 120'} times a second '
      'on a 120 Hz display, where the spring is then, and nothing draws the '
      'frames between',
      (tester) async {
        await tester.pumpWidget(_app(rate: rate));
        final value = _moving();
        final display = _Display(tester);
        final twin = MotionValue<double>(0);
        final start = MotionClock.instance.now;
        twin.retarget(start, 1000, spring: _spring);
        await display.run(
          2,
          watch: value,
          each: (_) => expect(
            value.value,
            closeTo(twin.valueAt(MotionClock.instance.frameTime), 1e-6),
          ),
        );
        expect(display.drawn, closeTo((rate ?? 120) * 2, 2));
        expect(display.times, hasLength(display.drawn - 1));
        expect({
          for (var i = 1; i < display.times.length; i++)
            ((display.times[i] - display.times[i - 1]) * 120).round(),
        }, holds);
        value.snap(MotionClock.instance.now, 0);
      },
    );
  }

  for (final (hz, named, holds) in [
    (60.1, 60.0, [1]),
    (59.94, 60.0, [1]),
    (59.94, 59.94, [1]),
    (90.1, 90.0, [1, 2]),
    (120.2, 120.0, [2]),
    (119.88, 120.0, [2]),
    (120.2, 120.2, [2]),
  ]) {
    testWidgets('on a display of $hz Hz that calls itself one of $named, 60 '
        'steps a second stay ${holds.join(' or ')} vsyncs long', (
      tester,
    ) async {
      tester.binding.platformDispatcher.displays.first.refreshRate = named;
      await tester.pumpWidget(_app(rate: 60));
      final value = _moving();
      final display = _Display(tester, hz: hz, wander: 0.0005);
      await display.run(30, watch: value);
      final steps = <int, int>{};
      for (var i = 1; i < display.times.length; i++) {
        final step = ((display.times[i] - display.times[i - 1]) * hz).round();
        steps[step] = (steps[step] ?? 0) + 1;
      }
      expect(steps.keys, unorderedEquals(holds), reason: '$steps');
      value.snap(MotionClock.instance.now, 0);
    });
  }

  testWidgets("an app's own animation and a scroll keep every frame, in which "
      'the motions stand between their steps', (tester) async {
    final controller = AnimationController(
      vsync: const TestVSync(),
      duration: const Duration(seconds: 2),
    );
    addTearDown(controller.dispose);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      _app(
        rate: 60,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ListView(
            controller: scroll,
            children: const [SizedBox(height: 9000)],
          ),
        ),
      ),
    );
    final value = _moving();
    controller.forward().ignore();
    final offsets = <double>{};
    final fades = <double>{};
    final display = _Display(tester);
    await display.run(
      1,
      watch: value,
      each: (i) {
        if (i == 2) {
          scroll
              .animateTo(
                4000,
                duration: const Duration(seconds: 2),
                curve: Curves.linear,
              )
              .ignore();
        }
        fades.add(controller.value);
        offsets.add(scroll.offset);
      },
    );
    expect(display.drawn, 120);
    expect(fades, hasLength(closeTo(120, 1)));
    expect(offsets, hasLength(closeTo(117, 2)));
    expect(display.times, hasLength(closeTo(60, 1)));
    value.snap(MotionClock.instance.now, 0);
    controller.stop();
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
  });

  testWidgets('what an input moves shows in the next frame, and the motions '
      'step with it', (tester) async {
    await tester.pumpWidget(_app(rate: 40));
    final value = _moving();
    final held = MotionValue<double>(0)..addListener(() {});
    final display = _Display(tester);
    await display.run(0.5, watch: value);
    expect(display.times, hasLength(closeTo(20, 1)));
    display.times.clear();
    await display.run(
      0.5,
      watch: held,
      each: (i) => held.snap(MotionClock.instance.now, i.toDouble()),
    );
    expect(display.times, hasLength(60));
    display.times.clear();
    await display.run(0.5, watch: value);
    expect(display.times, hasLength(closeTo(20, 1)));
    value.snap(MotionClock.instance.now, 0);
  });

  testWidgets('a motion that a build starts while others move waits for their '
      'step, and one that starts from rest shows in the next frame', (
    tester,
  ) async {
    await tester.pumpWidget(_app(rate: 40));
    final value = _moving();
    final built = MotionValue<double>(0)..addListener(() {});
    final display = _Display(tester);
    await display.run(0.5);
    display.drawn = 0;
    await tester.pumpWidget(
      _app(
        rate: 40,
        child: Builder(
          builder: (context) {
            withSpring(_spring, () => built.target = 1000);
            return const SizedBox();
          },
        ),
      ),
    );
    await display.run(0.5);
    expect(display.drawn, closeTo(20, 1));
    expect(built.value, greaterThan(0));
    value.snap(MotionClock.instance.now, 0);
    built.snap(MotionClock.instance.now, 0);
    await display.run(0.5);
    expect(MotionClock.instance.isIdle, isTrue);
    display
      ..drawn = 0
      ..times.clear();
    withSpring(_spring, () => value.target = 1000);
    await display.run(1 / 120);
    expect(display.drawn, 1);
    value.snap(MotionClock.instance.now, 0);
  });

  testWidgets('the lowest rate of the scopes in the tree counts, a scope '
      'changes its own, and none is left once they go', (tester) async {
    Future<int> frames(Widget app) async {
      await tester.pumpWidget(app);
      final display = _Display(tester);
      await display.run(1);
      return display.drawn;
    }

    final value = _moving();
    expect(await frames(_app(rate: 60)), closeTo(60, 1));
    expect(await frames(_app(rate: 40)), closeTo(40, 1));
    expect(await frames(_app(rate: 60, child: _app())), closeTo(60, 1));
    expect(
      await frames(_app(rate: 60, child: _app(rate: 40))),
      closeTo(40, 1),
    );
    expect(
      await frames(_app(rate: 40, child: _app(rate: 60))),
      closeTo(40, 1),
    );
    expect(await frames(_app()), closeTo(120, 1));
    expect(await frames(_app(rate: 40)), closeTo(40, 1));
    expect(await frames(const SizedBox()), closeTo(120, 1));
    value.snap(MotionClock.instance.now, 0);
  });

  testWidgets("a display's frames that come late in the engine's time leave "
      'no step out', (tester) async {
    Duration now() => Duration(
      microseconds: tester.binding.clock.now().microsecondsSinceEpoch,
    );
    MotionClock.debugEngineNow = now;
    addTearDown(() => MotionClock.debugEngineNow = null);
    MotionClock.debugReset();
    await tester.pumpWidget(_app(rate: 60));
    final value = _moving();
    final random = math.Random(7);
    final from = now().inMicroseconds;
    final steps = <int>[];
    var shown = value.value;
    for (var i = 1; i <= 240; i++) {
      final vsync = from + (i * 1e6 / 120).round();
      await tester.binding.delayed(
        Duration(microseconds: vsync - now().inMicroseconds),
      );
      if (!tester.binding.hasScheduledFrame) continue;
      await tester.binding.delayed(
        Duration(microseconds: 300 + random.nextInt(5000)),
      );
      tester.binding.handleBeginFrame(Duration(microseconds: vsync));
      await Future<void>.value();
      tester.binding.handleDrawFrame();
      if (value.value != shown) steps.add(i);
      shown = value.value;
    }
    final gaps = [
      for (var i = 6; i < steps.length; i++) steps[i] - steps[i - 1],
    ];
    expect(gaps, hasLength(greaterThan(100)));
    expect(gaps, everyElement(2));
    value.snap(MotionClock.instance.now, 0);
    await tester.binding.delayed(const Duration(milliseconds: 20));
    if (tester.binding.hasScheduledFrame) {
      tester.binding.handleBeginFrame(now());
      tester.binding.handleDrawFrame();
    }
  });

  testWidgets('timeDilation slows the motions and leaves the rate they are '
      'shown at', (tester) async {
    addTearDown(() => timeDilation = 1);
    timeDilation = 5;
    await tester.pumpWidget(_app(rate: 60));
    final value = _moving();
    final display = _Display(tester);
    await display.run(1, watch: value);
    expect(display.drawn, closeTo(60, 1));
    value.snap(MotionClock.instance.now, 0);
    await tester.pumpAndSettle();
    timeDilation = 1;
  });
}
