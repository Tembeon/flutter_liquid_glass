// What a finger pulls open under events in an order no one chose: fingers on
// the source and the page, turns, rests, cancels, taps, Back, pushes, pops and
// removals from code, the source gone from the tree and the window turned.
// Whatever came, once the fingers are up and the motion rests the page fills
// the window over a hidden source, or is gone and the source is back, no frame
// is asked for, and the next pull opens it.
//
// To run more of them: --dart-define=PULL_SEEDS=200, from another seed with
// PULL_FROM.
import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/device_time.dart';

const _seeds = int.fromEnvironment('PULL_SEEDS', defaultValue: 12);
const _from = int.fromEnvironment('PULL_FROM');

const _frame = Duration(microseconds: 8333);
const _mini = Key('mini');
const _page = Key('page');

enum _Kind() {
  page,
  fullScreen,
  sheet,
}

class _Run(final WidgetTester tester, int seed) {
  this : random = math.Random(seed);

  final math.Random random;
  late final Duration Function() now = pinDeviceTime(tester);
  final navigator = GlobalKey<NavigatorState>();
  final source = MotionSource();
  final shows = ValueNotifier(true);
  final log = <String>[];
  final fingers = <(TestGesture, Offset)>[];
  int pointers = 0;
  Route<Object?>? route;

  T one<T>(List<T> of) => of[random.nextInt(of.length)];

  Finder get mini => find.descendant(
    of: find.byType(GlassZoomSource),
    matching: find.byKey(_mini),
  );

  Route<Object?> open() {
    Widget page(BuildContext context) => ColoredBox(
      key: _page,
      color: const Color(0xFFFFFFFF),
      child: ListView(
        children: [
          for (var i = 0; i < 30; i++)
            SizedBox(height: 44, child: Text('row $i')),
        ],
      ),
    );
    return route = switch (one(_Kind.values)) {
      _Kind.page => GlassPageRoute<void>(source: source, builder: page),
      _Kind.fullScreen => glassFullScreenRoute<void>(
        source: source,
        builder: page,
      ),
      _Kind.sheet => glassSheetRoute<void>(
        context: navigator.currentContext!,
        source: source,
        builder: page,
      ),
    };
  }

  Future<void> start() async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        home: ValueListenableBuilder(
          valueListenable: shows,
          builder: (_, on, _) => Align(
            alignment: const Alignment(0, 0.9),
            child: on
                ? GlassZoomSource(
                    source: source,
                    pullToOpen: AxisDirection.up,
                    openRoute: open,
                    child: const SizedBox(
                      key: _mini,
                      width: 370,
                      height: 56,
                      child: Text('mini'),
                    ),
                  )
                : null,
          ),
        ),
      ),
    );
  }

  Future<void> act() async {
    final act = one(const [
      'pull', 'pull', 'pull', 'pull', 'down', 'turn', 'turn', 'rest', //
      'up', 'up', 'up', 'cancel', 'tap', 'back', 'pop', 'push', 'remove', //
      'source', 'window', 'late', //
    ]);
    final current = route;
    switch (act) {
      case 'pull' when fingers.length < 2 && mini.evaluate().isNotEmpty:
        final finger = await tester.createGesture(pointer: ++pointers);
        await finger.down(tester.getCenter(mini), timeStamp: now());
        fingers.add((finger, Offset(0, one([-3.0, -8.0, -20.0, -40.0]))));
      case 'down' when fingers.length < 2:
        final finger = await tester.createGesture(pointer: ++pointers);
        await finger.down(const Offset(200, 300), timeStamp: now());
        fingers.add((finger, Offset(0, one([-8.0, 6.0, 25.0]))));
      case 'turn' when fingers.isNotEmpty:
        final (finger, by) = fingers.removeLast();
        fingers.add((finger, by == Offset.zero ? const Offset(0, 9) : -by));
      case 'rest' when fingers.isNotEmpty:
        fingers.add((fingers.removeLast().$1, Offset.zero));
      case 'up' when fingers.isNotEmpty:
        await fingers
            .removeAt(random.nextInt(fingers.length))
            .$1
            .up(
              timeStamp: now(),
            );
      case 'cancel' when fingers.isNotEmpty:
        await fingers.removeLast().$1.cancel(timeStamp: now());
      case 'tap' when mini.hitTestable().evaluate().isNotEmpty:
        await tester.tap(mini, pointer: ++pointers);
      case 'back':
        await tester.binding.handlePopRoute();
      case 'pop' when navigator.currentState!.canPop():
        navigator.currentState!.pop();
      case 'push':
        unawaited(
          navigator.currentState!.push(
            GlassPageRoute<void>(builder: (_) => const Text('over')),
          ),
        );
      case 'remove' when current?.isActive ?? false:
        navigator.currentState!.removeRoute(current!);
      case 'source':
        shows.value = !shows.value;
      case 'window':
        final size = tester.view.physicalSize;
        tester.view.physicalSize = Size(size.height, size.width);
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
        if (by != Offset.zero) await finger.moveBy(by, timeStamp: now());
      }
      await tester.pump(random.nextInt(12) == 0 ? Duration.zero : _frame);
    }
  }

  Future<void> rest() async {
    while (fingers.isNotEmpty) {
      await fingers.removeLast().$1.up(timeStamp: now());
    }
    await tester.settleMotion();
    expect(tester.takeException(), isNull, reason: '$log');
    expect(tester.binding.hasScheduledFrame, isFalse, reason: '$log');
    expect(
      navigator.currentState!.userGestureInProgress,
      isFalse,
      reason: '$log',
    );
    final active = route?.isActive ?? false;
    expect(source.isHidden, active, reason: '$log');
    expect(
      find.byKey(_page, skipOffstage: false),
      active ? findsOneWidget : findsNothing,
      reason: '$log',
    );
    if (active && route!.isCurrent && route is PageRoute) {
      expect(
        tester.getRect(find.byKey(_page)),
        Offset.zero & (tester.view.physicalSize / tester.view.devicePixelRatio),
        reason: '$log',
      );
    }
  }

  Future<void> end() async {
    navigator.currentState!.popUntil((route) => route.isFirst);
    shows.value = true;
    await rest();
    final finger = await tester.createGesture(pointer: ++pointers);
    await finger.down(tester.getCenter(mini), timeStamp: now());
    fingers.add((finger, const Offset(0, -10)));
    await frames(25);
    await rest();
    expect(route!.isCurrent, isTrue, reason: 'the next pull opens: $log');
    navigator.currentState!.pop();
    await rest();
  }
}

void main() {
  for (var seed = _from; seed < _from + _seeds; seed++) {
    testWidgets('a pulled page comes to rest whatever moved it, seed $seed', (
      tester,
    ) async {
      final run = _Run(tester, seed);
      await run.start();
      for (var i = 0; i < 60; i++) {
        await run.act();
        await run.frames(run.random.nextInt(10));
        if (i % 20 == 19) await run.rest();
      }
      await run.end();
    });
  }
}
