import 'dart:async';
import 'dart:math';

import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Panel(MotionClock clock) extends PresentedProgress {
  this
    : super(
        clock: clock,
        openAnimation: const TimingCurve.linear(duration: 0.4),
      );
}

class _Route._(
  Presentation<int, _Panel> presentation,
  final _Panel Function() panel,

  /// The results its dismissals told the presentation.
  final List<int?> dismissed,
) extends PresentationRoute<int> {
  this : super(presentation: presentation);

  factory _Route() {
    late final _Panel panel;
    final dismissed = <int?>[];
    return _Route._(
      Presentation<int, _Panel>(
        motion: (environment) => panel = _Panel(environment.clock),
        builder: (_, _) => const SizedBox(width: 100, height: 100),
        onDismissed: dismissed.add,
      ),
      () => panel,
      dismissed,
    );
  }

  /// The results its push completed with.
  final List<int?> results = [];
}

FocusScopeNode _scopeOf(_Route route) =>
    FocusScope.of(route.subtreeContext!, createDependency: false);

Widget _app(GlobalKey<NavigatorState> key) => WidgetsApp(
  key: ObjectKey(key),
  navigatorKey: key,
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
    settings: settings,
    pageBuilder: (context, _, _) => builder(context),
  ),
  home: const SizedBox.expand(),
);

void main() {
  testWidgets(
    'a route pushed as a back swipe begins has the focus once it ends',
    (tester) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(_app(key));
      final under = _Route();
      unawaited(key.currentState!.push(under));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      under
        ..handleStartBackGesture(progress: 1)
        ..handleUpdateBackGestureProgress(progress: 0.6);
      final over = _Route();
      unawaited(key.currentState!.push(over));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      under.handleCancelBackGesture();
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(key.currentState!.userGestureInProgress, isFalse);
      expect(_scopeOf(over).hasFocus, isTrue);
    },
  );

  // Each scope is unfocusable from the swipe on until its route builds again,
  // and the one on top turns focusable as another tells of its focus.
  testWidgets('a route popped in the frame it was pushed in gives the focus to '
      'the one under it, whose back swipe a dismissal ends', (tester) async {
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(key));
    final navigator = key.currentState!;
    final below = _Route();
    final swiped = _Route();
    for (final route in [below, swiped]) {
      unawaited(navigator.push(route));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
    }
    swiped
      ..handleStartBackGesture(progress: 1)
      ..handleUpdateBackGestureProgress(progress: 0.6);
    await tester.pump();
    final between = _Route();
    unawaited(navigator.push(between));
    await tester.pump();
    unawaited(navigator.push(_Route()));
    swiped.dismiss(DismissTrigger.programmatic, 1);
    navigator
      ..pop()
      ..removeRoute(between);
    for (var i = 0; i < 80; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(tester.takeException(), isNull);
    expect(below.isCurrent, isTrue);
    expect(_scopeOf(below).hasFocus, isTrue);
  });

  testWidgets('whatever pushes, pops, dismisses, removes and swipes back '
      'routes, each ends open or gone, told once, and the top one has the '
      'focus', (tester) async {
    var swiped = 0;
    for (var seed = 0; seed < 200; seed++) {
      final random = Random(seed);
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(_app(key));
      final navigator = key.currentState!;
      final routes = <_Route>[];
      _Route? swipe;
      var progress = 1.0;
      void lift() {
        random.nextBool()
            ? swipe?.handleCommitBackGesture()
            : swipe?.handleCancelBackGesture();
        swipe = null;
      }

      for (var step = 0; step < 25; step++) {
        final active = [
          for (final route in routes)
            if (route.isActive) route,
        ];
        final any = active.isEmpty
            ? null
            : active[random.nextInt(active.length)];
        switch (random.nextInt(12)) {
          case 0 || 1:
            final route = _Route();
            routes.add(route);
            unawaited(navigator.push(route).then(route.results.add));
          case 2 when any != null:
            navigator.pop(step);
          case 3:
            await tester.pump();
            unawaited(navigator.maybePop());
          case 4 || 5 when swipe != null:
            progress = max(0, progress - random.nextDouble() * 0.3);
            swipe!.handleUpdateBackGestureProgress(progress: progress);
          case 4 || 5:
            swipe = active.where((route) => route.popGestureEnabled).lastOrNull
              ?..handleStartBackGesture(progress: progress = 1);
            if (swipe != null) swiped++;
          case 6:
            lift();
          case 7:
            any?.dismiss(
              DismissTrigger.values[random.nextInt(
                DismissTrigger.values.length,
              )],
              step,
            );
          case 8 when any != null:
            navigator.removeRoute(any, random.nextBool() ? step : null);
            // The navigator makes the routes focusable again in the frame
            // after a swipe whose route goes.
            await tester.pump();
            await tester.pump();
          case 9 when random.nextInt(4) == 0:
            navigator.popUntil((route) => route.isFirst);
          default:
            await tester.pump(
              Duration(
                milliseconds: random.nextBool() ? 700 : random.nextInt(60),
              ),
            );
        }
      }
      lift();
      for (var i = 0; i < 80; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }

      expect(tester.binding.hasScheduledFrame, isFalse, reason: 'seed $seed');
      expect(navigator.userGestureInProgress, isFalse, reason: 'seed $seed');
      for (final (i, route) in routes.indexed) {
        final reason = 'seed $seed route $i';
        if (route.isActive) {
          expect(route.dismissed, isEmpty, reason: reason);
          expect(route.isDismissing, isFalse, reason: reason);
          expect(route.panel().presence, PresenceStatus.shown, reason: reason);
          expect(
            route.animation!.status,
            AnimationStatus.completed,
            reason: reason,
          );
        } else {
          expect(route.results, hasLength(1), reason: reason);
          expect(route.dismissed, route.results, reason: reason);
          expect(route.navigator, isNull, reason: reason);
        }
        if (route.isCurrent) {
          expect(_scopeOf(route).hasFocus, isTrue, reason: reason);
        }
      }
    }
    expect(swiped, greaterThan(30));
  });

  testWidgets('a route removed while it closes with a result keeps that '
      'result, whatever the removal gives', (tester) async {
    for (final given in [null, 9]) {
      for (final closes in [true, false]) {
        final key = GlobalKey<NavigatorState>();
        await tester.pumpWidget(_app(key));
        final navigator = key.currentState!;
        final under = _Route();
        unawaited(navigator.push(under).then(under.results.add));
        unawaited(navigator.push(_Route()));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
        if (closes) {
          under.dismiss(DismissTrigger.programmatic, 5);
          await tester.pump();
          expect(under.isDismissing, isTrue);
          expect(under.isActive, isTrue);
        }
        navigator.removeRoute(under, given);
        await tester.pump();
        await tester.pump();
        final result = closes ? 5 : given;
        expect(under.results, [result], reason: 'closes $closes');
        expect(under.dismissed, [result], reason: 'closes $closes');
      }
    }
  });
}
