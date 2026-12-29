import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/src/motion/animation/clock.dart'
    show MotionClockInternal;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _travel = 400.0;
const _frame = Duration(milliseconds: 16);

final class _Card({super.clock}) extends PresentedProgress {
  this : super(openAnimation: const Spring(duration: 0.6));
}

/// Shows a card a finger drags down, in a route or a portal.
class _Show({
  required final bool inPortal,
  required final bool catchable,
  final bool holdsTouches = false,
  final bool modal = true,
}) {
  final portal = PresentationPortalController();
  final navigator = GlobalKey<NavigatorState>();
  final List<String> log = [];
  late _Card motion;
  double _from = 0;

  late final drag = DragInteraction(
    axis: Axis.vertical,
    onStart: (drag) => motion.hold(drag.time, _from = motion.progress),
    onUpdate: (drag) =>
        motion.hold(drag.time, _from - drag.translation.dy / _travel),
    onEnd: (drag) => motion.release(drag.time, shown: motion.progress > 0.6),
    onCancel: (t) {
      log.add('cancel');
      motion.release(t, shown: true);
    },
  );
  late final List<Interaction> _interactions = [
    drag,
    TapInteraction(onTap: (_, _) => log.add('tap')),
  ];

  late final presentation = Presentation<void, _Card>(
    motion: (environment) => motion = _Card(clock: environment.clock),
    catchable: catchable,
    holdsTouchesUntilGone: holdsTouches,
    modal: (_) => modal,
    onDismissed: (_) => log.add('dismissed'),
    builder: (context, motion) => InputRegion(
      interactions: _interactions,
      child: const SizedBox.expand(key: ValueKey('card')),
    ),
  );

  Widget get app => WidgetsApp(
    navigatorKey: navigator,
    color: const Color(0xFF000000),
    pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
      settings: settings,
      pageBuilder: (c, _, _) => builder(c),
    ),
    home: PresentationPortal(
      controller: portal,
      presentation: presentation,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => log.add('below'),
        child: const SizedBox.expand(),
      ),
    ),
  );

  void present() => inPortal
      ? portal.present()
      : showPresentation(
          navigator.currentContext!,
          PresentationRoute<void>(presentation: presentation),
        );
}

