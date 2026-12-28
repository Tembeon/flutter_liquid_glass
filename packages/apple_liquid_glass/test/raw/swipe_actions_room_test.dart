import 'dart:math' as math;

import 'package:apple_liquid_glass/motion_laws.dart' show SwipeActionsMotion;
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/swipe_rows.dart';

void main() {
  final log = <String>[];
  setUp(log.clear);

  Widget row({
    required int actions,
    double width = swipeHostWidth,
    double actionWidth = swipeActionWidth,
    bool destructive = false,
    bool fullSwipe = true,
    GlassSwipeActionsController? controller,
  }) => swipeHost(
    Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: width,
        child: RawGlassSwipeActions(
          controller: controller,
          trailingFullSwipe: fullSwipe,
          trailing: [
            for (var i = 0; i < actions; i++)
              GlassSwipeAction(
                title: 'Action $i',
                destructive: destructive && i == 0,
                onPressed: () => log.add('action $i'),
              ),
          ],
          actionBuilder: (context, details) => SizedBox(
            width: actionWidth,
            child: Text('action ${details.index}'),
          ),
          child: const SizedBox(
            width: double.infinity,
            height: 44,
            child: Text('row'),
          ),
        ),
      ),
    ),
  );

  double strip(int actions, [double width = swipeActionWidth]) =>
      SwipeActionsMotion.gap * (actions + 1) + width * actions;

  testWidgets("an app's actions come in one after another, and tell their look "
      'how far', (tester) async {
    final controller = GlassSwipeActionsController();
    addTearDown(controller.dispose);
    final shown = <int, ValueListenable<double>>{};
    await tester.pumpWidget(
      swipeHost(
        RawGlassSwipeActions(
          controller: controller,
          actionSpring: const Spring(duration: 0.3, bounce: 0.3),
          stagger: const Duration(milliseconds: 100),
          trailing: [
            for (var i = 0; i < 3; i++)
              GlassSwipeAction(title: 'Action $i', onPressed: () {}),
          ],
          actionBuilder: (context, details) {
            shown[details.index] = details.shown;
            return SizedBox(width: 60, child: Text('action ${details.index}'));
          },
          child: const SizedBox(height: 44, child: Text('row')),
        ),
      ),
    );
    controller.open();
    await tester.pump();
    double drawn(int i) =>
        tester.getRect(find.text('action $i', skipOffstage: false)).width / 60;

    var furthest = 0.0;
    final cameIn = <int, int>{};
    for (var frame = 0; frame < 60; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      for (var i = 0; i < 3; i++) {
        if (shown[i]!.value > 0.5) cameIn.putIfAbsent(i, () => frame);
        expect(drawn(i), closeTo(shown[i]!.value, 0.001));
        furthest = math.max(furthest, shown[i]!.value);
      }
    }
    // 100 ms are 6.25 frames.
    expect(cameIn[1]! - cameIn[0]!, inInclusiveRange(6, 7));
    expect(cameIn[2]! - cameIn[1]!, inInclusiveRange(6, 7));
    expect(furthest, greaterThan(1.02));
    expect(shown.values.map((it) => it.value), everyElement(closeTo(1, 0.01)));

    controller.close();
    await tester.settleMotion();
    expect(shown.values.map((it) => it.value), everyElement(0));
  });

  testWidgets('an open row whose actions change settles on the strip they '
      'make now, each whole', (tester) async {
    await tester.pumpWidget(row(actions: 2));
    await swipeRow(tester, 'row', -swipeOpen);
    expect(leftOf(tester, 'row'), closeTo(-strip(2), 0.5));

    for (final (actions, width) in const [
      (1, swipeActionWidth),
      (3, swipeActionWidth),
      (3, 60.0),
      (2, 100.0),
    ]) {
      await tester.pumpWidget(row(actions: actions, actionWidth: width));
      await tester.settleMotion();
      expect(
        leftOf(tester, 'row'),
        closeTo(-strip(actions, width), 0.5),
        reason: '$actions actions $width wide',
      );
      for (var i = 0; i < actions; i++) {
        expect(
          tester.getSize(find.text('action $i')).width,
          closeTo(width, 0.5),
          reason: 'action $i of $actions, $width wide',
        );
      }
    }
  });

  testWidgets('an open row that loses an action closes over its room: the one '
      'left keeps its width and its place', (tester) async {
    for (final full in [true, false]) {
      await tester.pumpWidget(row(actions: 2, fullSwipe: full));
      if (full) await swipeRow(tester, 'row', -swipeOpen);
      await tester.settleMotion();
      expect(leftOf(tester, 'row'), closeTo(-strip(2), 0.5));
      final rest = tester.getRect(find.text('action 0'));
      await tester.pumpWidget(row(actions: 1, fullSwipe: full));
      for (var i = 0; i < 40; i++) {
        final now = tester.getRect(find.text('action 0'));
        expect(now.left, closeTo(rest.left, 0.5), reason: 'frame $i');
        expect(now.right, closeTo(rest.right, 0.5), reason: 'frame $i');
        await tester.pump(glassPumpStep);
      }
      expect(leftOf(tester, 'row'), closeTo(-strip(1), 0.5));
    }
  });

  testWidgets('a controller opens a row that was never laid out on its whole '
      'strip', (tester) async {
    final controller = GlassSwipeActionsController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      row(actions: 2, controller: controller),
      phase: EnginePhase.build,
    );
    controller.open();
    await tester.pump();
    await tester.settleMotion();
    expect(leftOf(tester, 'row'), closeTo(-strip(2), 0.5));
  });

  testWidgets('actions too wide for their row stand whole from its edge in, '
      'and the row opens on all of them', (tester) async {
    const wide = 200.0;
    await tester.pumpWidget(row(actions: 3, actionWidth: wide));
    // A pull far short of half the strip opens it at a finger's speed, and
    // from a finger that holds still only past that half.
    Future<void> pull(double by, {required bool holds}) async {
      final finger = await tester.startGesture(const Offset(390, 22));
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(Offset(by / 10, 0));
        await tester.pump(glassPumpStep);
      }
      for (var i = 0; holds && i < 2; i++) {
        await finger.moveBy(const Offset(0, 1));
        await tester.pump(glassPumpStep);
      }
      await finger.up();
      await tester.settleMotion();
    }

    await pull(-300, holds: true);
    expect(leftOf(tester, 'row'), closeTo(0, 0.5));
    await pull(-100, holds: false);
    expect(leftOf(tester, 'row'), closeTo(-strip(3, wide), 0.5));
    void expectWhole() {
      for (var i = 0; i < 3; i++) {
        final action = tester.getRect(find.text('action $i'));
        expect(action.width, closeTo(wide, 0.5));
        expect(
          action.right,
          closeTo(swipeHostWidth - 10 - i * (wide + 10), 0.5),
        );
      }
    }

    expectWhole();
    // A row squeezed to nothing and back.
    for (final width in const [15.0, 0.0, swipeHostWidth]) {
      await tester.pumpWidget(row(actions: 3, width: width, actionWidth: wide));
      await tester.settleMotion();
    }
    expect(leftOf(tester, 'row'), closeTo(-strip(3, wide), 0.5));
    expectWhole();
    expect(log, isEmpty);
  });

  testWidgets('a row swept off stays off as it gets wider', (tester) async {
    await tester.pumpWidget(row(actions: 1, width: 300, destructive: true));
    await swipeRow(tester, 'row', -299);
    expect(log, ['action 0']);
    expect(leftOf(tester, 'row'), closeTo(-300, 0.5));
    await tester.pumpWidget(row(actions: 1, width: 400, destructive: true));
    await tester.settleMotion();
    expect(leftOf(tester, 'row'), closeTo(-400, 0.5));
  });

  testWidgets('on a row of any width a swipe opens a destructive action '
      'before it commits', (tester) async {
    for (final width in const [100.0, 130.0, 160.0, 200.0, 240.0, 320.0]) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(row(actions: 1, width: width, destructive: true));
      log.clear();
      await tester.drag(
        find.text('row'),
        Offset(-math.min(strip(1) + 10, width - 1), 0),
        touchSlopX: 0,
      );
      await tester.settleMotion();
      expect(log, isEmpty, reason: '$width wide');
      expect(
        leftOf(tester, 'row'),
        closeTo(-strip(1), 0.5),
        reason: '$width wide',
      );
    }
  });
}
