// A gesture that takes a presentation toward its dismissal, by content an app
// writes: the content says when the finger takes it and when it lets go, and
// the route knows when the gesture is over.
import 'dart:async';

import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final class _Fold({super.clock}) extends PresentedProgress {
  this : super(openAnimation: const TimingCurve.linear(duration: 0.4));
}

/// A page that a finger pulls down and lets go of, with nothing in it but what
/// `PresentationHandle` asks for.
class _FoldRoute() extends PresentationPageRoute<void> {
  late final _Fold motion;

  @override
  late final Presentation<void, _Fold> presentation = Presentation(
    motion: (environment) => motion = _Fold(clock: environment.clock),
    builder: (context, motion) => _FoldPage(motion),
  );
}

class const _FoldPage(final _Fold motion) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final handle = PresentationHandle.of(context);
    void letGo(double t, {required bool leaves}) {
      motion.release(t, shown: true);
      if (leaves) handle.dismiss(DismissTrigger.interaction);
      handle.endInteraction();
    }

    return MotionTransition(
      opacity: motion.select((m) => m.opacity),
      child: InputRegion(
        interactions: [
          DragInteraction(
            axis: Axis.vertical,
            onStart: (drag) {
              handle.beginInteraction();
              motion.hold(drag.time, motion.progress);
            },
            onUpdate: (drag) =>
                motion.hold(drag.time, 1 - drag.translation.dy / 600),
            onEnd: (drag) =>
                letGo(drag.time, leaves: drag.translation.dy > 300),
            onCancel: (t) => letGo(t, leaves: false),
          ),
        ],
        child: const SizedBox.expand(),
      ),
    );
  }
}

final _nav = GlobalKey<NavigatorState>();

NavigatorState get _navigator => _nav.currentState!;

Future<_FoldRoute> _open(WidgetTester tester) async {
  await tester.pumpWidget(
    WidgetsApp(
      navigatorKey: _nav,
      color: const Color(0xFF000000),
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, _, _) => builder(context),
      ),
      home: const Text('below'),
    ),
  );
  final route = _FoldRoute();
  unawaited(_navigator.push(route));
  await _rest(tester);
  expect(find.text('below'), findsNothing);
  return route;
}

Future<void> _rest(WidgetTester tester) async {
  for (var i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Future<TestGesture> _pull(
  WidgetTester tester,
  double by, {
  int pointer = 1,
}) async {
  final finger = await tester.startGesture(
    const Offset(400, 100),
    pointer: pointer,
  );
  for (var i = 0; i < 10; i++) {
    await finger.moveBy(Offset(0, by / 10));
    await tester.pump(const Duration(milliseconds: 16));
  }
  return finger;
}

void main() {
  testWidgets('what is below shows until a page let go of is back', (
    tester,
  ) async {
    final route = await _open(tester);
    final finger = await _pull(tester, 200);
    expect(find.text('below'), findsOneWidget);
    await finger.up();
    var frames = 0;
    do {
      await tester.pump(const Duration(milliseconds: 16));
      frames++;
      final back = route.motion.presence == PresenceStatus.shown;
      expect(find.text('below'), back ? findsNothing : findsOneWidget);
      expect(_navigator.userGestureInProgress, !back);
    } while (_navigator.userGestureInProgress);
    expect(frames, greaterThan(4));
    expect(route.isActive, isTrue);
  });

  testWidgets('a finger that catches the page on its way back goes on with the '
      'gesture, which ends once', (tester) async {
    final route = await _open(tester);
    await (await _pull(tester, 200)).up();
    await tester.pump(const Duration(milliseconds: 16));
    final again = await _pull(tester, 100, pointer: 2);
    await _rest(tester);
    expect(_navigator.userGestureInProgress, isTrue);
    expect(find.text('below'), findsOneWidget);
    await again.up();
    await _rest(tester);
    expect(_navigator.userGestureInProgress, isFalse);
    expect(find.text('below'), findsNothing);
    expect(route.motion.presence, PresenceStatus.shown);
  });

  testWidgets('a finger dismisses no page from under one that came over it', (
    tester,
  ) async {
    final route = await _open(tester);
    final finger = await _pull(tester, 400, pointer: 7);
    keepTouch(tester.element(find.byType(_FoldPage)), 7);
    unawaited(_navigator.push(_FoldRoute()));
    await _rest(tester);
    await finger.up();
    await _rest(tester);
    expect(route.isActive, isTrue);
    expect(_navigator.userGestureInProgress, isFalse);
  });

  testWidgets('a page dismissed as it is on its way back ends the gesture', (
    tester,
  ) async {
    final route = await _open(tester);
    await (await _pull(tester, 200)).up();
    await tester.pump(const Duration(milliseconds: 16));
    expect(_navigator.userGestureInProgress, isTrue);
    _navigator.pop();
    expect(_navigator.userGestureInProgress, isFalse);
    await _rest(tester);
    expect(route.isActive, isFalse);
    expect(find.text('below'), findsOneWidget);
  });

  for (final (name, lifts) in [
    ('under the finger', false),
    ('on its way back', true),
  ]) {
    testWidgets('a page that another replaces $name shows what is below until '
        'that one covers it', (tester) async {
      await _open(tester);
      final finger = await _pull(tester, 200);
      if (lifts) await finger.up();
      final next = _FoldRoute();
      unawaited(_navigator.pushReplacement(next));
      var frames = 0;
      while (true) {
        await tester.pump(const Duration(milliseconds: 16));
        if (next.motion.presence == PresenceStatus.shown) break;
        frames++;
        expect(find.text('below'), findsOneWidget);
      }
      expect(frames, greaterThan(4));
      await _rest(tester);
      expect(find.text('below'), findsNothing);
      expect(_navigator.userGestureInProgress, isFalse);
      if (!lifts) await finger.up();
    });
  }

  testWidgets('a page removed under the finger ends the gesture', (
    tester,
  ) async {
    final route = await _open(tester);
    final finger = await _pull(tester, 200);
    _navigator.removeRoute(route);
    await _rest(tester);
    expect(_navigator.userGestureInProgress, isFalse);
    await finger.up();
    await _rest(tester);
    expect(_navigator.userGestureInProgress, isFalse);
    expect(tester.takeException(), isNull);
  });
}