void main() {
  Future<void> run(WidgetTester tester, int frames) async {
    for (var i = 0; i < frames; i++) {
      await tester.pump(_frame);
    }
  }

  Future<void> pull(WidgetTester tester, TestGesture finger, double by) async {
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(Offset(0, by / 10));
      await tester.pump(_frame);
    }
  }

  for (final inPortal in [false, true]) {
    final where = inPortal ? 'portal' : 'route';

    testWidgets(
      'a catchable one in a $where is caught on its way out, where it '
      'is, and goes only once it is home',
      (tester) async {
        final show = _Show(inPortal: inPortal, catchable: true);
        await tester.pumpWidget(show.app);
        show.present();
        await run(tester, 80);
        final finger = await tester.startGesture(const Offset(200, 100));
        await pull(tester, finger, 230);
        await finger.up();
        await run(tester, 6);
        final flying = show.motion.progress;
        expect(flying, inExclusiveRange(0.05, 0.45));
        expect(show.motion.presence, PresenceStatus.leaving);

        final again = await tester.startGesture(const Offset(200, 300));
        await again.moveBy(const Offset(0, -11));
        expect(show.motion.progress, closeTo(flying, 0.02));
        await run(tester, 10);
        expect(show.motion.progress, closeTo(flying, 0.02), reason: 'held');
        await pull(tester, again, -300);
        await again.up();
        await run(tester, 80);
        expect(show.motion.presence, PresenceStatus.shown);
        expect(show.log, isEmpty);

        final last = await tester.startGesture(const Offset(200, 100));
        await pull(tester, last, 300);
        await last.up();
        await run(tester, 80);
        expect(show.log, ['dismissed']);
        expect(find.byKey(const ValueKey('card')), findsNothing);
        await tester.tapAt(const Offset(200, 300));
        expect(show.log, ['dismissed', 'below']);
      },
    );

    for (final modal in [true, false]) {
      testWidgets('one that holds touches in a $where '
          '${modal ? 'keeps them from the page until it has gone' : 'lets them '
                    'go on to the page while it is not modal'}', (
        tester,
      ) async {
        final show = _Show(
          inPortal: inPortal,
          catchable: false,
          holdsTouches: true,
          modal: modal,
        );
        await tester.pumpWidget(show.app);
        show.present();
        await run(tester, 80);
        if (inPortal) {
          show.portal.dismiss(DismissTrigger.back);
        } else {
          show.navigator.currentState!.pop();
        }
        await run(tester, 2);
        await tester.tapAt(const Offset(200, 300));
        expect(show.log, [if (!modal) 'below']);
        await run(tester, 4);
        expect(show.motion.presence, PresenceStatus.leaving);
        await tester.tapAt(const Offset(200, 300));
        expect(show.log, [
          if (!modal) ...['below', 'below'],
        ]);
        await run(tester, 80);
        show.log.clear();
        await tester.tapAt(const Offset(200, 300));
        expect(show.log, ['below']);
      });
    }

    testWidgets('any other in a $where is dismissed as it starts to leave, and '
        'a touch goes below', (tester) async {
      final show = _Show(inPortal: inPortal, catchable: false);
      await tester.pumpWidget(show.app);
      show.present();
      await run(tester, 80);
      final finger = await tester.startGesture(const Offset(200, 100));
      await pull(tester, finger, 230);
      await finger.up();
      await run(tester, 3);
      await tester.tapAt(const Offset(200, 300));
      expect(show.log, ['below']);
      await run(tester, 80);
      expect(show.log, ['below', 'dismissed']);
    });

    testWidgets('a dismissal leaves nothing to catch in a $where, catchable or '
        'not, and it ends once', (tester) async {
      final show = _Show(inPortal: inPortal, catchable: true);
      await tester.pumpWidget(show.app);
      show.present();
      await run(tester, 80);
      if (inPortal) {
        show.portal.dismiss(DismissTrigger.back);
      } else {
        show.navigator.currentState!.pop();
      }
      await run(tester, 3);
      await tester.tapAt(const Offset(200, 300));
      expect(show.log, ['below']);
      await run(tester, 80);
      expect(show.log, ['below', 'dismissed']);
    });

    testWidgets(
      'one in a $where takes a finger from its first frame on the way '
      'in',
      (tester) async {
        final show = _Show(inPortal: inPortal, catchable: false);
        await tester.pumpWidget(show.app);
        show.present();
        await run(tester, 4);
        final coming = show.motion.progress;
        expect(coming, inExclusiveRange(0, 0.6));
        final finger = await tester.startGesture(const Offset(200, 300));
        await finger.moveBy(const Offset(0, 11));
        await run(tester, 10);
        expect(show.motion.progress, closeTo(coming, 0.02));
        await tester.pumpWidget(const SizedBox());
        expect(show.log, ['cancel', 'dismissed']);
        await finger.up();
      },
    );
  }

  testWidgets('a finger that pulls it out before it is presented keeps it in '
      'its hand, down to nothing too', (tester) async {
    final show = _Show(inPortal: true, catchable: true);
    await tester.pumpWidget(show.app);
    show.present();
    show.motion.hold(show.motion.clock.now, 0);
    await run(tester, 20);
    expect(show.motion.progress, 0);
    expect(show.motion.isHeld, isTrue);
    expect(find.byKey(const ValueKey('card')), findsOneWidget);
    show.motion.hold(show.motion.clock.now, 0.4);
    show.motion.open(show.motion.clock.now);
    await run(tester, 5);
    expect(show.motion.progress, 0.4);
    // Held still it asks for no frames, and goes on from the lift.
    final clock = show.motion.clock;
    expect(clock.isIdle, isTrue);
    clock.inputNow(
      () => show.motion.release(clock.now, shown: true, velocity: 3),
    );
    expect(show.motion.isHeld, isFalse);
    await run(tester, 1);
    expect(show.motion.progress, greaterThan(0.42));
    await run(tester, 80);
    expect(show.motion.presence, PresenceStatus.shown);
  });
}
