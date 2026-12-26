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
  VoidCallback? onEnd,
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
          onEnd: onEnd,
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

  group('onEnd', () {
    const gone = MotionPose(opacity: 0);

    testWidgets('takes what has faded out of the tree', (tester) async {
      late StateSetter set;
      var (shown, there) = (true, true);
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            if (!there) return const SizedBox();
            return _posed(
              shown ? MotionPose.identity : gone,
              onEnd: () => setState(() => there = shown),
            );
          },
        ),
      );
      set(() => shown = false);
      await tester.pump();
      var opacity = 1.0;
      for (var i = 0; there && i < 120; i++) {
        opacity = _opacity(tester);
        await tester.pump(frame);
      }
      expect(there, isFalse);
      expect(opacity, lessThan(0.01));
      await tester.pump(frame);
      expect(find.byKey(_child), findsNothing);
      expect(await framesDrawn(tester), 0);
    });

    testWidgets('comes once a change, at its rest', (tester) async {
      var ends = 0;
      Widget at(MotionPose pose) => _posed(pose, onEnd: () => ends++);
      await tester.pumpWidget(at(MotionPose.identity));
      await untilRest(tester);
      expect(ends, 0, reason: 'nothing moved');

      await tester.pumpWidget(at(_down));
      await pumpFrames(tester, 8);
      expect(ends, 0);
      await untilRest(tester);
      expect(ends, 1);
      await tester.pumpWidget(at(_down));
      await untilRest(tester);
      expect(ends, 1, reason: 'the same pose moves nothing');
      await tester.pumpWidget(at(MotionPose.identity));
      await untilRest(tester);
      expect(ends, 2);
    });

    testWidgets('of a change that another one takes over is not heard', (
      tester,
    ) async {
      final heard = <String>[];
      await tester.pumpWidget(_posed(MotionPose.identity));
      await tester.pumpWidget(_posed(gone, onEnd: () => heard.add('gone')));
      await pumpFrames(tester, 5);
      await tester.pumpWidget(
        _posed(MotionPose.identity, onEnd: () => heard.add('back')),
      );
      await untilRest(tester);
      expect(heard, ['back']);
    });

    testWidgets('of a change turned around in the frame of its rest is not '
        'heard', (tester) async {
      late StateSetter set;
      var shown = true;
      final heard = <bool>[];
      Future<void> fade() async {
        await tester.pumpWidget(
          StatefulBuilder(
            key: UniqueKey(),
            builder: (context, setState) {
              set = setState;
              return _posed(
                shown ? MotionPose.identity : gone,
                onEnd: () => heard.add(shown),
              );
            },
          ),
        );
        set(() => shown = false);
        await tester.pump();
      }

      await fade();
      var frames = 0;
      for (; heard.isEmpty; frames++) {
        await tester.pump(frame);
      }
      heard.clear();
      shown = true;

      await fade();
      await pumpFrames(tester, frames - 1);
      set(() => shown = true);
      await tester.pump(frame);
      expect(_opacity(tester), 0);
      expect(heard, isEmpty);
      await untilRest(tester);
      expect(heard, [true]);
    });

    testWidgets('is that of the latest build', (tester) async {
      final heard = <String>[];
      await tester.pumpWidget(_posed(MotionPose.identity));
      await tester.pumpWidget(_posed(gone));
      await pumpFrames(tester, 5);
      await tester.pumpWidget(_posed(gone, onEnd: () => heard.add('first')));
      await pumpFrames(tester, 1);
      await tester.pumpWidget(_posed(gone, onEnd: () => heard.add('second')));
      await untilRest(tester);
      expect(heard, ['second']);
    });

    testWidgets('comes after an entrance and its delay', (tester) async {
      var ends = 0;
      await tester.pumpWidget(
        _posed(
          MotionPose.identity,
          from: gone,
          delay: 0.2,
          onEnd: () => ends++,
        ),
      );
      await pumpFrames(tester, 11);
      expect(ends, 0);
      await untilRest(tester);
      expect(ends, 1);
    });

    testWidgets('comes at once where nothing moves on the way, and may set '
        'the state', (tester) async {
      late StateSetter set;
      var pose = MotionPose.identity;
      var ends = 0;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            set = setState;
            return _posed(pose, onEnd: () => setState(() => ends++));
          },
        ),
      );
      withoutAnimation(() => set(() => pose = _down));
      await tester.pump();
      expect(ends, 1);
      await tester.pumpAndSettle();
      expect(ends, 1);
    });

    testWidgets('under Reduce Motion comes once the fade is over', (
      tester,
    ) async {
      var ends = 0;
      Widget at(MotionPose pose) =>
          _posed(pose, reduceMotion: true, onEnd: () => ends++);
      await tester.pumpWidget(at(MotionPose.identity));
      await tester.pumpWidget(at(gone));
      await pumpFrames(tester, 3);
      expect(ends, 0);
      await untilRest(tester);
      expect(ends, 1);
      expect(_opacity(tester), 0);
      await tester.pumpWidget(at(const MotionPose(scale: 2, opacity: 0)));
      expect(ends, 2, reason: 'a pose that does not fade stands there at once');
    });

    testWidgets('waits for a muted TickerMode, and asks for no frames there', (
      tester,
    ) async {
      var ends = 0;
      Widget at(MotionPose pose, {required bool tickers}) =>
          _posed(pose, tickers: tickers, onEnd: () => ends++);
      await tester.pumpWidget(at(MotionPose.identity, tickers: false));
      await tester.pumpWidget(at(gone, tickers: false));
      expect(await framesDrawn(tester), 0);
      await tester.pump(const Duration(seconds: 5));
      expect(ends, 0);
      await tester.pumpWidget(at(gone, tickers: true));
      await untilRest(tester);
      expect(ends, 1);
    });

    testWidgets('is not heard of one that left the tree on the way', (
      tester,
    ) async {
      var ends = 0;
      await tester.pumpWidget(_posed(MotionPose.identity));
      await tester.pumpWidget(_posed(gone, onEnd: () => ends++));
      await pumpFrames(tester, 5);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
      expect(ends, 0);
    });
  });

  test('describes itself', () {
    expect(
      described(const MotionPosed(pose: _down, delay: 1)).join('\n'),
      allOf(contains('pose: $_down'), contains('delay: 1.0')),
    );
  });
}
