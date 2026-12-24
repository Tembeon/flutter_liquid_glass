// A sheet under events in an order no one chose: fingers on its band, its
// content and the page above, a back gesture, detents and pops from code, a
// pop scope that turns, a list that jumps or is another, a page over it.
// Whatever came, once the fingers are up and the motion rests the sheet stands
// at a detent or is gone with its route, its source and the page below are
// back, and no frame is asked for.
//
// To run more of them: --dart-define=SHEET_SEEDS=200, from another seed with
// SHEET_FROM.
import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/device_time.dart';
import 'support.dart';

const _seeds = int.fromEnvironment('SHEET_SEEDS', defaultValue: 12);
const _from = int.fromEnvironment('SHEET_FROM');

const _frame = Duration(microseconds: 8333);

const _detents = [
  [GlassSheetDetent.medium, GlassSheetDetent.large],
  [GlassSheetDetent.medium],
  [GlassSheetDetent.large],
  [GlassSheetDetent.height(120), GlassSheetDetent.medium],
];

class _Run(final WidgetTester tester, int seed) {
  this : random = math.Random(seed);

  final math.Random random;
  late final Duration Function() now = pinDeviceTime(tester);
  final navigator = GlobalKey<NavigatorState>();
  final source = MotionSource();
  final canPop = ValueNotifier(true);
  final lists = ValueNotifier(0);
  final log = <String>[];
  final fingers = <(TestGesture, double)>[];
  GlassSheetController? controller;
  ModalRoute<Object?>? route;
  bool closed = true;
  bool backing = false;
  int taps = 0;
  int pointers = 0;

  T one<T>(List<T> of) => of[random.nextInt(of.length)];

