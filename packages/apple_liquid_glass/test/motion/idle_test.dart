import 'dart:math' as math;

import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/described.dart';
import 'fixtures/frames.dart';

const _drift = MotionKeyframes<MotionPose>(
  duration: 1,
  autoreverses: true,
  stops: [
    KeyframeStop(0, MotionPose.identity),
    KeyframeStop(1, MotionPose(offset: Offset(0, 100), opacity: 0.5)),
  ],
);
const _spin = MotionKeyframes<MotionPose>(
  duration: 1,
  stops: [
    KeyframeStop(0, MotionPose.identity),
    KeyframeStop(1, MotionPose(rotation: 2 * math.pi)),
  ],
);

Widget _idle({
  bool active = true,
  MotionKeyframes<MotionPose> keyframes = _drift,
  bool reduceMotion = false,
  double top = 0,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: MotionTraitsOverride(
    reduceMotion: reduceMotion,
    child: Stack(
      children: [
        Positioned(
          left: 0,
          top: top,
          child: MotionIdle(
            active: active,
            keyframes: keyframes,
            child: const SizedBox.square(key: Key('child'), dimension: 20),
          ),
        ),
      ],
    ),
  ),
);

MotionTransitionLayer _layer(WidgetTester tester) =>
    tester.renderObject(find.byType(MotionTransition)).debugLayer!
        as MotionTransitionLayer;

double _down(WidgetTester tester) =>
    tester.getCenter(find.byKey(const Key('child'))).dy - 10;

double _rotation(WidgetTester tester) {
  final total = _layer(tester).total;
  return math.atan2(total.entry(1, 0), total.entry(0, 0));
}

void main() {
  testWidgets('it goes back and forth for as long as it is active, though '
      'its keyframes play once, and builds nothing', (tester) async {
    await tester.pumpWidget(_idle());
    await tester.pump(frame);
    expect(_down(tester), closeTo(1.6, 0.1));
    final rebuilt = <Widget>[];
    debugOnRebuildDirtyWidget = (element, _) => rebuilt.add(element.widget);
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    await tester.pump(const Duration(milliseconds: 984));
    expect(_down(tester), closeTo(100, 0.5));
    await tester.pump(const Duration(milliseconds: 500));
    expect(_down(tester), closeTo(50, 0.5));
    await tester.pump(const Duration(milliseconds: 4500));
    expect(_down(tester), closeTo(0, 0.5));
    debugOnRebuildDirtyWidget = null;
    expect(rebuilt, isEmpty);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('it eases to rest from where it is, asks for no more frames, '
      'and starts from rest again', (tester) async {
    await tester.pumpWidget(_idle());
    await tester.pump(const Duration(milliseconds: 700));
    final at = _down(tester);
    expect(at, closeTo(70, 0.5));
    await tester.pumpWidget(_idle(active: false));
    expect(_down(tester), closeTo(at, 0.5));
    await tester.pump(frame);
    expect(_down(tester), closeTo(at, 5));
    await untilRest(tester);
    expect(_down(tester), 0);
    expect(await framesDrawn(tester), 0);

    await tester.pumpWidget(_idle());
    await tester.pump(frame);
    expect(_down(tester), lessThan(2));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('given other keyframes it goes on with them from their start', (
    tester,
  ) async {
    const rise = MotionKeyframes<MotionPose>(
      duration: 1,
      autoreverses: true,
      stops: [
        KeyframeStop(0, MotionPose.identity),
        KeyframeStop(1, MotionPose(offset: Offset(0, -100))),
      ],
    );
    await tester.pumpWidget(_idle());
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pumpWidget(_idle(keyframes: rise));
    expect(_down(tester), closeTo(0, 0.5));
    await tester.pump(const Duration(milliseconds: 250));
    expect(_down(tester), closeTo(-25, 0.5));
    await tester.pump(const Duration(milliseconds: 1000));
    expect(_down(tester), closeTo(-75, 0.5));

    // A turn already behind it does not count among the new ones.
    await tester.pumpWidget(_idle(keyframes: _spin));
    await tester.pump(const Duration(milliseconds: 2100));
    await tester.pumpWidget(_idle(keyframes: _drift));
    await tester.pumpWidget(_idle(keyframes: _spin));
    await tester.pump(const Duration(milliseconds: 250));
    expect(_rotation(tester), closeTo(math.pi / 2, 0.02));
    await tester.pumpWidget(_idle(active: false, keyframes: _spin));
    await tester.pump(const Duration(milliseconds: 100));
    expect(_rotation(tester), inExclusiveRange(0, math.pi / 2));
    await untilRest(tester);
    expect(_rotation(tester), closeTo(0, 1e-6));
    expect(await framesDrawn(tester), 0);
  });

  testWidgets('inactive from the start it asks for no frames', (tester) async {
    await tester.pumpWidget(_idle(active: false));
    await tester.pump();
    expect(await framesDrawn(tester), 0);
  });

  testWidgets('a whole turn goes on and on, and rests at the nearest one', (
    tester,
  ) async {
    await tester.pumpWidget(_idle(keyframes: _spin));
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 1900));
    expect(_rotation(tester), closeTo(-0.2 * math.pi, 0.02));
    await tester.pumpWidget(_idle(keyframes: _spin, active: false));
    var last = _rotation(tester);
    var most = 0.0;
    while (tester.binding.hasScheduledFrame) {
      await tester.pump(frame);
      final now = _rotation(tester);
      most = math.max(most, (now - last).abs());
      last = now;
    }
    expect(most, lessThan(0.2));
    expect(last, 0);
  });

  testWidgets('off the screen it asks for no frames', (tester) async {
    await tester.pumpWidget(_idle(top: 2000));
    await pumpFrames(tester, 4);
    expect(await framesDrawn(tester), 0);
    await tester.pumpWidget(_idle());
    await pumpFrames(tester, 4);
    expect(await framesDrawn(tester, count: 10), 10);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('under Reduce Motion it wears the opacity alone', (tester) async {
    await tester.pumpWidget(_idle(reduceMotion: true));
    await tester.pump(const Duration(seconds: 1));
    expect(_down(tester), 0);
    expect(_layer(tester).alpha, closeTo(128, 2));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('it says that keyframes which do not close would jump', (
    tester,
  ) async {
    await tester.pumpWidget(
      _idle(
        keyframes: const MotionKeyframes(
          duration: 1,
          stops: [
            KeyframeStop(0, MotionPose.identity),
            KeyframeStop(1, MotionPose(scale: 2)),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isFlutterError);
  });

  test('describes itself', () {
    expect(
      described(const MotionIdle(keyframes: _drift, active: false)).join('\n'),
      allOf(contains('keyframes'), contains('at rest')),
    );
  });
}
