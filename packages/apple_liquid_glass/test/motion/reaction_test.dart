import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/described.dart';
import 'fixtures/frames.dart';

const _child = Key('child');
const _nudge = MotionKeyframes<MotionPose>(
  duration: 0.4,
  stops: [
    KeyframeStop(0, MotionPose.identity),
    KeyframeStop(0.5, MotionPose(offset: Offset(40, 0), opacity: 0.5)),
    KeyframeStop(1, MotionPose.identity),
  ],
);

final _haptics = MotionHapticRecorder();

Widget _around(
  Widget reaction, {
  bool reduceMotion = false,
  bool tickers = true,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: MotionTraitsOverride(
    reduceMotion: reduceMotion,
    child: TickerMode(
      enabled: tickers,
      child: MotionHapticScope(
        player: _haptics,
        child: Align(alignment: Alignment.topLeft, child: reaction),
      ),
    ),
  ),
);

Widget _nudged(
  int trigger, {
  MotionKeyframes<MotionPose> keyframes = _nudge,
  bool Function(int before, int now)? when,
}) => MotionReaction<int>.keyframes(
  trigger: trigger,
  keyframes: keyframes,
  when: when,
  haptic: MotionHaptic.error,
  child: const SizedBox.square(key: _child, dimension: 20),
);

double _left(WidgetTester tester) => tester.getTopLeft(find.byKey(_child)).dx;

int? _alpha(WidgetTester tester) =>
    (tester.renderObject(find.byType(MotionTransition)).debugLayer!
            as MotionTransitionLayer)
        .alpha;

void main() {
  setUp(_haptics.clear);

  testWidgets('a trigger that ticks quickly keeps no queue of effects', (
    tester,
  ) async {
    Widget ticked(int trigger) => _around(
      MotionReaction<int>(
        trigger: trigger,
        effect: const WiggleSymbolEffect(),
        child: const SizedBox.square(key: _child, dimension: 20),
      ),
    );
    for (var tick = 0; tick < 60; tick++) {
      await tester.pumpWidget(ticked(tick));
      await pumpFrames(tester, 1);
    }
    expect(tester.hasRunningAnimations, isTrue);
    final wiggle = const WiggleSymbolEffect().cycleDuration;
    await tester.pump(Duration(milliseconds: (wiggle * 3000).ceil()));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('the first build plays nothing, another trigger plays the '
      'movement once with its haptic, without building in between', (
    tester,
  ) async {
    await tester.pumpWidget(_around(_nudged(0)));
    await tester.pumpWidget(_around(_nudged(0)));
    await pumpFrames(tester, 5);
    expect(_left(tester), 0);
    expect(_haptics.played, isEmpty);

    await tester.pumpWidget(_around(_nudged(1)));
    expect(_haptics.played, [MotionHaptic.error]);
    final rebuilt = <Widget>[];
    debugOnRebuildDirtyWidget = (element, _) => rebuilt.add(element.widget);
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    await tester.pump(const Duration(milliseconds: 200));
    expect(_left(tester), closeTo(40, 0.5));
    await untilRest(tester);
    debugOnRebuildDirtyWidget = null;
    expect(rebuilt, isEmpty);
    expect(_left(tester), 0);
    expect(_haptics.played, hasLength(1));
  });

  testWidgets('a run during a run adds to it and cuts nothing off', (
    tester,
  ) async {
    await tester.pumpWidget(_around(_nudged(0)));
    await tester.pumpWidget(_around(_nudged(1)));
    await tester.pump(const Duration(milliseconds: 100));
    final at = _left(tester);
    expect(at, closeTo(20, 0.5));
    await tester.pumpWidget(_around(_nudged(2)));
    expect(_left(tester), at);
    await tester.pump(const Duration(milliseconds: 100));
    expect(_left(tester), closeTo(60, 0.5));
    // More than it can hold swing no wider.
    for (var i = 3; i < 9; i++) {
      await tester.pumpWidget(_around(_nudged(i)));
    }
    await tester.pump(const Duration(milliseconds: 200));
    expect(_left(tester), lessThan(65));
    await untilRest(tester);
    expect(_left(tester), 0);
  });

  testWidgets('when decides which changes play', (tester) async {
    bool up(int before, int now) => now > before;
    await tester.pumpWidget(_around(_nudged(5, when: up)));
    await tester.pumpWidget(_around(_nudged(4, when: up)));
    expect(_haptics.played, isEmpty);
    await tester.pumpWidget(_around(_nudged(6, when: up)));
    expect(_haptics.played, hasLength(1));
    await untilRest(tester);
  });

  testWidgets('under the Reduce Motion of its place it stays where it is, '
      'and wears the opacity', (tester) async {
    await tester.pumpWidget(_around(_nudged(0), reduceMotion: true));
    await tester.pumpWidget(_around(_nudged(1), reduceMotion: true));
    await tester.pump(const Duration(milliseconds: 200));
    expect(_left(tester), 0);
    expect(_alpha(tester), closeTo(128, 2));
    expect(_haptics.played, hasLength(1));
    await untilRest(tester);
    expect(_alpha(tester), isNull);
  });

  testWidgets('under a muted TickerMode a change plays nothing', (
    tester,
  ) async {
    await tester.pumpWidget(_around(_nudged(0), tickers: false));
    await tester.pumpWidget(_around(_nudged(1), tickers: false));
    expect(_haptics.played, isEmpty);
    await tester.pumpWidget(_around(_nudged(1)));
    await tester.pump(const Duration(milliseconds: 200));
    expect(_left(tester), 0);
  });

  testWidgets('it plays a ready effect', (tester) async {
    Widget liked({required bool liked}) => _around(
      MotionReaction(
        trigger: liked,
        effect: const WiggleSymbolEffect(),
        child: const SizedBox.square(key: _child, dimension: 20),
      ),
    );
    await tester.pumpWidget(liked(liked: false));
    await tester.pumpWidget(liked(liked: true));
    var widest = 0.0;
    for (var i = 0; i < 20; i++) {
      await tester.pump(frame);
      final left = _left(tester).abs();
      if (left > widest) widest = left;
    }
    expect(widest, greaterThan(0.5));
    await untilRest(tester);
    expect(_left(tester), 0);
  });

  testWidgets('it says what is wrong with a movement that does not end where '
      'it began, or not at all', (tester) async {
    for (final (reaction, message) in [
      (
        _nudged(
          0,
          keyframes: const MotionKeyframes(
            duration: 1,
            stops: [
              KeyframeStop(0, MotionPose.identity),
              KeyframeStop(1, MotionPose(scale: 2)),
            ],
          ),
        ),
        'end in',
      ),
      (
        _nudged(
          0,
          keyframes: const MotionKeyframes(
            duration: 1,
            repeatCount: double.infinity,
            stops: [KeyframeStop(0, MotionPose.identity)],
          ),
        ),
        'never end',
      ),
      (
        const MotionReaction(trigger: 0, effect: BreatheSymbolEffect()),
        'BreatheSymbolEffect',
      ),
    ]) {
      await tester.pumpWidget(_around(reaction));
      expect(
        tester.takeException(),
        isA<FlutterError>().having(
          (error) => error.message,
          'message',
          contains(message),
        ),
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  test('describes itself', () {
    expect(
      described(
        const MotionReaction(
          trigger: 3,
          effect: BounceSymbolEffect(),
          haptic: MotionHaptic.success,
        ),
      ).join('\n'),
      allOf(contains('trigger: 3'), contains('haptic: success')),
    );
  });
}
