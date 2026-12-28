// A sheet shown from another that floats, and shorter than it: the lower one
// draws in to the height of the upper one as that comes in, so that nothing of
// it is left to vanish as it hides, and grows back as the upper one leaves
// (measured on the iOS 27.3 simulator, a 402 x 874 phone).
import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _mediumAndLarge = [GlassSheetDetent.medium, GlassSheetDetent.large];

final class _Sheet() {
  final controller = GlassSheetController();
  final content = GlobalKey();

  /// What another sheet can zoom out of.
  final source = MotionSource();

  void show(
    BuildContext context,
    List<GlassSheetDetent> detents, {
    GlassSheetDetent? at,
    MotionSource? from,
  }) {
    unawaited(
      showGlassSheet<void>(
        context: context,
        controller: controller,
        detents: detents,
        initialDetent: at ?? detents.first,
        source: from,
        builder: (_) => SizedBox.expand(
          key: content,
          child: Align(
            alignment: Alignment.topCenter,
            child: GlassZoomSource(
              source: source,
              child: const SizedBox.square(dimension: 60),
            ),
          ),
        ),
      ),
    );
  }

  BuildContext get context => content.currentContext!;

  // The sheet as it is laid out, and what draws it in its place.
  (RenderBox sheet, RenderObject place) _found() {
    var node = context.findRenderObject()!;
    while (node.parent!.runtimeType.toString() != '_RenderSheetBox') {
      node = node.parent!;
    }
    return (node as RenderBox, node.parent!);
  }

  Rect drawn() {
    final (sheet, _) = _found();
    return MatrixUtils.transformRect(
      sheet.getTransformTo(null),
      Offset.zero & sheet.size,
    );
  }

  bool get hides => paintsNothing.matches(_found().$2, <Object?, Object?>{});

  void close() => Navigator.of(context).pop();
}

Future<_Sheet> _lower(
  WidgetTester tester, {
  List<GlassSheetDetent> detents = _mediumAndLarge,
  GlassSheetDetent? at,
  bool reduceMotion = false,
}) async {
  final navigator = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    GlassTestApp(
      navigatorKey: navigator,
      traits: GlassTraitsOverrideData(reduceMotion: reduceMotion),
      home: const SizedBox(),
    ),
  );
  final lower = _Sheet()..show(navigator.currentContext!, detents, at: at);
  await tester.settleMotion();
  return lower;
}

const _medium = Rect.fromLTRB(8, 415, 394, 866);

