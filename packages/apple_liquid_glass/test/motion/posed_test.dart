import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/described.dart';
import 'fixtures/frames.dart';

const _down = MotionPose(offset: Offset(0, 100), scale: 0.5, opacity: 0.5);
const _child = Key('child');

Widget _posed(
  MotionPose pose, {
  MotionPose? from,
  MotionAnimation animation = Spring.smooth,
  double delay = 0,
  bool reduceMotion = false,
  bool tickers = true,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: MotionTraitsOverride(
    reduceMotion: reduceMotion,
    child: TickerMode(
      enabled: tickers,
      child: Align(
        alignment: Alignment.topLeft,
        child: MotionPosed(
          pose: pose,
          from: from,
          animation: animation,
          delay: delay,
          child: const SizedBox.square(key: _child, dimension: 40),
        ),
      ),
    ),
  ),
);

double _centerY(WidgetTester tester) => tester.getCenter(find.byKey(_child)).dy;

double _opacity(WidgetTester tester) {
  final layer =
      tester.renderObject(find.byType(MotionTransition)).debugLayer!
          as MotionTransitionLayer;
  return (layer.alpha ?? 255) / 255;
}

void main() {
  testWidgets('it stands in its first pose, and a build with another one '
      'moves it there without building in between', (tester) async {
    await tester.pumpWidget(_posed(MotionPose.identity));
    expect(_centerY(tester), 20);
    await tester.pump();
    expect(await framesDrawn(tester), 0);

    await tester.pumpWidget(_posed(_down));
    expect(_centerY(tester), closeTo(20, 1));
    final rebuilt = <Widget>[];
    debugOnRebuildDirtyWidget = (element, _) => rebuilt.add(element.widget);
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    await pumpFrames(tester, 8);
    expect(_centerY(tester), inExclusiveRange(30, 115));
    await untilRest(tester);
    debugOnRebuildDirtyWidget = null;
    expect(rebuilt, isEmpty);
    expect(_centerY(tester), closeTo(120, 0.2));
    expect(tester.getSize(find.byKey(_child)), const Size(40, 40));
  });

  testWidgets('a change on the way keeps the speed it has', (tester) async {
    await tester.pumpWidget(_posed(MotionPose.identity));
    await tester.pumpWidget(_posed(_down));
    await pumpFrames(tester, 7);
    final before = _centerY(tester);
    await tester.pump(frame);
    final at = _centerY(tester);
    await tester.pumpWidget(_posed(MotionPose.identity));
    expect(_centerY(tester), closeTo(at, 0.01));
    await tester.pump(frame);
    expect(_centerY(tester) - at, greaterThan((at - before) / 2));
  });

  testWidgets('a build with the same pose changes nothing', (tester) async {
    await tester.pumpWidget(_posed(_down));
    await tester.pumpWidget(_posed(_down, animation: Spring.bouncy));
    expect(await framesDrawn(tester), 0);
  });

  testWidgets('it moves on the animation the change was made in', (
    tester,
  ) async {
    late StateSetter set;
    var pose = MotionPose.identity;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          set = setState;
          return _posed(pose);
        },
      ),
    );
    withSpring(const Spring(duration: 5), () => set(() => pose = _down));
    await tester.pump();
    await pumpFrames(tester, 12);
    expect(_centerY(tester), lessThan(35));
    withoutAnimation(() => set(() => pose = MotionPose.identity));
    await tester.pump();
    expect(_centerY(tester), 20);
  });

  testWidgets('with a from it enters, after its delay', (tester) async {
    await tester.pumpWidget(
      _posed(MotionPose.identity, from: _down, delay: 0.2),
    );
    expect(_centerY(tester), 120);
    await pumpFrames(tester, 10);
    expect(_centerY(tester), 120);
    await pumpFrames(tester, 10);
    expect(_centerY(tester), lessThan(115));
    await untilRest(tester);
    expect(_centerY(tester), closeTo(20, 0.2));
  });

  testWidgets('under the Reduce Motion of its place it stands in the new '
      'pose at once and only fades', (tester) async {
    await tester.pumpWidget(_posed(MotionPose.identity, reduceMotion: true));
    await tester.pumpWidget(_posed(_down, reduceMotion: true));
    expect(_centerY(tester), 120);
    expect(_opacity(tester), closeTo(1, 0.02));
    await pumpFrames(tester, 8);
    expect(_centerY(tester), 120);
    expect(_opacity(tester), inExclusiveRange(0.5, 0.95));
    await untilRest(tester);
    expect(_opacity(tester), closeTo(0.5, 0.01));
  });

  testWidgets('an entrance under Reduce Motion fades in at its place', (
    tester,
  ) async {
    await tester.pumpWidget(
      _posed(
        MotionPose.identity,
        from: const MotionPose(offset: Offset(0, 50), opacity: 0),
        reduceMotion: true,
      ),
    );
    expect(_centerY(tester), 20);
    expect(_opacity(tester), 0);
    await untilRest(tester);
    expect(_opacity(tester), 1);
  });

  testWidgets('under a muted TickerMode it asks for no frames, and gets there '
      'once shown', (tester) async {
    await tester.pumpWidget(_posed(MotionPose.identity, tickers: false));
    await tester.pumpWidget(_posed(_down, tickers: false));
    expect(await framesDrawn(tester), 0);
    await tester.pumpWidget(_posed(_down));
    await untilRest(tester);
    expect(_centerY(tester), closeTo(120, 0.2));
  });

  test('describes itself', () {
    expect(
      described(const MotionPosed(pose: _down, delay: 1)).join('\n'),
      allOf(contains('pose: $_down'), contains('delay: 1.0')),
    );
  });
}