  Future<void> start() async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        home: Stack(
          children: [
            Positioned(
              left: 20,
              top: 80,
              width: 120,
              height: 60,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => taps++,
                child: const Text('page'),
              ),
            ),
            Positioned(
              left: 40,
              top: 300,
              child: GlassZoomSource(
                source: source,
                borderRadius: BorderRadius.circular(16),
                child: const SizedBox(width: 160, height: 100),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void open() {
    final sheet = controller = GlassSheetController();
    closed = false;
    unawaited(
      showGlassSheet<void>(
        context: navigator.currentContext!,
        controller: sheet,
        detents: one(_detents),
        largestUndimmedDetent: random.nextBool()
            ? GlassSheetDetent.medium
            : null,
        source: random.nextBool() ? source : null,
        builder: (context) {
          // One that closes still builds beside the next one.
          if (identical(sheet, controller)) route = ModalRoute.of(context);
          return ValueListenableBuilder(
            valueListenable: canPop,
            builder: (context, can, _) => PopScope(
              canPop: can,
              child: ValueListenableBuilder(
                valueListenable: lists,
                builder: (context, list, _) => ListView.builder(
                  key: ValueKey(list),
                  controller: GlassSheet.scrollControllerOf(context),
                  itemCount: 40,
                  itemExtent: 44,
                  itemBuilder: (_, i) => Text('row $i'),
                ),
              ),
            ),
          );
        },
      ).whenComplete(() => closed = true),
    );
  }

  Future<void> down() async {
    final motion = tester
        .widgetList<RawGlassSheet>(find.byType(RawGlassSheet))
        .lastOrNull
        ?.motion;
    final top = motion != null && motion.isLaidOut
        ? motion.visibleRect(motion.lastLayout!.size.height).top
        : 400.0;
    final finger = await tester.createGesture(pointer: ++pointers);
    await finger.down(
      Offset(
        40 + random.nextDouble() * 320,
        (top + one([-60.0, 12.0, 80.0, 250.0])).clamp(10, 860),
      ),
      timeStamp: now(),
    );
    fingers.add((finger, one([-20.0, -6.0, 3.0, 12.0, 30.0])));
  }

  Future<void> up() async {
    final (finger, _) = fingers.removeAt(random.nextInt(fingers.length));
    if (random.nextInt(6) == 0) {
      await finger.cancel(timeStamp: now());
    } else {
      await finger.up(timeStamp: now());
    }
  }

  Future<void> back() async {
    if (!backing || random.nextInt(3) == 0) {
      await backGesture(
        tester,
        backing ? 'updateBackGestureProgress' : 'startBackGesture',
        progress: random.nextDouble(),
      );
      backing = true;
    } else {
      backing = false;
      await backGesture(
        tester,
        random.nextBool() ? 'commitBackGesture' : 'cancelBackGesture',
      );
    }
  }

  Future<void> act() async {
    final sheet = controller;
    final shown = sheet != null && sheet.isAttached;
    final act = one(const [
      'open', 'open', 'down', 'down', 'down', 'down', 'up', 'up', 'up', //
      'back', 'back', 'detent', 'detents', 'pop', 'remove', 'scope', //
      'jump', 'list', 'list', 'page', 'late', //
    ]);
    switch (act) {
      case 'open' when closed && !(route?.isActive ?? false):
        open();
      case 'down' when fingers.length < 2:
        await down();
      case 'up' when fingers.isNotEmpty:
        await up();
      case 'back':
        await back();
      case 'detent' when shown:
        sheet.animateTo(one(sheet.detents));
      case 'detents' when shown:
        sheet.setDetents(one(_detents));
      case 'pop' when navigator.currentState!.canPop():
        navigator.currentState!.pop();
      case 'remove' when route?.isActive ?? false:
        navigator.currentState!.removeRoute(route!);
      case 'scope':
        canPop.value = !canPop.value;
      case 'jump' when shown:
        final rows = tester.stateList<ScrollableState>(find.byType(Scrollable));
        rows.lastOrNull?.position.jumpTo(random.nextDouble() * 200);
      case 'list':
        lists.value++;
      case 'page':
        unawaited(
          navigator.currentState!.push(
            GlassPageRoute<void>(builder: (_) => const Text('over')),
          ),
        );
      case 'late':
        await tester.binding.delayed(
          Duration(milliseconds: random.nextInt(900)),
        );
      default:
        return;
    }
    log.add(act);
  }

  Future<void> frames(int count) async {
    for (var i = 0; i < count; i++) {
      for (final (finger, by) in fingers) {
        await finger.moveBy(Offset(0, by), timeStamp: now());
      }
      await tester.pump(random.nextInt(12) == 0 ? Duration.zero : _frame);
    }
  }

  Future<void> rest() async {
    while (fingers.isNotEmpty) {
      await up();
    }
    if (backing) {
      backing = false;
      await backGesture(tester, 'cancelBackGesture');
    }
    await tester.settleMotion();
    // A gesture on a covered page ends on the clock's timer.
    await tester.pump(const Duration(seconds: 1));
    await tester.settleMotion();
    expect(tester.takeException(), isNull, reason: '$log');
    expect(tester.binding.hasScheduledFrame, isFalse, reason: '$log');
    expect(
      navigator.currentState!.userGestureInProgress,
      isFalse,
      reason: '$log',
    );
    final active = route?.isActive ?? false;
    expect(closed, !active, reason: '$log');
    final sheets = find.byType(RawGlassSheet, skipOffstage: false);
    expect(sheets, active ? findsOneWidget : findsNothing, reason: '$log');
    if (!active || !route!.isCurrent) return;
    final motion = sheetMotion(tester);
    expect(motion.presence, PresenceStatus.shown, reason: '$log');
    expect(motion.isDragging, isFalse, reason: '$log');
    expect(
      motion.height,
      moreOrLessEquals(motion.heights[motion.index], epsilon: 0.01),
      reason: '$log',
    );
    expect(
      motion.offset,
      moreOrLessEquals(0, epsilon: 0.01),
      reason: '$log',
    );
    expect(
      controller!.detent,
      controller!.detents[motion.detentAt(motion.index)],
      reason: '$log',
    );
  }

  Future<void> end() async {
    navigator.currentState!.popUntil((route) => route.isFirst);
    await rest();
    expect(source.isHidden, isFalse, reason: '$log');
    expect(
      tester.getRect(find.text('page')).topLeft,
      const Offset(20, 80),
      reason: '$log',
    );
    final before = taps;
    await tester.tapAt(const Offset(80, 110));
    await tester.settleMotion();
    expect(taps, before + 1, reason: '$log');
  }
}

void main() {
  for (var seed = _from; seed < _from + _seeds; seed++) {
    testWidgets('a sheet comes to rest whatever moved it, seed $seed', (
      tester,
    ) async {
      final run = _Run(tester, seed);
      await run.start();
      run.open();
      await run.frames(20);
      for (var i = 0; i < 60; i++) {
        await run.act();
        await run.frames(run.random.nextInt(8));
        if (i % 20 == 19) await run.rest();
      }
      await run.end();
    });
  }
}