void main() {
  for (final (height, top) in const [
    (200.0, 641),
    (260.0, 584),
    (300.0, 545),
  ]) {
    for (final reduceMotion in const [false, true]) {
      testWidgets('a medium sheet draws in to one of ${height.round()} points '
          'over it and grows back as it leaves'
          '${reduceMotion ? ', Reduce Motion' : ''}', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        final lower = await _lower(tester, reduceMotion: reduceMotion);
        expect(lower.drawn(), rectMoreOrLessEquals(_medium, epsilon: 0.5));

        final upper = _Sheet()
          ..show(lower.context, [GlassSheetDetent.height(height)]);
        var last = lower.drawn();
        while (!lower.hides) {
          await tester.pump(glassPumpStep);
          final now = lower.drawn();
          expect(now.top, greaterThanOrEqualTo(last.top - 0.01));
          expect(now.top - last.top, lessThan(40));
          expect(now.bottom, moreOrLessEquals(866, epsilon: 0.01));
          last = now;
        }
        final rest = upper.drawn();
        expect(rest.top, moreOrLessEquals(top.toDouble(), epsilon: 1));
        expect(last, rectMoreOrLessEquals(rest, epsilon: 0.5));

        upper.close();
        while (lower.hides) {
          await tester.pump(glassPumpStep);
        }
        expect(lower.drawn().top, moreOrLessEquals(rest.top, epsilon: 12));
        last = lower.drawn();
        for (var frame = 0; frame < 90; frame++) {
          await tester.pump(glassPumpStep);
          final now = lower.drawn();
          expect(now.top, lessThanOrEqualTo(last.top + 0.01));
          expect(last.top - now.top, lessThan(40));
          last = now;
        }
        expect(last, rectMoreOrLessEquals(_medium, epsilon: 0.5));
      });
    }
  }

  testWidgets('it goes with the way of the upper one, back too', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final lower = await _lower(tester);
    final own = lower.drawn().top;
    final upper = _Sheet()
      ..show(lower.context, const [GlassSheetDetent.height(260)]);
    await tester.pump(glassPumpStep);
    await tester.pump(glassPumpStep);
    void inStep(int frame, double rest) {
      final way = (874 - upper.drawn().top) / (874 - rest);
      expect(
        lower.drawn().top,
        moreOrLessEquals(own + (rest - own) * way, epsilon: 1),
        reason: 'frame $frame',
      );
    }

    for (var frame = 0; frame < 8; frame++) {
      await tester.pump(glassPumpStep);
      inStep(frame, 584);
    }
    upper.close();
    for (var frame = 0; frame < 8; frame++) {
      await tester.pump(glassPumpStep);
      inStep(frame, 584);
    }
    await tester.settleMotion();
    expect(lower.drawn(), rectMoreOrLessEquals(_medium, epsilon: 0.5));
  });

  testWidgets('a large one stays as it is under a shorter one', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final lower = await _lower(tester, at: GlassSheetDetent.large);
    final rest = lower.drawn();
    final upper = _Sheet()
      ..show(lower.context, const [GlassSheetDetent.height(260)]);
    for (var frame = 0; frame < 90; frame++) {
      await tester.pump(glassPumpStep);
      expect(lower.drawn(), rest, reason: 'frame $frame');
      expect(lower.hides, isFalse, reason: 'frame $frame');
    }
    upper.close();
    for (var frame = 0; frame < 90; frame++) {
      await tester.pump(glassPumpStep);
      expect(lower.drawn(), rest, reason: 'frame $frame');
    }
  });

  testWidgets('one under a sheet as tall or taller stays as it is', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final lower = await _lower(
      tester,
      detents: const [GlassSheetDetent.height(260)],
    );
    final rest = lower.drawn();
    for (final detents in const [
      [GlassSheetDetent.height(260)],
      _mediumAndLarge,
      [GlassSheetDetent.large],
    ]) {
      final upper = _Sheet()..show(lower.context, detents);
      for (var frame = 0; frame < 90; frame++) {
        await tester.pump(glassPumpStep);
        expect(lower.drawn(), rest, reason: '$detents, frame $frame');
      }
      upper.close();
      for (var frame = 0; frame < 90; frame++) {
        await tester.pump(glassPumpStep);
        expect(lower.drawn(), rest, reason: '$detents, frame $frame');
      }
    }
  });

  testWidgets('nothing of it is beside a capsule as it hides', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final lower = await _lower(tester);
    final upper = _Sheet()
      ..show(lower.context, const [GlassSheetDetent.height(70)]);
    var last = lower.drawn();
    while (!lower.hides) {
      await tester.pump(glassPumpStep);
      last = lower.drawn();
    }
    expect(last, rectMoreOrLessEquals(upper.drawn(), epsilon: 0.5));
    upper.close();
    await tester.settleMotion();
    expect(lower.drawn(), rectMoreOrLessEquals(_medium, epsilon: 0.5));
  });

  testWidgets('it jumps nowhere as the upper one is caught, changes its '
      'detent and gives way to another', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final lower = await _lower(tester);
    var last = lower.drawn();
    var wasHidden = false;
    Future<void> step(String at) async {
      await tester.pump(glassPumpStep);
      final now = lower.drawn();
      final hidden = lower.hides;
      if (!hidden && !wasHidden) {
        final moved = [
          now.top - last.top,
          now.bottom - last.bottom,
          now.left - last.left,
        ].map((by) => by.abs()).reduce(math.max);
        expect(moved, lessThan(40), reason: at);
      }
      last = now;
      wasHidden = hidden;
    }

    const small = GlassSheetDetent.height(200);
    final first = _Sheet()
      ..show(lower.context, const [small, GlassSheetDetent.medium]);
    for (var frame = 0; frame < 6; frame++) {
      await step('frame $frame of the first one');
    }
    first.controller.animateTo(GlassSheetDetent.medium);
    for (var frame = 0; frame < 4; frame++) {
      await step('frame $frame on its way to medium');
    }
    first.controller.animateTo(small);
    for (var frame = 0; frame < 4; frame++) {
      await step('frame $frame on its way back');
    }
    first.close();
    for (var frame = 0; frame < 3; frame++) {
      await step('frame $frame of its leaving');
    }
    final next = _Sheet()
      ..show(lower.context, const [GlassSheetDetent.height(300)]);
    for (var frame = 0; frame < 90; frame++) {
      await step('frame $frame of the next one');
    }
    expect(lower.hides, isTrue);

    final gesture = await tester.startGesture(
      next.drawn().topCenter + const Offset(0, 40),
    );
    for (var move = 0; move < 12; move++) {
      await gesture.moveBy(const Offset(0, 8));
      await step('move $move of the finger');
    }
    expect(lower.hides, isFalse);
    expect(lower.drawn().top, inExclusiveRange(430, 540));
    await gesture.up();
    for (var frame = 0; frame < 90; frame++) {
      await step('frame $frame after the finger');
    }
    await tester.settleMotion();
  });

  testWidgets('it stands whole under one that takes another detent as it zooms '
      'in', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    const capsule = GlassSheetDetent.height(70);
    final lower = await _lower(tester, detents: const [capsule]);
    final rest = lower.drawn();
    final upper = _Sheet()
      ..show(
        lower.context,
        const [capsule, GlassSheetDetent.medium],
        from: lower.source,
      );
    for (var frame = 0; frame < 60; frame++) {
      await tester.pump(glassPumpStep);
      if (frame == 6) upper.controller.animateTo(GlassSheetDetent.medium);
      expect(
        lower.drawn(),
        rectMoreOrLessEquals(rest, epsilon: 0.5),
        reason: 'frame $frame',
      );
    }
  });

  testWidgets('it is drawn at its new height in the frame that another takes '
      'the way back of the one over it', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final lower = await _lower(tester);
    final first = _Sheet()
      ..show(
        lower.context,
        const [GlassSheetDetent.height(200)],
        from: lower.source,
      );
    await tester.settleMotion();
    first.close();
    for (var frame = 0; frame < 12; frame++) {
      await tester.pump(glassPumpStep);
      if (frame == 3) {
        _Sheet().show(
          lower.context,
          const [GlassSheetDetent.height(300)],
          from: lower.source,
        );
      }
      expect(
        lower.drawn().bottom,
        moreOrLessEquals(866, epsilon: 0.5),
        reason: 'frame $frame',
      );
    }
    await tester.settleMotion();
  });

  testWidgets('its content keeps its height and is cut, as it fits no shorter '
      'sheet', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      GlassTestApp(navigatorKey: navigator, home: const SizedBox()),
    );
    final heights = <double>{};
    late BuildContext lower;
    unawaited(
      showGlassSheet<void>(
        context: navigator.currentContext!,
        detents: _mediumAndLarge,
        builder: (context) {
          lower = context;
          return LayoutBuilder(
            builder: (context, constraints) {
              heights.add(constraints.maxHeight);
              return const Column(children: [SizedBox(height: 440)]);
            },
          );
        },
      ),
    );
    await tester.settleMotion();
    heights.clear();
    final upper = _Sheet()..show(lower, const [GlassSheetDetent.height(200)]);
    await tester.settleMotion();
    upper.close();
    await tester.settleMotion();
    expect(heights, isEmpty);
  });
}
