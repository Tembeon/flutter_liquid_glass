// A page of another kind under glass pages: it moves and recedes under them,
// and goes by their transitions, as a glass page does, also as one of them
// leaves while the next one comes.
import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show MaterialPageRoute;

final _source = MotionSource();
const _mark = ValueKey('mark');

final _content = ColoredBox(
  color: const Color(0xFFFFFFFF),
  child: Stack(
    children: [
      Center(
        child: GlassZoomSource(
          source: _source,
          child: const SizedBox.square(dimension: 80),
        ),
      ),
      const Positioned(
        left: 100,
        top: 200,
        child: SizedBox(key: _mark, width: 60, height: 40),
      ),
    ],
  ),
);

enum _Way() {
  slides,
  zooms,
  poses,
}

Route<void> _over(_Way way) => GlassPageRoute<void>(
  source: way == .zooms ? _source : null,
  style: way == .poses
      ? const GlassPageStyle(
          motion: GlassPresentationMotionStyle(
            transition: ContentTransition.pose(
              insert: MotionPose(offsetFraction: Offset(0, 1)),
              remove: MotionPose(offsetFraction: Offset(0, -0.2), scale: 0.9),
            ),
          ),
        )
      : null,
  builder: (_) => const GlassPageScaffold(child: SizedBox.expand()),
);

void main() {
  late GlobalKey<NavigatorState> navigator;
  setUp(() => navigator = GlobalKey());

  void push(Route<void> route) =>
      unawaited(navigator.currentState!.push(route));

  Future<void> show(
    WidgetTester tester,
    Route<void> page, {
    TextDirection direction = TextDirection.ltr,
    bool reduceMotion = false,
    bool crossFade = false,
  }) async {
    GlassTestWindows.iPhone.apply(tester);
    navigator = GlobalKey();
    await tester.pumpWidget(
      GlassTestApp(
        key: UniqueKey(),
        navigatorKey: navigator,
        textDirection: direction,
        traits: GlassTraitsOverrideData(
          reduceMotion: reduceMotion,
          prefersCrossFade: crossFade,
        ),
        home: const GlassPageScaffold(child: SizedBox.expand()),
      ),
    );
    await tester.settleMotion();
    push(page);
    await tester.settleMotion();
  }

  // Where the mark on the page is in every frame as a page over it goes
  // [last], and [gap] frames later another one comes [next] and goes again.
  Future<List<Rect>> places(
    WidgetTester tester, {
    required _Way last,
    required _Way next,
    required int gap,
  }) async {
    final places = <Rect>[];
    Future<void> frames(int count) async {
      for (var i = 0; i < count; i++) {
        await tester.pump(glassPumpStep);
        places.add(tester.getRect(find.byKey(_mark, skipOffstage: false)));
      }
    }

    push(_over(last));
    await frames(60);
    await tester.settleMotion();
    navigator.currentState!.pop();
    await frames(gap);
    push(_over(next));
    await frames(60);
    await tester.settleMotion();
    navigator.currentState!.pop();
    await frames(60);
    await tester.settleMotion();
    return places;
  }

  for (final (kind, other) in [
    (
      'PageRouteBuilder',
      () => PageRouteBuilder<void>(pageBuilder: (_, _, _) => _content),
    ),
    (
      'MaterialPageRoute',
      () => MaterialPageRoute<void>(builder: (_) => _content),
    ),
  ]) {
    for (final last in _Way.values) {
      for (final next in _Way.values) {
        testWidgets('a $kind moves as a glass page as the last one that '
            '${last.name} goes and one that ${next.name} comes', (
          tester,
        ) async {
          for (final direction in TextDirection.values) {
            for (final gap in [0, 3, 9]) {
              await show(
                tester,
                GlassPageRoute<void>(builder: (_) => _content),
                direction: direction,
              );
              final glass = await places(
                tester,
                last: last,
                next: next,
                gap: gap,
              );
              await show(tester, other(), direction: direction);
              final here = await places(
                tester,
                last: last,
                next: next,
                gap: gap,
              );
              for (final (i, rect) in here.indexed) {
                expect(
                  rect,
                  rectMoreOrLessEquals(glass[i], epsilon: 0.01),
                  reason: '$direction, $gap frames later, frame $i',
                );
              }
            }
          }
        });
      }
    }
  }
}
