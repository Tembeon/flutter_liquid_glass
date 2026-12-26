import 'dart:math' as math;

import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/described.dart';
import 'fixtures/frames.dart';

class const _Card({
  final MotionAnimation animation = Spring.smooth,
  final double width = 200,
  final bool tickers = true,
  final MotionTraits traits = const MotionTraits(),
  super.key,
}) extends StatefulWidget {
  @override
  State<_Card> createState() => _CardState();
}

class _CardState() extends State<_Card> {
  double height = 40;

  void open(double to) => setState(() => height = to);

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: MotionTraitsOverride(
      reduceMotion: widget.traits.reduceMotion,
      child: TickerMode(
        enabled: widget.tickers,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: widget.width,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MotionSize(
                  animation: widget.animation,
                  child: _Counted(height: height),
                ),
                const SizedBox(key: _below, height: 20),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

const _below = Key('below');
int _layouts = 0;

class const _Counted({required final double height})
    extends LeafRenderObjectWidget {
  @override
  _RenderCounted createRenderObject(BuildContext context) =>
      _RenderCounted(height);

  @override
  void updateRenderObject(BuildContext context, _RenderCounted renderObject) {
    renderObject.height = height;
  }
}

class _RenderCounted(var double _height) extends RenderBox {
  double get height => _height;
  set height(double value) {
    _height = value;
    markNeedsLayout();
  }

  // As tall as a text that wraps: taller where it is narrower.
  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    Size(constraints.maxWidth, _height * 200 / constraints.maxWidth),
  );

  @override
  void performLayout() {
    _layouts++;
    size = getDryLayout(constraints);
  }
}

double _belowAt(WidgetTester tester) =>
    tester.getTopLeft(find.byKey(_below)).dy;

_CardState _card(WidgetTester tester) => tester.state(find.byType(_Card));

void main() {
  testWidgets('what stands below moves along with a change, which lays the '
      'child out once and builds nothing', (tester) async {
    await tester.pumpWidget(const _Card());
    expect(_belowAt(tester), 40);

    _card(tester).open(140);
    _layouts = 0;
    await tester.pump();
    expect(_belowAt(tester), 40);
    final rebuilt = <Widget>[];
    debugOnRebuildDirtyWidget = (element, _) => rebuilt.add(element.widget);
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    var last = 40.0;
    for (var i = 0; i < 10; i++) {
      await tester.pump(frame);
      expect(_belowAt(tester), greaterThan(last));
      last = _belowAt(tester);
    }
    expect(last, lessThan(140));
    await untilRest(tester);
    debugOnRebuildDirtyWidget = null;
    expect(rebuilt, isEmpty);
    expect(_belowAt(tester), closeTo(140, 0.2));
    expect(_layouts, 1);
  });

  group('a child whose size moves by itself', () {
    const inner = Key('inner');
    double heightOf(WidgetTester tester) =>
        tester.getSize(find.byKey(inner)).height;

    Widget over(Widget child) => Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 200,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MotionSize(child: child),
              const SizedBox(key: _below, height: 20),
            ],
          ),
        ),
      ),
    );

    // The box is never further than [within] behind its child on the way.
    Future<void> trails(
      WidgetTester tester,
      double to, {
      required double within,
    }) async {
      var behind = 0.0;
      var moved = 0;
      for (var i = 0; i < 90; i++) {
        final child = heightOf(tester);
        await tester.pump(frame);
        if (heightOf(tester) != child) moved++;
        behind = math.max(behind, (heightOf(tester) - _belowAt(tester)).abs());
      }
      expect(moved, greaterThan(10));
      expect(behind, lessThan(within));
      await untilRest(tester);
      expect(heightOf(tester), closeTo(to, 0.2));
      expect(_belowAt(tester), closeTo(to, 0.2));
      expect(await framesDrawn(tester), 0);
    }

    for (final (name, spring) in [
      ('smooth', Spring.smooth),
      ('quick', Spring.snappy),
      ('bouncy', Spring.bouncy),
    ]) {
      testWidgets('takes the box along, on a $name spring', (tester) async {
        final height = MotionValue<double>(40, converter: .length);
        await tester.pumpWidget(
          over(
            MotionTransition(
              key: inner,
              height: height,
              child: const SizedBox(height: 40),
            ),
          ),
        );
        withSpring(spring, () => height.target = 240);
        await trails(tester, 240, within: 10);
        withSpring(spring, () => height.target = 40);
        await trails(tester, 40, within: 10);
      });
    }

    testWidgets('takes the box along, one MotionSize in another', (
      tester,
    ) async {
      Widget nested(double height) => over(
        MotionSize(
          key: inner,
          child: SizedBox(height: height),
        ),
      );
      await tester.pumpWidget(nested(40));
      await tester.pumpWidget(nested(240));
      await trails(tester, 240, within: 10);
    });

    testWidgets('takes the box along where each frame builds it', (
      tester,
    ) async {
      Widget built(double height) => over(
        AnimatedContainer(
          key: inner,
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeInOut,
          height: height,
        ),
      );
      await tester.pumpWidget(built(40));
      await tester.pumpWidget(built(240));
      await trails(tester, 240, within: 3);
    });

    // The most a frame moves the box by on the way to 300, round a row that
    // goes from 40 to 100 on a spring of its own and content that takes its
    // height at once. An act is the row setting out, that height, or how many
    // frames go by.
    Future<double> longestStep(WidgetTester tester, List<Object> acts) async {
      final height = MotionValue<double>(40, converter: .length);
      Widget card(double more) => over(
        Column(
          key: inner,
          mainAxisSize: MainAxisSize.min,
          children: [
            MotionTransition(height: height, child: const SizedBox(height: 40)),
            SizedBox(height: more),
          ],
        ),
      );
      await tester.pumpWidget(card(0));
      var (last, longest) = (_belowAt(tester), 0.0);
      Future<void> next([Widget? card]) async {
        await (card == null
            ? tester.pump(frame)
            : tester.pumpWidget(card, duration: frame));
        longest = math.max(longest, (_belowAt(tester) - last).abs());
        last = _belowAt(tester);
      }

      for (final act in acts) {
        switch (act) {
          case #rowMoves:
            withSpring(Spring.smooth, () => height.target = 100);
          case final double more:
            await next(card(more));
          case final int frames:
            for (var i = 0; i < frames; i++) {
              await next();
            }
        }
      }
      for (var i = 0; i < 60; i++) {
        await next();
      }
      await untilRest(tester);
      expect(_belowAt(tester), closeTo(300, 0.2));
      return longest;
    }

    for (final (name, acts) in <(String, List<Object>)>[
      ('well before it', [200.0, 4, #rowMoves]),
      ('a frame before it', [200.0, 1, #rowMoves]),
      ('as it sets out', [#rowMoves, 200.0]),
      ('a frame after that', [#rowMoves, 1, 200.0]),
      ('two frames after that', [#rowMoves, 2, 200.0]),
      ('three frames after that', [#rowMoves, 3, 200.0]),
      ('in the middle of it', [#rowMoves, 8, 200.0]),
      ('as it sets out and in its middle', [#rowMoves, 80.0, 6, 200.0]),
    ]) {
      testWidgets('leaves a change of the app its way: $name', (tester) async {
        expect(await longestStep(tester, acts), lessThan(25));
      });
    }
  });

  for (final changes in [2, 3, 4, 8]) {
    testWidgets('$changes changes in as many frames make no jump', (
      tester,
    ) async {
      await tester.pumpWidget(const _Card());
      var last = 40.0;
      var step = 0.0;
      for (var i = 0; i < 60; i++) {
        if (i < changes) _card(tester).open(40 + 44.0 * (i + 1));
        await tester.pump(frame);
        final next = _belowAt(tester) - last;
        // At most a millimeter at once, then twice the step before it, and
        // what it slides beside that.
        expect(next, lessThan(2.2 * math.max(step, 7)));
        expect(next, greaterThanOrEqualTo(-0.01));
        last = _belowAt(tester);
        step = next;
      }
      await untilRest(tester);
      expect(_belowAt(tester), closeTo(40 + 44.0 * changes, 0.2));
    });
  }

  testWidgets('asked for its size it tells the one it shows, and under other '
      "constraints its child's", (tester) async {
    await tester.pumpWidget(const _Card());
    _card(tester).open(140);
    await tester.pump();
    await pumpFrames(tester, 6);
    final box = tester.renderObject<RenderBox>(find.byType(MotionSize));
    expect(box.size.height, inExclusiveRange(40, 140));
    expect(box.getDryLayout(box.constraints), box.size);
    expect(
      box.getDryLayout(const BoxConstraints(maxWidth: 100)),
      const Size(100, 280),
    );
  });

  testWidgets('a change on the way carries on at the speed it has', (
    tester,
  ) async {
    await tester.pumpWidget(const _Card());
    _card(tester).open(140);
    await tester.pump();
    await pumpFrames(tester, 6);
    final before = _belowAt(tester);
    await tester.pump(frame);
    final at = _belowAt(tester);
    _card(tester).open(40);
    await tester.pump();
    expect(_belowAt(tester), at);
    await tester.pump(frame);
    expect(_belowAt(tester) - at, greaterThan((at - before) / 2));
    await untilRest(tester);
    expect(_belowAt(tester), closeTo(40, 0.2));
  });

  testWidgets('a change moves on the spring it was made in, and jumps in '
      'withoutAnimation', (tester) async {
    await tester.pumpWidget(const _Card());
    withSpring(const Spring(duration: 5), () => _card(tester).open(140));
    await tester.pump();
    await pumpFrames(tester, 20);
    expect(_belowAt(tester), lessThan(60));
    withoutAnimation(() => _card(tester).open(90));
    await tester.pump();
    expect(_belowAt(tester), 90);
  });

  testWidgets('a new width from outside gives the new height at once', (
    tester,
  ) async {
    await tester.pumpWidget(const _Card());
    await tester.pumpWidget(const _Card(width: 100));
    expect(_belowAt(tester), 80);
    expect(await framesDrawn(tester), 0);
  });

  testWidgets('under a muted TickerMode a change jumps', (tester) async {
    await tester.pumpWidget(const _Card(tickers: false));
    _card(tester).open(140);
    await tester.pump();
    expect(_belowAt(tester), 140);
  });

  testWidgets('it moves on the reduced animation under the Reduce Motion of '
      'its place', (tester) async {
    const animation = Spring(duration: 5, reduced: Spring.immediate);
    for (final reduceMotion in [true, false]) {
      await tester.pumpWidget(
        _Card(
          key: ValueKey(reduceMotion),
          animation: animation,
          traits: MotionTraits(reduceMotion: reduceMotion),
        ),
      );
      _card(tester).open(140);
      await tester.pump();
      expect(_belowAt(tester), reduceMotion ? 140 : 40);
    }
  });

  testWidgets('an overshoot below nothing shows nothing', (tester) async {
    await tester.pumpWidget(
      const _Card(animation: Spring(duration: 0.3, bounce: 0.7)),
    );
    _card(tester).open(0);
    for (var i = 0; i < 40; i++) {
      await tester.pump(frame);
      expect(_belowAt(tester), greaterThanOrEqualTo(0));
    }
    await untilRest(tester);
  });

  testWidgets('it clips its child on the way down too, where the child still '
      'draws what leaves it, and not at rest', (tester) async {
    await tester.pumpWidget(const _Card());
    final box = tester.renderObject(find.byType(MotionSize));
    bool clips() => box.describeApproximatePaintClip(box) != null;
    expect(clips(), isFalse);
    for (final to in <double>[140, 40]) {
      _card(tester).open(to);
      await tester.pump();
      await pumpFrames(tester, 3);
      expect(clips(), isTrue);
      await untilRest(tester);
      expect(clips(), isFalse);
    }
  });

  testWidgets('on its way it draws its child where its alignment and its clip '
      'say now', (tester) async {
    const child = Key('child');
    Widget sized(double height, AlignmentGeometry alignment, Clip clip) =>
        Directionality(
          textDirection: TextDirection.ltr,
          child: Align(
            alignment: Alignment.topLeft,
            child: MotionSize(
              alignment: alignment,
              clipBehavior: clip,
              child: SizedBox(
                key: child,
                width: 60,
                height: height,
                child: const ColoredBox(color: Color(0xFF2060FF)),
              ),
            ),
          ),
        );
    await tester.pumpWidget(sized(40, Alignment.topCenter, Clip.hardEdge));
    await tester.pumpWidget(sized(140, Alignment.topCenter, Clip.hardEdge));
    await pumpFrames(tester, 6);
    Rect shown() => tester.getRect(find.byType(MotionSize));
    expect(shown().height, inExclusiveRange(40, 140));
    expect(tester.getRect(find.byKey(child)).top, 0);
    final clipped = paints
      ..clipRect(rect: shown())
      ..rect(rect: const Rect.fromLTWH(0, 0, 60, 140));
    expect(find.byType(MotionSize), clipped);

    await tester.pumpWidget(sized(140, Alignment.bottomCenter, Clip.none));
    expect(shown().height, inExclusiveRange(40, 140));
    expect(tester.getRect(find.byKey(child)).bottom, shown().bottom);
    expect(
      find.byType(MotionSize),
      paints..rect(rect: Rect.fromLTWH(0, shown().bottom - 140, 60, 140)),
    );
    expect(find.byType(MotionSize), isNot(paints..clipRect()));
    await untilRest(tester);
    expect(shown().height, closeTo(140, 0.2));
  });

  testWidgets('a column around it measures the size it shows', (tester) async {
    await tester.pumpWidget(const _Card());
    _card(tester).open(140);
    await tester.pump();
    await pumpFrames(tester, 5);
    final box = tester.renderObject<RenderBox>(find.byType(MotionSize));
    expect(box.getDryLayout(box.constraints), box.size);
  });

  test('describes itself', () {
    expect(
      described(const MotionSize(animation: Spring.snappy)).join('\n'),
      allOf(
        contains('animation: ${Spring.snappy}'),
        contains('alignment: Alignment.topCenter'),
        contains('clipBehavior: hardEdge'),
      ),
    );
  });
}
