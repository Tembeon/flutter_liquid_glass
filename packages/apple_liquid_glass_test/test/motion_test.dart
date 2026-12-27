import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget child) => GlassTestApp(
  home: Center(child: SizedBox(width: 360, child: child)),
);

Future<String?> _failureOf(Future<void> wait) async {
  try {
    await wait;
  } on TestFailure catch (failure) {
    return failure.message;
  }
  return null;
}

void main() {
  testWidgets('pumpMotionFrames pumps the frames it is given and returns '
      'while the motion still moves', (tester) async {
    late StateSetter set;
    var on = false;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: GlassTestScope(
          child: Center(
            child: StatefulBuilder(
              builder: (context, setState) {
                set = setState;
                return GlassSwitch(value: on, onChanged: (_) {});
              },
            ),
          ),
        ),
      ),
    );
    set(() => on = true);
    final start = tester.binding.clock.now();
    await tester.pumpMotionFrames(3);
    expect(tester.binding.clock.now().difference(start), glassPumpStep * 3);
    expect(MotionClock.instance.isSettled, isFalse);
    expect(await tester.settleMotion(), greaterThan(1));
  });

  testWidgets('settleMotion pumps real frames until the springs rest', (
    tester,
  ) async {
    var on = false;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, set) => Center(
            child: GlassSwitch(
              value: on,
              onChanged: (value) => set(() => on = value),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(GlassSwitch));
    final frames = await tester.settleMotion();
    expect(frames, greaterThan(5));
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(on, isTrue);
  });

  testWidgets('settleMotion counts the frames the motion asked for, not its '
      'quiet stretch', (tester) async {
    await tester.pumpWidget(_app(const SizedBox.expand()));
    await tester.pump();
    expect(await tester.settleMotion(), 0);
  });

  testWidgets('settleMotion waits for a motion that waits out a delay '
      'without asking for frames', (tester) async {
    final opacity = MotionValue<double>(0);
    await tester.pumpWidget(
      _app(
        MotionTransition(
          opacity: opacity,
          child: const SizedBox.square(dimension: 50),
        ),
      ),
    );
    opacity.animate(
      MotionClock.instance.now,
      1,
      animation: const Spring.response(0.3),
      delay: 0.6,
    );
    await tester.settleMotion();
    expect(opacity.value, 1);
    expect(MotionClock.instance.isIdle, isTrue);
  });

  const pulse = MotionKeyframes<MotionPose>(
    duration: 1,
    stops: [
      KeyframeStop(0, MotionPose.identity),
      KeyframeStop(0.5, MotionPose(opacity: 0.4)),
      KeyframeStop(1, MotionPose.identity),
    ],
  );

  testWidgets('the actions drive a screen on which something moves without an '
      'end', (tester) async {
    final done = <String>[];
    await tester.pumpWidget(
      GlassTestApp(
        home: Column(
          children: [
            const MotionIdle(keyframes: pulse, child: Text('typing')),
            const GlassActivityIndicator(),
            GlassSwitch(value: false, onChanged: (_) => done.add('switched')),
            GlassContextMenu(
              menuChildren: [
                GlassMenuItem(title: 'Copy', onPressed: () => done.add('copy')),
              ],
              child: const Text('A message'),
            ),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    await tester.toggleGlassSwitch(find.byType(GlassSwitch));
    await tester.pickGlassContextMenuItem(find.text('A message'), 'Copy');
    expect(done, ['switched', 'copy']);
    expect(find.text('Copy'), findsNothing);

    // It moves on once the action is over.
    expect(MotionClock.instance.isSettled, isFalse);
    expect(
      await tester.expectFramesRest().then<Object?>(
        (_) => null,
        onError: (Object error) => error,
      ),
      isA<TestFailure>(),
    );
  });

  testWidgets('settleMotion waits for a MotionIdle that ends to come to rest', (
    tester,
  ) async {
    Widget idle({required bool active}) => _app(
      MotionIdle(active: active, keyframes: pulse, child: const Text('typing')),
    );
    await tester.pumpWidget(idle(active: true));
    await tester.settleMotion();
    await tester.pumpMotionFrames(20);
    await tester.pumpWidget(idle(active: false));
    expect(await tester.settleMotion(), greaterThan(5));
    expect(MotionClock.instance.isIdle, isTrue);
  });

  testWidgets('settleMotion names what moves on without an end', (
    tester,
  ) async {
    Future<String> failure(Widget child) async {
      await tester.pumpWidget(_app(child));
      final error = await tester.settleMotion().then<Object?>(
        (_) => null,
        onError: (Object error) => error,
      );
      await tester.pumpWidget(const SizedBox());
      return (error! as FlutterError).message;
    }

    const start = 'The motion did not settle within 0:00:10.000000: ';
    expect(
      await failure(const _Turning(child: Text('Turns'))),
      allOf(
        startsWith('${start}something moves on without an end'),
        contains('RotationTransition ← _Turning'),
      ),
    );
    expect(
      await failure(const _Turning()),
      startsWith('${start}frames are asked for that build and paint nothing'),
    );
    final late = MotionValue<double>(0);
    final waits = failure(
      MotionTransition(opacity: late, child: const Text('')),
    );
    late.animate(
      MotionClock.instance.now,
      1,
      animation: const Spring.response(0.3),
      delay: 60,
    );
    expect(await waits, startsWith('${start}a motion waits out a delay'));

    // A motion that says it holds, as for a finger still down.
    expect(
      await failure(MotionScope(motion: _Held(), child: const Text(''))),
      contains('Motion.holds'),
    );
  });

  testWidgets('a tree under a manual clock moves only as the test runs that '
      'clock, and the checks tell when it strays onto the binding clock', (
    tester,
  ) async {
    final clock = ManualMotionClock();
    final offset = MotionValue(Offset.zero, clock: clock);
    final stray = MotionValue<double>(1);
    Widget tree({required bool strays}) => MotionClockScope(
      clock: clock,
      child: _app(
        MotionTransition(
          offset: offset,
          opacity: strays ? stray : null,
          child: const SizedBox.square(dimension: 50),
        ),
      ),
    );
    await tester.pumpWidget(tree(strays: false));
    withAnimation(
      const TimingCurve.linear(duration: 1),
      () => offset.target = const Offset(100, 0),
    );
    await tester.runMotionClock(clock, const Duration(milliseconds: 500));
    expect(offset.value.dx, closeTo(50, 2));
    expect(tester.drawnClocks, contains(same(clock)));
    await tester.runMotionClock(clock, const Duration(milliseconds: 600));
    await tester.expectOnMotionClock(clock, 'at rest');

    await tester.pumpWidget(tree(strays: true));
    expect(
      await _failureOf(tester.expectOnMotionClock(clock, 'straying')),
      contains('another clock'),
    );
  });

  testWidgets('settleMotion fails at once, naming runMotionClock, when the '
      "binding's clock is a manual one with motion on its way", (
    tester,
  ) async {
    final clock = MotionClock.instance = ManualMotionClock();
    final opacity = MotionValue<double>(0);
    await tester.pumpWidget(
      _app(
        MotionTransition(
          opacity: opacity,
          child: const SizedBox.square(dimension: 50),
        ),
      ),
    );
    opacity.animate(clock.now, 1, animation: const Spring.response(0.3));
    expect(
      await _failureOf(tester.settleMotion(timeout: glassPumpStep * 4)),
      contains('runMotionClock'),
    );
  });

  testWidgets('settleMotion fails, naming runMotionClock, when the tree '
      'moves on the manual clock of a scope that nothing ran', (tester) async {
    final clock = ManualMotionClock();
    final offset = MotionValue(Offset.zero, clock: clock);
    await tester.pumpWidget(
      MotionClockScope(
        clock: clock,
        child: _app(
          MotionTransition(
            offset: offset,
            child: const SizedBox.square(dimension: 50),
          ),
        ),
      ),
    );
    withAnimation(
      const TimingCurve.linear(duration: 1),
      () => offset.target = const Offset(100, 0),
    );
    expect(
      await _failureOf(tester.settleMotion()),
      contains('runMotionClock'),
    );
  });

  testWidgets('runMotionClock steps the frames of the clock it runs, to the '
      'end of the frame its duration ends in', (tester) async {
    for (final (rate, duration, frames) in [
      (120.0, const Duration(milliseconds: 5), 1),
      (60.0, const Duration(milliseconds: 5), 1),
      (120.0, const Duration(milliseconds: 16), 2),
      (120.0, const Duration(microseconds: 16667), 2),
      (120.0, const Duration(milliseconds: 500), 60),
    ]) {
      final clock = ManualMotionClock(frameRate: rate);
      await tester.runMotionClock(clock, duration);
      expect(
        clock.now,
        closeTo(frames / rate, 1e-9),
        reason: '$duration at $rate Hz',
      );
    }
  });

  testWidgets('settleMotion waits out a tap that waits to tell itself from '
      'a double tap', (tester) async {
    final heard = <String>[];
    final interactions = [
      TapInteraction(
        count: 2,
        onTap: (_, _) => heard.add('two'),
      ).exclusively(TapInteraction(onTap: (_, _) => heard.add('one'))),
    ];
    await tester.pumpWidget(
      _app(
        InputRegion(
          interactions: interactions,
          child: const SizedBox.square(key: Key('taps'), dimension: 50),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('taps')));
    await tester.settleMotion();
    expect(heard, ['one']);
  });
}

/// Turns [child] for as long as it is there, or runs on with nothing to show
/// for it.
class const _Turning({final Widget? child}) extends StatefulWidget {
  @override
  State<_Turning> createState() => _TurningState();
}

class _TurningState()
    extends State<_Turning>
    with SingleTickerProviderStateMixin {
  late final _turns = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  );

  @override
  void initState() {
    super.initState();
    unawaited(_turns.repeat());
  }

  @override
  void dispose() {
    _turns.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => switch (widget.child) {
    final child? => RotationTransition(turns: _turns, child: child),
    null => const SizedBox.expand(),
  };
}

final class _Held() extends Motion {
  @override
  bool get holds => true;
}
