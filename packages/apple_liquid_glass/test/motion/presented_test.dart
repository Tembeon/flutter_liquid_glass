import 'dart:async';

import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/frames.dart';
import 'fixtures/resolve_rounds.dart';
import 'fixtures/semantics.dart';

final class _Card({final MotionAnimation? leaveAnimation, super.clock})
    extends Motion
    with Presented, Sourced {
  late final Presence _show = own(
    Presence(openAnimation: Spring.snappy, leaveAnimation: leaveAnimation),
  );
  int leaves = 0;
  int leavesWithPage = 0;
  int tapped = 0;
  final List<SourceGeometry?> sources = [];
  bool modal = true;

  void setModal({required bool modal}) {
    this.modal = modal;
    changed();
  }

  @override
  PresenceStatus get presence => _show.status;

  @override
  void open(double t) => _show.open(t);

  @override
  bool leave(double t) {
    leaves++;
    _show.leave(t);
    return true;
  }

  @override
  bool leaveWithPage(double t) {
    leavesWithPage++;
    return super.leaveWithPage(t);
  }

  /// Leaves without being dismissed, as a menu does once a row is chosen.
  void leaveOnOwn(double t) => _show.leave(t);

  @override
  void sourceMoved(double t, SourceGeometry? geometry) => sources.add(geometry);
}

/// A card with nothing to close: its leave ends the presentation at once.
final class _Vanishing() extends _Card {
  @override
  bool leave(double t) {
    _show.snap(t, 0);
    return false;
  }
}

/// A card that follows Android's predictive back.
final class _BackCard({super.clock}) extends _Card with PredictiveBack {
  final List<String> back = [];
  double? velocity;
  late final MotionValue<double> drag = own(
    MotionValue<double>(0, spring: Spring.snappy),
  );

  @override
  void backStarted(double t) => back.add('started');

  @override
  void backMoved(double t, double progress) {
    back.add('moved $progress');
    drag.retarget(t, progress);
  }

  @override
  void backEnded(double t, {required bool commits, required double velocity}) {
    back.add(commits ? 'committed' : 'cancelled');
    this.velocity = velocity;
    if (!commits) drag.retarget(t, 0);
  }
}

/// A motion with nothing to close: its leave ends the presentation at once.
final class _Instant() extends Motion with Presented {
  @override
  PresenceStatus presence = PresenceStatus.hidden;

  @override
  void open(double t) {
    presence = PresenceStatus.shown;
    changed();
  }

  @override
  bool leave(double t) => false;
}

final class _Fade() extends PresentedProgress {
  this : super(openAnimation: Spring.snappy, restDistance: () => 1e-3);
}

final class _Plain() extends PresentedProgress {
  this : super(openAnimation: Spring.snappy);
}

Future<void> _backGesture(
  WidgetTester tester,
  String method, {
  double progress = 0,
  bool button = false,
}) async {
  final message = const StandardMethodCodec().encodeMethodCall(
    MethodCall(method, <String, Object?>{
      'touchOffset': button ? null : <double>[5, 300],
      'progress': progress,
      'swipeEdge': 0,
    }),
  );
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.backGesture.name,
    message,
    (_) {},
  );
}

class const _Square(final Color color) extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      SizedBox.square(dimension: 100, child: ColoredBox(color: color));
}

const _contentKey = ValueKey('content');

Presentation<String, _Card> _presentation(
  List<_Card> made, {
  DismissPolicy dismiss = DismissPolicy.all,
  MotionSource? source,
  bool modal = true,
  bool? startsModal,
  List<DismissTrigger>? vetoes,
  List<String?>? dismissed,
  VoidCallback? onContentPointer,
  String? barrierLabel,
  String Function(BuildContext context)? labelOf,
  String Function(BuildContext context)? barrierLabelOf,
  FocusNode? focus,
  FocusNode? initialFocus,
  bool named = false,
  String? label = 'Panel',
  SemanticsRole? role,
  bool predictive = false,
  bool onScroll = false,
  bool onOutsideTap = false,
}) => Presentation<String, _Card>(
  motion: (_) {
    final card = predictive ? _BackCard() : _Card();
    if (startsModal != null) card.modal = startsModal;
    made.add(card);
    return card;
  },
  builder: (context, motion) => Center(
    child: Listener(
      onPointerDown: (_) => onContentPointer?.call(),
      onPointerMove: (_) => onContentPointer?.call(),
      child: GestureDetector(
        key: _contentKey,
        behavior: HitTestBehavior.opaque,
        onTap: () {
          motion.tapped++;
          PresentationHandle.of(
            context,
          ).dismiss(DismissTrigger.programmatic, 'tapped');
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Focus(
              focusNode: focus,
              child: const SizedBox(width: 100, height: 50),
            ),
            Focus(
              focusNode: initialFocus,
              child: const SizedBox(width: 100, height: 50),
            ),
          ],
        ),
      ),
    ),
  ),
  source: source,
  dismiss: dismiss,
  modal: startsModal != null
      ? (card) => card.modal
      : modal
      ? null
      : (_) => false,
  onDismissAttempt: vetoes?.add,
  onDismissed: dismissed?.add,
  semanticLabel: labelOf == null ? label : null,
  semanticLabelOf: labelOf,
  semanticsRole: role,
  barrierLabel: barrierLabel,
  barrierLabelOf: barrierLabelOf,
  initialFocus: named ? initialFocus : null,
  dismissesOnScroll: onScroll,
  dismissesOnOutsideTap: onOutsideTap,
);

/// One way to show a [Presentation]: a popup route, a page route or a
/// portal.
abstract class _Shell() {
  String get name;

  /// Pumps an app whose page shows [page], ready to [present].
  Future<void> pump(WidgetTester tester, Widget page);

  Future<void> present(
    WidgetTester tester,
    Presentation<String, _Card> presentation,
  );

  bool get isPresented;

  /// What the presentation completed with, for the routes.
  String? get result;
}

/// Keys an app maps to intents above every presentation, as an app remaps
/// them.
Map<ShortcutActivator, Intent> _appShortcuts = const {};

Widget _app(Widget home, {GlobalKey<NavigatorState>? key}) => WidgetsApp(
  shortcuts: {...WidgetsApp.defaultShortcuts, ..._appShortcuts},
  navigatorKey: key,
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
    settings: settings,
    pageBuilder: (c, _, _) => builder(c),
  ),
  home: home,
);

final class _RouteShell({required final bool page}) extends _Shell {
  final GlobalKey<NavigatorState> _nav = GlobalKey();
  PresentationRoute<String>? _route;
  PresentationPageRoute<String>? _page;
  @override
  String? result;

  @override
  String get name => page ? 'page route' : 'popup route';

  @override
  Future<void> pump(WidgetTester tester, Widget page) =>
      tester.pumpWidget(_app(page, key: _nav));

  @override
  Future<void> present(
    WidgetTester tester,
    Presentation<String, _Card> presentation,
  ) async {
    final Future<String?> done;
    if (page) {
      final route = _page = _Page(presentation);
      done = _nav.currentState!.push(route);
    } else {
      final route = _route = PresentationRoute(presentation: presentation);
      done = showPresentation(_nav.currentContext!, route);
    }
    unawaited(done.then((r) => result = r));
  }

  @override
  bool get isPresented =>
      (_page?.isCurrent ?? false) ||
      (_route?.isActive ?? false) ||
      (_page?.isActive ?? false);
}

final class _Page<T>(@override final Presentation<T, Presented> presentation)
    extends PresentationPageRoute<T> {}

final class _DialogPage({
  super.traversalEdgeBehavior,
  super.directionalTraversalEdgeBehavior,
  super.fullscreenDialog,
}) extends PresentationPageRoute<String> {
  @override
  Presentation<String, Presented> get presentation => _presentation([]);
}

final class _PortalShell() extends _Shell {
  final PresentationPortalController controller =
      PresentationPortalController();
  final ValueNotifier<Presentation<String, _Card>?> _shown = ValueNotifier(
    null,
  );

  @override
  String get name => 'portal';

  @override
  String? get result => null;

  @override
  Future<void> pump(WidgetTester tester, Widget page) => tester.pumpWidget(
    _app(
      ValueListenableBuilder(
        valueListenable: _shown,
        builder: (context, presentation, child) => PresentationPortal(
          controller: controller,
          presentation: presentation ?? _presentation([]),
          child: child!,
        ),
        child: page,
      ),
    ),
  );

  @override
  Future<void> present(
    WidgetTester tester,
    Presentation<String, _Card> presentation,
  ) async {
    _shown.value = presentation;
    await tester.pump();
    controller.present();
  }

  @override
  bool get isPresented => controller.isPresented;
}

final List<_Shell Function()> _shells = [
  () => _RouteShell(page: false),
  () => _RouteShell(page: true),
  _PortalShell.new,
];

void main() {
  test('policies that allow the same triggers are equal', () {
    expect(
      const DismissPolicy({DismissTrigger.back}),
      const DismissPolicy({DismissTrigger.back, DismissTrigger.programmatic}),
    );
    expect(
      const DismissPolicy({
        DismissTrigger.back,
        DismissTrigger.programmatic,
      }).triggers,
      {DismissTrigger.back},
    );
    expect(
      DismissPolicy.allButOutside.allows(DismissTrigger.programmatic),
      isTrue,
    );
    expect(DismissPolicy.allButOutside, isNot(DismissPolicy.all));
  });

  testWidgets('outside a presentation maybeOf answers null and of throws a '
      'FlutterError that points to maybeOf', (tester) async {
    late BuildContext outside;
    await tester.pumpWidget(
      Builder(
        builder: (context) {
          outside = context;
          return const SizedBox();
        },
      ),
    );
    expect(PresentationHandle.maybeOf(outside), isNull);
    expect(
      () => PresentationHandle.of(outside),
      throwsA(
        isA<FlutterError>().having(
          (error) => error.toString(),
          'message',
          contains('maybeOf'),
        ),
      ),
    );
  });

  test('a portal controller with no portal throws a FlutterError for its '
      'overlay', () {
    expect(() => PresentationPortalController().overlay, throwsFlutterError);
  });

  test('a portal reports its controller and presentation', () {
    final properties = DiagnosticPropertiesBuilder();
    PresentationPortal(
      controller: PresentationPortalController(),
      presentation: _presentation([]),
      child: const SizedBox(),
    ).debugFillProperties(properties);
    expect(
      properties.properties.map((property) => property.name),
      containsAll(['controller', 'presentation']),
    );
  });

  test('the routes take the traversal behaviours of their bases, and a page '
      'whether it is a full-screen dialog', () {
    final popup = PresentationRoute(
      presentation: _presentation([]),
      directionalTraversalEdgeBehavior: TraversalEdgeBehavior.stop,
    );
    expect(popup.directionalTraversalEdgeBehavior, TraversalEdgeBehavior.stop);
    final page = _DialogPage(
      traversalEdgeBehavior: TraversalEdgeBehavior.leaveFlutterView,
      directionalTraversalEdgeBehavior: TraversalEdgeBehavior.stop,
      fullscreenDialog: true,
    );
    expect(page.traversalEdgeBehavior, TraversalEdgeBehavior.leaveFlutterView);
    expect(page.directionalTraversalEdgeBehavior, TraversalEdgeBehavior.stop);
    expect(page.fullscreenDialog, isTrue);
  });

  for (final make in _shells) {
    final sample = make();
    final name = sample.name;
    // Android's predictive back moves a route, which a portal is not.
    final takesPredictiveBack = sample is! _PortalShell;
    // Tab stays inside a popup's or a portal's loop, not inside a page's.
    final changesModality = !(sample is _RouteShell && sample.page);

    group(name, () {
      testWidgets('opens at the commit and goes once its leave ends', (
        tester,
      ) async {
        final shell = make();
        final made = <_Card>[];
        final dismissed = <String?>[];
        await shell.pump(tester, const SizedBox.expand());
        await shell.present(
          tester,
          _presentation(made, dismissed: dismissed),
        );
        await tester.pump();
        await tester.pump();
        expect(made, hasLength(1));
        expect(made.single.presence, PresenceStatus.opening);
        expect(find.byKey(_contentKey), findsOneWidget);
        await untilRest(tester);
        expect(made.single.presence, PresenceStatus.shown);
        await tester.tap(find.byKey(_contentKey));
        await tester.pump();
        expect(made.single.leaves, 1);
        expect(find.byKey(_contentKey), findsOneWidget);
        expect(dismissed, isEmpty);
        await untilRest(tester);
        expect(dismissed, ['tapped']);
        expect(find.byKey(_contentKey), findsNothing);
        expect(shell.isPresented, isFalse);
        if (shell is _RouteShell) expect(shell.result, 'tapped');
      });

      testWidgets('a motion that leaves on its own takes the presentation '
          'with it', (tester) async {
        final shell = make();
        final made = <_Card>[];
        final dismissed = <String?>[];
        await shell.pump(tester, const SizedBox.expand());
        await shell.present(
          tester,
          _presentation(
            made,
            dismissed: dismissed,
            dismiss: const DismissPolicy({}),
          ),
        );
        await tester.pump();
        await untilRest(tester);
        made.single.leaveOnOwn(MotionClock.instance.now);
        await tester.pump();
        expect(made.single.leaves, 1);
        await untilRest(tester);
        expect(dismissed, [null]);
        expect(find.byKey(_contentKey), findsNothing);
        expect(shell.isPresented, isFalse);
      });

      testWidgets('a motion that is gone at once on its own takes the '
          'presentation with it', (tester) async {
        final shell = make();
        final card = _Card(leaveAnimation: Spring.immediate);
        final dismissed = <String?>[];
        await shell.pump(tester, const SizedBox.expand());
        await shell.present(
          tester,
          Presentation(
            motion: (_) => card,
            onDismissed: dismissed.add,
            builder: (context, motion) =>
                const SizedBox.expand(key: _contentKey),
          ),
        );
        await tester.pump();
        await untilRest(tester);
        card.leaveOnOwn(MotionClock.instance.now);
        await tester.pump();
        await untilRest(tester);
        expect(dismissed, [null]);
        expect(find.byKey(_contentKey), findsNothing);
        expect(shell.isPresented, isFalse);
      });

      testWidgets('an onDismissed that throws is reported, and nothing of the '
          'presentation is left', (tester) async {
        final shell = make();
        final made = <_Card>[];
        await shell.pump(tester, const SizedBox.expand());
        for (var i = 0; i < 2; i++) {
          await shell.present(
            tester,
            Presentation(
              motion: (environment) {
                made.add(_Card());
                return made.last;
              },
              onDismissed: (_) => throw StateError('the app'),
              builder: (context, motion) => GestureDetector(
                key: _contentKey,
                behavior: HitTestBehavior.opaque,
                onTap: () => PresentationHandle.of(
                  context,
                ).dismiss(DismissTrigger.programmatic),
              ),
            ),
          );
          await tester.pump();
          await untilRest(tester);
          await tester.tap(find.byKey(_contentKey));
          await untilRest(tester);
          expect(tester.takeException(), isStateError);
          expect(find.byKey(_contentKey), findsNothing);
          expect(shell.isPresented, isFalse);
        }
        expect(made, hasLength(2));
      });

      testWidgets('a leave that a page covers ends there: nothing of it is '
          'left when the page goes back', (tester) async {
        final shell = make();
        final made = <_Card>[];
        final dismissed = <String?>[];
        final source = MotionSource();
        await shell.pump(
          tester,
          Align(
            alignment: Alignment.topLeft,
            child: MotionSourceBox(
              source: source,
              child: const SizedBox(width: 50, height: 50),
            ),
          ),
        );
        await shell.present(
          tester,
          _presentation(made, dismissed: dismissed, source: source),
        );
        await tester.pump();
        await untilRest(tester);
        final navigator = Navigator.of(tester.element(find.byKey(_contentKey)));
        await tester.tap(find.byKey(_contentKey));
        unawaited(
          navigator.push(
            PageRouteBuilder<void>(
              transitionDuration: Duration.zero,
              reverseTransitionDuration: Duration.zero,
              pageBuilder: (_, _, _) => const SizedBox.expand(),
            ),
          ),
        );
        await untilRest(tester);
        expect(made.single.leaves, 1);
        expect(dismissed, ['tapped']);
        expect(source.isHidden, isFalse);
        expect(shell.isPresented, isFalse);
        navigator.pop();
        await tester.pump();
        expect(find.byKey(_contentKey), findsNothing);
        await untilRest(tester);
        expect(dismissed, ['tapped']);
      });

      testWidgets('Escape and Back dismiss only as the policy lets them', (
        tester,
      ) async {
        final shell = make();
        final made = <_Card>[];
        final vetoes = <DismissTrigger>[];
        await shell.pump(tester, const SizedBox.expand());
        await shell.present(
          tester,
          _presentation(
            made,
            vetoes: vetoes,
            dismiss: const DismissPolicy({DismissTrigger.back}),
          ),
        );
        await tester.pump();
        await untilRest(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        expect(made.single.leaves, 0);
        final handle = PresentationHandle.of(
          tester.element(find.byKey(_contentKey)),
        );
        expect(handle.canDismiss(DismissTrigger.escape), isFalse);
        expect(handle.canDismiss(DismissTrigger.back), isTrue);
        await tester.binding.handlePopRoute();
        await tester.pump();
        expect(made.single.leaves, 1);
        expect(handle.canDismiss(DismissTrigger.programmatic), isFalse);
        await untilRest(tester);
        expect(shell.isPresented, isFalse);
      });

      testWidgets('Escape is a DismissIntent an app can remap or take over', (
        tester,
      ) async {
        _appShortcuts = const {
          SingleActivator(LogicalKeyboardKey.keyQ): DismissIntent(),
        };
        addTearDown(() => _appShortcuts = const {});
        final shell = make();
        final made = <_Card>[];
        await shell.pump(tester, const SizedBox.expand());
        await shell.present(tester, _presentation(made));
        await tester.pump();
        await untilRest(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyQ);
        await tester.pump();
        expect(made.single.leaves, 1);
        await untilRest(tester);

        var overridden = 0;
        final focus = FocusNode();
        final taken = Presentation<String, _Card>(
          motion: (_) {
            final card = _Card();
            made.add(card);
            return card;
          },
          builder: (context, motion) => Actions(
            actions: {
              DismissIntent: CallbackAction<DismissIntent>(
                onInvoke: (_) => overridden++,
              ),
            },
            child: Focus(
              focusNode: focus,
              autofocus: true,
              child: const SizedBox(),
            ),
          ),
        );
        await shell.present(tester, taken);
        await tester.pump();
        await untilRest(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        expect(overridden, 1);
        expect(made.last.leaves, 0);
        await tester.pumpWidget(const SizedBox());
        focus.dispose();
      });

      testWidgets('Android predictive back drives the dismissal through the '
          'motion and commits with its velocity', (tester) async {
        final shell = make();
        final made = <_Card>[];
        await shell.pump(tester, const SizedBox.expand());
        await shell.present(tester, _presentation(made, predictive: true));
        await tester.pump();
        await untilRest(tester);
        final card = made.single as _BackCard;
        await _backGesture(tester, 'startBackGesture');
        await tester.pump(frame);
        await _backGesture(
          tester,
          'updateBackGestureProgress',
          progress: 0.25,
        );
        // Under the test's frame clock, motion time moves only while
        // something moves.
        await tester.pump(frame);
        await tester.pump(frame);
        await _backGesture(
          tester,
          'updateBackGestureProgress',
          progress: 0.5,
        );
        await tester.pump(frame);
        if (shell is _PortalShell) {
          // Back on a portal stays a plain Back.
          expect(card.back, isEmpty);
        } else {
          expect(card.back, [
            'started',
            'moved 0.0',
            'moved 0.25',
            'moved 0.5',
          ]);
          expect(card.drag.target, 0.5);
          final navigator = tester.state<NavigatorState>(
            find.byType(Navigator),
          );
          expect(navigator.userGestureInProgress, isTrue);
          expect(card.leaves, 0);
        }
        await _backGesture(tester, 'commitBackGesture');
        await tester.pump();
        expect(card.leaves, 1);
        if (shell is! _PortalShell) {
          expect(card.back.last, 'committed');
          expect(card.velocity, greaterThan(0));
        }
        await untilRest(tester);
        expect(shell.isPresented, isFalse);
        expect(
          tester
              .state<NavigatorState>(find.byType(Navigator))
              .userGestureInProgress,
          isFalse,
        );
      });

      if (takesPredictiveBack) {
        testWidgets(
          'a cancelled predictive back springs the presentation back',
          (
            tester,
          ) async {
            final shell = make();
            final made = <_Card>[];
            await shell.pump(tester, const SizedBox.expand());
            await shell.present(tester, _presentation(made, predictive: true));
            await tester.pump();
            await untilRest(tester);
            final card = made.single as _BackCard;
            await _backGesture(tester, 'startBackGesture');
            await _backGesture(
              tester,
              'updateBackGestureProgress',
              progress: 0.4,
            );
            await tester.pump(frame);
            await tester.pump(frame);
            await _backGesture(tester, 'cancelBackGesture');
            await tester.pump(frame);
            expect(card.back.last, 'cancelled');
            final navigator = tester.state<NavigatorState>(
              find.byType(Navigator),
            );
            expect(navigator.userGestureInProgress, isTrue);
            await untilRest(tester);
            expect(card.drag.value, 0);
            expect(card.leaves, 0);
            expect(shell.isPresented, isTrue);
            expect(navigator.userGestureInProgress, isFalse);
          },
        );
      }

      for (final commits in [
        if (takesPredictiveBack) ...[true, false],
      ]) {
        testWidgets(
          commits
              ? 'focus returns to the page below after a committed '
                    'predictive back, as after a pop'
              : 'focus returns into the presentation after a cancelled '
                    'predictive back',
          (tester) async {
            final shell = make();
            final below = FocusNode(debugLabel: 'below');
            final inside = FocusNode(debugLabel: 'inside');
            addTearDown(below.dispose);
            addTearDown(inside.dispose);
            final made = <_Card>[];
            await shell.pump(
              tester,
              Center(
                child: Focus(
                  focusNode: below,
                  autofocus: true,
                  child: const SizedBox(width: 10, height: 10),
                ),
              ),
            );
            await tester.pump();
            expect(below.hasPrimaryFocus, isTrue);
            await shell.present(
              tester,
              _presentation(made, predictive: true, focus: inside),
            );
            await tester.pump();
            await untilRest(tester);
            inside.requestFocus();
            await tester.pump();
            expect(inside.hasPrimaryFocus, isTrue);
            await _backGesture(tester, 'startBackGesture');
            await _backGesture(
              tester,
              'updateBackGestureProgress',
              progress: 0.4,
            );
            await tester.pump(frame);
            await tester.pump(frame);
            await _backGesture(
              tester,
              commits ? 'commitBackGesture' : 'cancelBackGesture',
            );
            await untilRest(tester);
            expect(shell.isPresented, !commits);
            if (commits) {
              expect(below.hasPrimaryFocus, isTrue);
            } else {
              expect(inside.hasPrimaryFocus, isTrue);
            }
          },
        );
      }

      testWidgets('predictive back does not start where Back may be refused, '
          'for a motion that does not follow it, or from a button', (
        tester,
      ) async {
        for (final (way, policy, predictive, button) in [
          ('refused', const DismissPolicy({}), true, false),
          ('plain motion', DismissPolicy.all, false, false),
          ('button', DismissPolicy.all, true, true),
        ]) {
          final shell = make();
          final made = <_Card>[];
          final vetoes = <DismissTrigger>[];
          await shell.pump(tester, const SizedBox.expand());
          await shell.present(
            tester,
            _presentation(
              made,
              dismiss: policy,
              predictive: predictive,
              vetoes: vetoes,
            ),
          );
          await tester.pump();
          await untilRest(tester);
          final card = made.single;
          await _backGesture(tester, 'startBackGesture', button: button);
          await _backGesture(
            tester,
            'updateBackGestureProgress',
            progress: 0.5,
            button: button,
          );
          if (card is _BackCard) expect(card.back, isEmpty, reason: way);
          await _backGesture(tester, 'commitBackGesture');
          await tester.pump();
          if (way == 'refused') {
            expect(vetoes, [DismissTrigger.back], reason: way);
            expect(card.leaves, 0, reason: way);
          } else {
            expect(card.leaves, 1, reason: way);
          }
          await tester.pumpWidget(const SizedBox());
        }
      });

      testWidgets('the screen reader dismisses it by its name', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final shell = make();
        final made = <_Card>[];
        await shell.pump(tester, const SizedBox.expand());
        await shell.present(tester, _presentation(made));
        await tester.pump();
        await untilRest(tester);
        final node = find.semantics.byLabel('Panel').evaluate().single;
        tester.binding.renderViews.first.owner!.semanticsOwner!.performAction(
          node.id,
          SemanticsAction.dismiss,
        );
        await tester.pump();
        expect(made.single.leaves, 1);
        semantics.dispose();
      });

      testWidgets('the barrier hides what is below in a route and, '
          'labelled, offers the dismissal after the content', (tester) async {
        final semantics = tester.ensureSemantics();
        final shell = make();
        final made = <_Card>[];
        await shell.pump(
          tester,
          Semantics(label: 'Page below', child: const SizedBox.expand()),
        );
        expect(
          semanticLabels(tester, traversalOrder: true),
          contains('Page below'),
        );
        await shell.present(
          tester,
          _presentation(made, barrierLabel: 'Dismiss panel'),
        );
        await tester.pump();
        await untilRest(tester);
        // A portal's content reads after its anchor, the page below.
        expect(semanticLabels(tester, traversalOrder: true), [
          if (shell is _PortalShell) 'Page below',
          'Panel',
          'Dismiss panel',
        ]);
        final barrier = find.semantics
            .byLabel('Dismiss panel')
            .evaluate()
            .single;
        final data = barrier.getSemanticsData();
        expect(data.hasAction(SemanticsAction.tap), isTrue);
        expect(data.hasAction(SemanticsAction.dismiss), isTrue);
        tester.binding.renderViews.first.owner!.semanticsOwner!.performAction(
          barrier.id,
          SemanticsAction.tap,
        );
        await tester.pump();
        expect(made.single.leaves, 1);
        semantics.dispose();
      });

      testWidgets('a name and a barrier said from the context follow what '
          'they are said from', (tester) async {
        final semantics = tester.ensureSemantics();
        String sized(BuildContext context, String word) =>
            '$word ${MediaQuery.textScalerOf(context).scale(1)}';
        final shell = make();
        await shell.pump(tester, const SizedBox.expand());
        await shell.present(
          tester,
          _presentation(
            [],
            labelOf: (context) => sized(context, 'Panel'),
            barrierLabelOf: (context) => sized(context, 'Dismiss'),
          ),
        );
        await tester.pump();
        await untilRest(tester);
        expect(semanticLabels(tester, traversalOrder: true), [
          'Panel 1.0',
          'Dismiss 1.0',
        ]);
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pump();
        expect(semanticLabels(tester, traversalOrder: true), [
          'Panel 2.0',
          'Dismiss 2.0',
        ]);
        semantics.dispose();
      });

      testWidgets('the barrier is silent without a label, when an outside '
          'tap may not dismiss and where the platform has no such dismissal', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        for (final (label, policy, platform) in [
          (null, DismissPolicy.all, TargetPlatform.android),
          ('Dismiss panel', DismissPolicy.allButOutside, TargetPlatform.iOS),
          ('Dismiss panel', DismissPolicy.all, TargetPlatform.linux),
          ('Dismiss panel', DismissPolicy.all, TargetPlatform.windows),
        ]) {
          debugDefaultTargetPlatformOverride = platform;
          final shell = make();
          final made = <_Card>[];
          await shell.pump(
            tester,
            Semantics(label: 'Page below', child: const SizedBox.expand()),
          );
          await shell.present(
            tester,
            _presentation(made, barrierLabel: label, dismiss: policy),
          );
          await tester.pump();
          await untilRest(tester);
          expect(semanticLabels(tester, traversalOrder: true), [
            if (shell is _PortalShell) 'Page below',
            'Panel',
          ], reason: '$platform');
          await tester.pumpWidget(const SizedBox());
        }
        debugDefaultTargetPlatformOverride = null;
        semantics.dispose();
      });

      testWidgets('is inert from the start of its leave: no new touch, no '
          'focus, no semantics', (tester) async {
        final semantics = tester.ensureSemantics();
        final shell = make();
        final made = <_Card>[];
        final focus = FocusNode();
        var below = 0;
        var onIt = 0;
        await shell.pump(
          tester,
          Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (_) => below++,
            child: const SizedBox.expand(),
          ),
        );
        await shell.present(
          tester,
          _presentation(
            made,
            focus: focus,
            onContentPointer: () => onIt++,
          ),
        );
        await tester.pump();
        await untilRest(tester);
        focus.requestFocus();
        await tester.pump();
        expect(focus.hasPrimaryFocus, isTrue);
        expect(find.semantics.byLabel('Panel'), findsOne);
        final center = tester.getCenter(find.byKey(_contentKey));
        await tester.tapAt(center);
        expect(onIt, 1);
        expect(below, 0);

        PresentationHandle.of(
          tester.element(find.byKey(_contentKey)),
        ).dismiss(DismissTrigger.outsideTap);
        await tester.tapAt(center);
        expect(onIt, 1, reason: 'no touch in the frame the leave started');
        // A navigator absorbs every touch in the frame of a pop.
        expect(below, shell is _PortalShell ? 1 : 0);
        await tester.pump(frame);
        expect(made.single.presence, PresenceStatus.leaving);
        expect(find.byKey(_contentKey), findsOneWidget);
        expect(focus.hasFocus, isFalse);
        expect(focus.canRequestFocus, isFalse);
        expect(find.semantics.byLabel('Panel'), findsNothing);
        await tester.tapAt(center);
        expect(onIt, 1);
        expect(below, shell is _PortalShell ? 2 : 1);
        await untilRest(tester);
        focus.dispose();
        semantics.dispose();
      });

      testWidgets('the focus moves in at the open: to the named node, to '
          'the first focusable one with the keyboard, to itself on touch', (
        tester,
      ) async {
        for (final keyboard in [false, true]) {
          for (final named in [false, true]) {
            FocusManager.instance.highlightStrategy = keyboard
                ? FocusHighlightStrategy.alwaysTraditional
                : FocusHighlightStrategy.alwaysTouch;
            final shell = make();
            final first = FocusNode();
            final second = FocusNode();
            await shell.pump(tester, const SizedBox.expand());
            await shell.present(
              tester,
              _presentation(
                [],
                focus: first,
                initialFocus: second,
                named: named,
              ),
            );
            await tester.pump();
            await tester.pump();
            final reason = 'keyboard $keyboard, named $named';
            if (named) {
              expect(second.hasPrimaryFocus, isTrue, reason: reason);
            } else if (keyboard) {
              expect(first.hasPrimaryFocus, isTrue, reason: reason);
            } else {
              expect(first.hasFocus || second.hasFocus, isFalse);
              expect(
                FocusManager.instance.primaryFocus?.debugLabel,
                'Presentation',
                reason: reason,
              );
            }
            await tester.pumpWidget(const SizedBox());
            first.dispose();
            second.dispose();
          }
        }
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.automatic;
      });

      testWidgets('a node that lets go of the focus inside stays let go: '
          'the focus rests on the presentation, not pulled back in', (
        tester,
      ) async {
        for (final keyboard in [false, true]) {
          for (final named in [false, true]) {
            FocusManager.instance.highlightStrategy = keyboard
                ? FocusHighlightStrategy.alwaysTraditional
                : FocusHighlightStrategy.alwaysTouch;
            final shell = make();
            final first = FocusNode();
            final second = FocusNode();
            await shell.pump(tester, const SizedBox.expand());
            await shell.present(
              tester,
              _presentation(
                [],
                focus: first,
                initialFocus: second,
                named: named,
              ),
            );
            await tester.pump();
            await tester.pump();
            final held = named ? second : first;
            held.requestFocus();
            await tester.pump();
            held.unfocus();
            await tester.pump();
            await tester.pump();
            final reason = 'keyboard $keyboard, named $named';
            expect(first.hasFocus || second.hasFocus, isFalse, reason: reason);
            expect(
              FocusManager.instance.primaryFocus?.debugLabel,
              'Presentation',
              reason: reason,
            );
            await tester.pumpWidget(const SizedBox());
            first.dispose();
            second.dispose();
          }
        }
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.automatic;
      });

      if (changesModality) {
        testWidgets('Tab follows a modality that changes while it shows', (
          tester,
        ) async {
          final shell = make();
          final made = <_Card>[];
          final first = FocusNode();
          final second = FocusNode();
          final outside = FocusNode();
          FocusManager.instance.highlightStrategy =
              FocusHighlightStrategy.alwaysTraditional;
          await shell.pump(
            tester,
            Focus(focusNode: outside, child: const SizedBox.expand()),
          );
          await shell.present(
            tester,
            _presentation(
              made,
              focus: first,
              initialFocus: second,
              startsModal: false,
            ),
          );
          await tester.pump();
          await tester.pump();
          Future<List<FocusNode?>> tabs() async {
            first.requestFocus();
            await tester.pump();
            final visited = <FocusNode?>[];
            for (var i = 0; i < 3; i++) {
              await tester.sendKeyEvent(LogicalKeyboardKey.tab);
              visited.add(FocusManager.instance.primaryFocus);
            }
            return visited;
          }

          if (shell is _PortalShell) expect(await tabs(), contains(outside));
          made.single.setModal(modal: true);
          await tester.pump();
          await tester.pump();
          expect(await tabs(), [second, first, second]);
          expect(
            first.nearestScope?.traversalEdgeBehavior,
            TraversalEdgeBehavior.closedLoop,
          );
          made.single.setModal(modal: false);
          await tester.pump();
          await tester.pump();
          if (shell is _PortalShell) expect(await tabs(), contains(outside));
          FocusManager.instance.highlightStrategy =
              FocusHighlightStrategy.automatic;
          await tester.pumpWidget(const SizedBox());
          first.dispose();
          second.dispose();
          outside.dispose();
        });
      }

      testWidgets('Tab cycles inside a modal presentation', (tester) async {
        final shell = make();
        final first = FocusNode();
        final second = FocusNode();
        final outside = FocusNode();
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.alwaysTraditional;
        await shell.pump(
          tester,
          Focus(focusNode: outside, child: const SizedBox.expand()),
        );
        await shell.present(
          tester,
          _presentation([], focus: first, initialFocus: second),
        );
        await tester.pump();
        await tester.pump();
        expect(first.hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        expect(second.hasPrimaryFocus, isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        if (shell is _RouteShell && shell.page) {
          // A page keeps its navigator's edge behaviour, as page routes do.
          expect(outside.hasFocus, isFalse);
        } else {
          expect(first.hasPrimaryFocus, isTrue);
        }
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.automatic;
        await tester.pumpWidget(const SizedBox());
        first.dispose();
        second.dispose();
        outside.dispose();
      });

      testWidgets('the focus returns to the opener after Escape, an outside '
          'tap and Back, and falls back when the opener went', (tester) async {
        for (final way in ['escape', 'outside', 'back', 'gone']) {
          final shell = make();
          final opener = FocusNode(debugLabel: 'opener');
          final other = FocusNode(debugLabel: 'other');
          final showOpener = ValueNotifier(true);
          await shell.pump(
            tester,
            Column(
              children: [
                Focus(focusNode: other, child: const SizedBox(height: 10)),
                ValueListenableBuilder(
                  valueListenable: showOpener,
                  builder: (context, show, _) => show
                      ? Focus(
                          focusNode: opener,
                          child: const SizedBox(height: 10),
                        )
                      : const SizedBox(height: 10),
                ),
                const Expanded(child: SizedBox()),
              ],
            ),
          );
          other.requestFocus();
          await tester.pump();
          opener.requestFocus();
          await tester.pump();
          await shell.present(tester, _presentation([]));
          await tester.pump();
          await tester.pump();
          expect(opener.hasFocus, isFalse, reason: way);
          switch (way) {
            case 'escape':
              await tester.sendKeyEvent(LogicalKeyboardKey.escape);
            case 'outside':
              await tester.tapAt(const Offset(5, 590));
            case 'back':
              await tester.binding.handlePopRoute();
            default:
              showOpener.value = false;
              await tester.pump();
              PresentationHandle.of(
                tester.element(find.byKey(_contentKey)),
              ).dismiss(DismissTrigger.programmatic);
          }
          await tester.pump();
          await untilRest(tester);
          expect(shell.isPresented, isFalse, reason: way);
          if (way == 'gone') {
            final focused = FocusManager.instance.primaryFocus;
            expect(focused, isNotNull);
            expect(focused!.context?.mounted, isTrue, reason: way);
          } else {
            expect(opener.hasPrimaryFocus, isTrue, reason: way);
          }
          await tester.pumpWidget(const SizedBox());
          opener.dispose();
          other.dispose();
        }
      });

      testWidgets('taken away with the tree around it, it tells an app that '
          'rebuilds on it', (tester) async {
        for (final leaving in [false, true]) {
          final reason = leaving ? 'on its way out' : 'at rest';
          final shell = make();
          final told = ValueNotifier(0);
          await shell.pump(tester, const SizedBox.expand());
          await shell.present(
            tester,
            Presentation(
              motion: (_) => _Card(),
              builder: (context, motion) =>
                  const SizedBox.expand(key: _contentKey),
              onDismissed: (_) => told.value++,
            ),
          );
          await tester.pump();
          await untilRest(tester);
          if (leaving) {
            PresentationHandle.of(
              tester.element(find.byKey(_contentKey)),
            ).dismiss(DismissTrigger.programmatic);
            await tester.pump(frame);
            expect(told.value, 0, reason: reason);
          }
          await tester.pumpWidget(
            ValueListenableBuilder(
              valueListenable: told,
              builder: (context, count, _) =>
                  Text('told $count', textDirection: TextDirection.ltr),
            ),
          );
          expect(tester.takeException(), isNull, reason: reason);
          expect(told.value, 1, reason: reason);
          await tester.pump();
          expect(find.text('told 1'), findsOneWidget, reason: reason);
          told.dispose();
        }
      });

      testWidgets('announces itself: a route of its own, named by its '
          'label, with the role the presenter gives', (tester) async {
        final semantics = tester.ensureSemantics();
        final shell = make();
        await shell.pump(tester, const SizedBox.expand());
        await shell.present(
          tester,
          _presentation([], role: SemanticsRole.dialog),
        );
        await tester.pump();
        await untilRest(tester);
        final root = find.bySemanticsLabel('Panel');
        expect(
          tester.getSemantics(root),
          matchesSemantics(
            label: 'Panel',
            textDirection: TextDirection.ltr,
            scopesRoute: true,
            namesRoute: true,
            hasDismissAction: true,
          ),
        );
        expect(
          tester.getSemantics(root).getSemanticsData().role,
          SemanticsRole.dialog,
        );
        await tester.pumpWidget(const SizedBox());

        final unnamed = make();
        await unnamed.pump(tester, const SizedBox.expand());
        await unnamed.present(
          tester,
          _presentation([], label: null, dismiss: DismissPolicy.allButOutside),
        );
        await tester.pump();
        await untilRest(tester);
        final scopes = <SemanticsData>[];
        bool visit(SemanticsNode node) {
          final data = node.getSemanticsData();
          if (data.flagsCollection.scopesRoute) scopes.add(data);
          node.visitChildren(visit);
          return true;
        }

        visit(
          tester
              .binding
              .renderViews
              .first
              .owner!
              .semanticsOwner!
              .rootSemanticsNode!,
        );
        final content = scopes.last;
        expect(content.flagsCollection.namesRoute, isFalse);
        expect(content.label, isEmpty);
        expect(content.role, SemanticsRole.none);
        expect(content.hasAction(SemanticsAction.dismiss), isTrue);
        semantics.dispose();
      });

      testWidgets('hides its source in the commit frame, follows it and '
          'shows it again once gone', (tester) async {
        final shell = make();
        final made = <_Card>[];
        final source = MotionSource();
        final scroll = ScrollController();
        final shown = ValueNotifier(true);
        var taps = 0;
        await shell.pump(
          tester,
          ListView(
            controller: scroll,
            children: [
              const SizedBox(height: 40),
              ValueListenableBuilder(
                valueListenable: shown,
                builder: (context, show, _) => show
                    ? MotionSourceBox(
                        source: source,
                        child: GestureDetector(
                          onTap: () => taps++,
                          child: const ColoredBox(
                            color: Color(0xFF00FF00),
                            child: SizedBox(height: 50),
                          ),
                        ),
                      )
                    : const SizedBox(height: 50),
              ),
              const SizedBox(height: 2000),
            ],
          ),
        );
        final box = find.byType(MotionSourceBox);
        expect(tester.renderObject(box), isNot(paintsNothing));
        await shell.present(
          tester,
          _presentation(made, source: source, modal: false),
        );
        await tester.pump();
        await tester.pump();
        expect(source.isHidden, isTrue);
        expect(tester.renderObject(box), paintsNothing);
        final card = made.single;
        expect(card.sources.first?.rect.top, 40);

        if (shell is! _RouteShell || !shell.page) {
          await tester.tapAt(const Offset(10, 60));
          expect(taps, 1);
        }

        scroll.jumpTo(30);
        await tester.pump();
        expect(card.sources.last?.rect.top, 10);
        expect(
          await viewFlushesPerFrame(
            tester,
            frames: 3,
            frame: () => frameDrivenElsewhere(tester),
          ),
          [1, 1, 1],
          reason: 'a source that stays runs no resolve round',
        );

        shown.value = false;
        await tester.pump();
        expect(card.sources.last, isNull);

        shown.value = true;
        await tester.pump();
        PresentationHandle.of(
          tester.element(find.byKey(_contentKey)),
        ).dismiss(DismissTrigger.programmatic);
        await untilRest(tester);
        expect(source.isHidden, isFalse);
        expect(tester.renderObject(box), isNot(paintsNothing));
      });
    });
  }

  group('anchored', () {
    for (final portal in [true, false]) {
      final name = portal ? 'portal' : 'popup route';

      /// Pumps a list whose second row shows [presentation] when presented,
      /// from inside the list; returns a callback that presents it.
      Future<VoidCallback> pumpList(
        WidgetTester tester,
        Presentation<String, _Card> presentation, {
        required ScrollController scroll,
        required VoidCallback onBelow,
      }) async {
        final controller = PresentationPortalController();
        late BuildContext from;
        await tester.pumpWidget(
          _app(
            ListView(
              controller: scroll,
              children: [
                const SizedBox(height: 40),
                Builder(
                  builder: (context) {
                    from = context;
                    const anchor = ColoredBox(
                      key: ValueKey('anchor'),
                      color: Color(0xFF00FF00),
                      child: SizedBox(height: 50),
                    );
                    return portal
                        ? PresentationPortal(
                            controller: controller,
                            presentation: presentation,
                            child: anchor,
                          )
                        : anchor;
                  },
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onBelow,
                  child: const SizedBox(height: 2000),
                ),
              ],
            ),
          ),
        );
        return portal
            ? controller.present
            : () => unawaited(
                showPresentation(
                  from,
                  PresentationRoute(presentation: presentation),
                ),
              );
      }

      testWidgets('$name: a scroll around where it was shown from dismisses '
          'it when it asks', (tester) async {
        for (final asks in [false, true]) {
          final made = <_Card>[];
          final scroll = ScrollController();
          final present = await pumpList(
            tester,
            _presentation(made, modal: false, onScroll: asks),
            scroll: scroll,
            onBelow: () {},
          );
          present();
          await tester.pump();
          await untilRest(tester);
          await tester.dragFrom(
            const Offset(5, 500),
            const Offset(0, -100),
            touchSlopY: 0,
          );
          await tester.pump();
          expect(made.single.leaves, asks ? 1 : 0, reason: 'asks $asks');
          await untilRest(tester);
          await tester.pumpWidget(const SizedBox());
          scroll.dispose();
        }
      });

      testWidgets('$name: a finger that scrolls the live page goes on with it '
          'as the presentation goes', (tester) async {
        for (final trigger in [DismissTrigger.scroll, null]) {
          final made = <_Card>[];
          final scroll = ScrollController();
          final present = await pumpList(
            tester,
            _presentation(
              made,
              modal: false,
              onScroll: trigger == DismissTrigger.scroll,
            ),
            scroll: scroll,
            onBelow: () {},
          );
          present();
          await tester.pump();
          await untilRest(tester);
          final finger = await tester.startGesture(const Offset(5, 500));
          await finger.moveBy(const Offset(0, -30));
          expect(made.single.leaves, trigger == null ? 0 : 1);
          for (var i = 1; i <= 6; i++) {
            if (i == 3 && trigger == null) {
              PresentationHandle.of(
                tester.element(find.byKey(_contentKey)),
              ).dismiss(DismissTrigger.programmatic);
            }
            await finger.moveBy(const Offset(0, -20));
            await tester.pump(const Duration(milliseconds: 16));
            expect(scroll.offset, 20.0 * i, reason: '$trigger');
          }
          await finger.up();
          expect(made.single.leaves, 1, reason: '$trigger');
          await untilRest(tester);
          await tester.pumpWidget(const SizedBox());
          scroll.dispose();
        }
      });

      testWidgets('$name: a tap outside dismisses it when it asks, and still '
          'reaches what it lands on', (tester) async {
        for (final asks in [false, true]) {
          final made = <_Card>[];
          final scroll = ScrollController();
          var below = 0;
          final present = await pumpList(
            tester,
            _presentation(made, modal: false, onOutsideTap: asks),
            scroll: scroll,
            onBelow: () => below++,
          );
          present();
          await tester.pump();
          await untilRest(tester);
          await tester.tap(find.byKey(_contentKey));
          await tester.pump();
          expect(made.single.tapped, 1, reason: 'a tap inside');
          expect(made.single.leaves, 1, reason: 'a tap inside');
          made.single.leaves = 0;
          await untilRest(tester);
          present();
          await tester.pump();
          await untilRest(tester);
          if (portal) {
            await tester.tap(find.byKey(const ValueKey('anchor')));
            await tester.pump();
            expect(made.last.leaves, 0, reason: 'the anchor is inside');
          }
          below = 0;
          await tester.tapAt(const Offset(5, 590));
          await tester.pump();
          expect(below, 1);
          expect(made.last.leaves, asks ? 1 : 0, reason: 'asks $asks');
          await untilRest(tester);
          await tester.pumpWidget(const SizedBox());
          scroll.dispose();
        }
      });
    }
  });

  group('a route that leaves with the place it was shown from', () {
    final root = GlobalKey<NavigatorState>();
    final inner = GlobalKey<NavigatorState>();
    final place = GlobalKey();
    final there = ValueNotifier(true);
    final shown = ValueNotifier(true);

    Route<void> page(Widget child) => PageRouteBuilder<void>(
      transitionDuration: const Duration(seconds: 1),
      reverseTransitionDuration: const Duration(seconds: 1),
      pageBuilder: (_, _, _) => child,
    );

    Future<_Card> pump(
      WidgetTester tester, {
      bool leavesWithPlace = true,
      List<String?>? dismissed,
    }) async {
      final made = <_Card>[];
      there.value = shown.value = true;
      await tester.pumpWidget(_app(const SizedBox.expand(), key: root));
      root.currentState!
          .push(
            page(
              Navigator(
                key: inner,
                onGenerateInitialRoutes: (_, _) => [
                  page(const SizedBox.expand()),
                  page(
                    ListenableBuilder(
                      listenable: Listenable.merge([there, shown]),
                      builder: (_, _) => TickerMode(
                        enabled: shown.value,
                        child: there.value
                            ? SizedBox.expand(key: place)
                            : const SizedBox(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
          .ignore();
      await tester.pumpAndSettle();
      showPresentation(
        place.currentContext!,
        PresentationRoute<String>(
          leavesWithPlace: leavesWithPlace,
          presentation: _presentation(
            made,
            dismiss: const DismissPolicy({}),
            dismissed: dismissed,
          ),
        ),
      ).ignore();
      await tester.pump();
      await untilRest(tester);
      return made.single;
    }

    for (final (name, leave) in [
      ('page is popped', () => inner.currentState!.pop()),
      (
        'page goes under another',
        () => inner.currentState!.push(page(const SizedBox.expand())),
      ),
      (
        'page is replaced',
        () => inner.currentState!.pushReplacement(
          page(const SizedBox.expand()),
        ),
      ),
      ('tab is left', () => shown.value = false),
      ('widget leaves the tree', () => there.value = false),
    ]) {
      testWidgets('starts to as its $name, once', (tester) async {
        final dismissed = <String?>[];
        final card = await pump(tester, dismissed: dismissed);
        leave();
        await tester.pump();
        expect((card.leavesWithPage, card.leaves), (1, 1));
        await tester.pump(const Duration(milliseconds: 16));
        expect(find.byKey(_contentKey), findsOneWidget);
        await tester.pumpAndSettle();
        expect((card.leavesWithPage, card.leaves), (1, 1));
        expect(dismissed, [null]);
        expect(find.byKey(_contentKey), findsNothing);
        expect(root.currentState!.canPop(), isTrue);
      });

      testWidgets('stays as its $name where it does not say so', (
        tester,
      ) async {
        final card = await pump(tester, leavesWithPlace: false);
        leave();
        await tester.pumpAndSettle();
        expect((card.leavesWithPage, card.leaves), (0, 0));
        expect(find.byKey(_contentKey), findsOneWidget);
      });
    }

    testWidgets('goes under what came over both', (tester) async {
      final card = await pump(tester);
      root.currentState!.push(page(const SizedBox.expand())).ignore();
      await tester.pump();
      expect((card.leavesWithPage, card.leaves), (1, 1));
      await tester.pumpAndSettle();
      root.currentState!.pop();
      await tester.pumpAndSettle();
      expect(find.byKey(_contentKey), findsNothing);
      expect(place.currentContext, isNotNull);
    });

    testWidgets('goes with a presentation that is dismissed under it', (
      tester,
    ) async {
      final below = <_Card>[];
      final above = <_Card>[];
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(_app(const SizedBox.expand(), key: navigator));
      final first = PresentationRoute<String>(
        presentation: _presentation(below),
      );
      showPresentation(navigator.currentContext!, first).ignore();
      await tester.pump();
      await untilRest(tester);
      showPresentation(
        tester.element(find.byKey(_contentKey)),
        PresentationRoute<String>(
          leavesWithPlace: true,
          presentation: _presentation(above),
        ),
      ).ignore();
      await tester.pump();
      await untilRest(tester);
      first.dismiss(DismissTrigger.programmatic);
      await tester.pump();
      expect((above.single.leavesWithPage, above.single.leaves), (1, 1));
      await tester.pumpAndSettle();
      expect(find.byKey(_contentKey), findsNothing);
    });

    testWidgets('leaves as ever when it is dismissed, and asks for no frame '
        'while it rests', (tester) async {
      final card = await pump(tester);
      await tester.pumpAndSettle();
      expect(tester.binding.hasScheduledFrame, isFalse);
      root.currentState!.pop();
      await tester.pumpAndSettle();
      expect((card.leavesWithPage, card.leaves), (0, 1));
    });
  });

  group('portal', () {
    testWidgets('presented again as it ends at once, it shows', (tester) async {
      final controller = PresentationPortalController();
      final dismissed = <String?>[];
      await tester.pumpWidget(
        _app(
          PresentationPortal(
            controller: controller,
            presentation: Presentation<String, _Vanishing>(
              motion: (_) => _Vanishing(),
              onDismissed: dismissed.add,
              builder: (context, motion) =>
                  const SizedBox.expand(key: _contentKey),
            ),
            child: const SizedBox(),
          ),
        ),
      );
      controller.present();
      await tester.pump();
      await untilRest(tester);
      controller
        ..dismiss(DismissTrigger.programmatic)
        ..present();
      await tester.pump();
      await untilRest(tester);
      expect(dismissed, [null]);
      expect(controller.isPresented, isTrue);
      expect(find.byKey(_contentKey), findsOneWidget);
    });

    group('with its page', () {
      final controller = PresentationPortalController();
      final root = GlobalKey<NavigatorState>();
      final inner = GlobalKey<NavigatorState>();

      Route<void> page(Widget child) => PageRouteBuilder<void>(
        transitionDuration: const Duration(seconds: 1),
        reverseTransitionDuration: const Duration(seconds: 1),
        pageBuilder: (_, _, _) => child,
      );

      Future<_Card> pump(
        WidgetTester tester, {
        DismissPolicy dismiss = DismissPolicy.all,
        List<String?>? dismissed,
      }) async {
        final made = <_Card>[];
        await tester.pumpWidget(_app(const SizedBox.expand(), key: root));
        root.currentState!
            .push(
              page(
                Navigator(
                  key: inner,
                  onGenerateInitialRoutes: (_, _) => [
                    page(const SizedBox.expand()),
                    page(
                      PresentationPortal(
                        controller: controller,
                        presentation: _presentation(
                          made,
                          dismiss: dismiss,
                          dismissed: dismissed,
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ],
                ),
              ),
            )
            .ignore();
        await tester.pumpAndSettle();
        controller.present();
        await tester.pump();
        await untilRest(tester);
        return made.single;
      }

      for (final (name, leave) in [
        ('that is popped', () => inner.currentState!.pop()),
        (
          'under another that comes over it',
          () => inner.currentState!.push(page(const SizedBox.expand())),
        ),
        ('in a page that is popped', () => root.currentState!.pop()),
        (
          'in a page under another that comes over it',
          () => root.currentState!.push(page(const SizedBox.expand())),
        ),
        (
          'that is replaced',
          () => inner.currentState!.pushReplacement(
            page(const SizedBox.expand()),
          ),
        ),
      ]) {
        testWidgets('what shows on a page $name leaves as that starts to go, '
            'once', (tester) async {
          final dismissed = <String?>[];
          final card = await pump(
            tester,
            dismiss: const DismissPolicy({}),
            dismissed: dismissed,
          );
          final watch = controller.watchPage();
          expect(watch(), isFalse);
          leave();
          await tester.pump();
          expect((card.leavesWithPage, card.leaves), (1, 1));
          expect(watch(), isTrue);
          await tester.pump(const Duration(milliseconds: 16));
          expect(find.byKey(_contentKey), findsOneWidget);
          await tester.pumpAndSettle();
          expect((card.leavesWithPage, card.leaves), (1, 1));
          expect(dismissed, [null]);
          expect(find.byKey(_contentKey), findsNothing);
        });
      }

      testWidgets('what shows stays under what is no page, and leaves as ever '
          'when it is dismissed', (tester) async {
        final card = await pump(tester);
        final navigator = inner.currentState!
          ..push(
            RawDialogRoute<void>(pageBuilder: (_, _, _) => const SizedBox()),
          ).ignore();
        await tester.pumpAndSettle();
        expect(controller.isPresented, isTrue);
        navigator.pop();
        await tester.pumpAndSettle();
        controller.dismiss(DismissTrigger.programmatic);
        await tester.pumpAndSettle();
        expect((card.leavesWithPage, card.leaves), (0, 1));
      });

      testWidgets('what is presented on a page that goes already stays until '
          'its place is gone', (tester) async {
        final card = await pump(tester);
        controller.dismiss(DismissTrigger.programmatic);
        await tester.pumpAndSettle();
        inner.currentState!.pop();
        await tester.pump(const Duration(milliseconds: 100));
        controller.present();
        await tester.pump(const Duration(milliseconds: 100));
        expect(controller.isPresented, isTrue);
        await tester.pumpAndSettle();
        expect(controller.isPresented, isFalse);
        expect(card.leavesWithPage, 0);
      });

      testWidgets('what shows asks for no frame while its page rests', (
        tester,
      ) async {
        await pump(tester);
        await tester.pumpAndSettle();
        expect(tester.binding.hasScheduledFrame, isFalse);
      });

      testWidgets('what shows is not drawn from the frame its place is left '
          'in, and its source is', (tester) async {
        const screen = ValueKey('screen');
        final source = MotionSource();
        final shown = ValueNotifier(true);
        addTearDown(shown.dispose);
        final dismissed = <String?>[];
        await tester.pumpWidget(
          RepaintBoundary(
            key: screen,
            child: _app(
              ValueListenableBuilder(
                valueListenable: shown,
                builder: (_, shown, child) =>
                    TickerMode(enabled: shown, child: child!),
                child: PresentationPortal(
                  controller: controller,
                  presentation: Presentation<String, _Card>(
                    motion: (_) => _Card(),
                    source: source,
                    onDismissed: dismissed.add,
                    builder: (_, _) => const Align(
                      alignment: Alignment.bottomCenter,
                      child: _Square(Color(0xFFFF0000)),
                    ),
                  ),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: MotionSourceBox(
                      source: source,
                      child: const _Square(Color(0xFF00FF00)),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        Future<(int, int)> colors() async {
          final box = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(screen),
          );
          final bytes = await tester.runAsync(() async {
            final image = await box.toImage();
            final data = await image.toByteData();
            image.dispose();
            return data!;
          });
          int at(double y) => bytes!.getUint32(
            ((y * 800).toInt() + 400) * 4,
          );
          return (at(50), at(550));
        }

        const clear = 0;
        const green = 0x00FF00FF;
        const red = 0xFF0000FF;
        expect(await colors(), (green, clear));
        final watch = controller.watchPage();
        controller.present();
        await tester.pump();
        await untilRest(tester);
        expect(await colors(), (clear, red));
        expect(watch(), isFalse);
        shown.value = false;
        await tester.pump();
        expect(await colors(), (green, clear));
        expect(watch(), isTrue);
        expect(dismissed, [null]);

        // Nor is one presented while its place is not shown.
        controller.present();
        await tester.pump();
        expect(await colors(), (green, clear));
        expect(dismissed, [null, null]);

        // The frame that shows the place again shows both.
        controller.present();
        shown.value = true;
        await tester.pump();
        await untilRest(tester);
        expect(await colors(), (clear, red));
        expect(dismissed, [null, null]);
        controller.dismiss(DismissTrigger.programmatic);
        await tester.pumpAndSettle();
      });

      test('a controller with no portal watches nothing', () {
        expect(PresentationPortalController().watchPage()(), isFalse);
      });
    });

    testWidgets('answers the root overlay, under a nested one too', (
      tester,
    ) async {
      final controller = PresentationPortalController();
      final nested = GlobalKey<OverlayState>();
      await tester.pumpWidget(
        _app(
          Overlay(
            key: nested,
            initialEntries: [
              OverlayEntry(
                builder: (_) => PresentationPortal(
                  controller: controller,
                  presentation: _presentation([]),
                  child: const SizedBox.expand(),
                ),
              ),
            ],
          ),
        ),
      );
      final root = tester.state<OverlayState>(find.byType(Overlay).first);
      expect(controller.overlay, same(root));
      expect(controller.overlay, isNot(same(nested.currentState)));
    });

    Widget framed(Widget navigator) => Padding(
      padding: const EdgeInsets.fromLTRB(100, 50, 300, 150),
      child: navigator,
    );

    Widget innerNavigator(PresentationPortalController controller) => Navigator(
      onGenerateInitialRoutes: (navigator, name) => [
        PageRouteBuilder<void>(
          pageBuilder: (context, animation, secondary) => Align(
            alignment: Alignment.topLeft,
            child: PresentationPortal(
              controller: controller,
              presentation: _presentation([]),
              child: const SizedBox(width: 10, height: 10),
            ),
          ),
        ),
      ],
    );

    Future<Offset> presentAndFind(
      WidgetTester tester,
      PresentationPortalController controller,
    ) async {
      controller.present();
      await untilRest(tester);
      return tester.getCenter(find.byKey(_contentKey));
    }

    testWidgets('inside a presentation context, shows on the overlay the '
        'context holds, as a route from there goes to its navigator', (
      tester,
    ) async {
      final controller = PresentationPortalController();
      await tester.pumpWidget(
        _app(framed(PresentationContext(child: innerNavigator(controller)))),
      );
      final frame = tester.getRect(find.byType(PresentationContext));
      expect(await presentAndFind(tester, controller), frame.center);
      expect(
        (controller.overlay.context.findRenderObject()! as RenderBox).size,
        frame.size,
      );
    });

    testWidgets('inside a presentation context around the root overlay, '
        'shows on the root overlay', (tester) async {
      final controller = PresentationPortalController();
      await tester.pumpWidget(
        PresentationContext(child: _app(framed(innerNavigator(controller)))),
      );
      expect(
        await presentAndFind(tester, controller),
        tester.getCenter(find.byType(WidgetsApp)),
      );
    });

    testWidgets('a given focusNode holds the focus inside the content: at a '
        'touch open, and once the row the keys focused goes, where Escape '
        'reaches the content first', (tester) async {
      for (final keyboard in [false, true]) {
        FocusManager.instance.highlightStrategy = keyboard
            ? FocusHighlightStrategy.alwaysTraditional
            : FocusHighlightStrategy.alwaysTouch;
        final shell = _PortalShell();
        final node = FocusNode(debugLabel: 'Content', skipTraversal: true);
        final row = FocusNode(debugLabel: 'Row');
        final shows = ValueNotifier(true);
        final escapes = <Object?>[];
        await shell.pump(tester, const SizedBox.expand());
        await shell.present(
          tester,
          Presentation<String, _Card>(
            motion: (_) => _Card(),
            focusNode: node,
            builder: (context, motion) => Actions(
              actions: {
                DismissIntent: CallbackAction<DismissIntent>(
                  onInvoke: escapes.add,
                ),
              },
              child: Focus(
                focusNode: node,
                child: ValueListenableBuilder(
                  valueListenable: shows,
                  builder: (context, shown, _) => shown
                      ? Focus(
                          focusNode: row,
                          child: const SizedBox(width: 100, height: 50),
                        )
                      : const SizedBox(),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
        final reason = 'keyboard $keyboard';
        expect((keyboard ? row : node).hasPrimaryFocus, isTrue, reason: reason);
        shows.value = false;
        await tester.pump();
        expect(node.hasPrimaryFocus, isTrue, reason: reason);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        expect(escapes, hasLength(1), reason: reason);
        expect(shell.isPresented, isTrue, reason: reason);
        await tester.pumpWidget(const SizedBox());
        node.dispose();
        row.dispose();
        shows.dispose();
      }
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic;
    });

    testWidgets('presented again while it leaves, it takes the focus in as '
        'at the open', (tester) async {
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      final shell = _PortalShell();
      final made = <_Card>[];
      final first = FocusNode(debugLabel: 'First');
      await shell.pump(tester, const SizedBox.expand());
      await shell.present(tester, _presentation(made, focus: first));
      await tester.pump();
      await untilRest(tester);
      expect(first.hasPrimaryFocus, isTrue);
      shell.controller.dismiss(DismissTrigger.programmatic);
      await tester.pump(frame);
      expect(made.single.presence, PresenceStatus.leaving);
      expect(first.hasFocus, isFalse);
      shell.controller.present();
      await tester.pump();
      await tester.pump();
      expect(first.hasPrimaryFocus, isTrue);
      await tester.pumpWidget(const SizedBox());
      first.dispose();
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic;
    });

    testWidgets('the touch that presents it is not cancelled', (tester) async {
      final shell = _PortalShell();
      final made = <_Card>[];
      final events = <String>[];
      await shell.pump(
        tester,
        Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (_) => events.add('down'),
          onPointerMove: (_) => events.add('move'),
          onPointerUp: (_) => events.add('up'),
          onPointerCancel: (_) => events.add('cancel'),
          child: const SizedBox.expand(),
        ),
      );
      final gesture = await tester.startGesture(const Offset(20, 20));
      await shell.present(tester, _presentation(made));
      await tester.pump();
      await tester.pump();
      expect(shell.isPresented, isTrue);
      await gesture.moveBy(const Offset(0, 10));
      await gesture.up();
      expect(events, ['down', 'move', 'up']);
    });

    testWidgets('ended and presented again before it builds, it shows the '
        'new motion', (tester) async {
      final made = <_Instant>[];
      final controller = PresentationPortalController();
      await tester.pumpWidget(
        _app(
          PresentationPortal(
            controller: controller,
            presentation: Presentation<String, _Instant>(
              motion: (_) {
                final motion = _Instant();
                made.add(motion);
                return motion;
              },
              builder: (context, motion) => Text(
                'motion ${made.indexOf(motion)}',
                textDirection: TextDirection.ltr,
              ),
            ),
            child: const SizedBox.expand(),
          ),
        ),
      );
      controller.present();
      await tester.pump();
      expect(find.text('motion 0'), findsOneWidget);
      controller
        ..dismiss(DismissTrigger.programmatic)
        ..present();
      await tester.pump();
      expect(made, hasLength(2));
      expect(find.text('motion 1'), findsOneWidget);
    });

    testWidgets('presenting again while it leaves brings it back', (
      tester,
    ) async {
      final shell = _PortalShell();
      final made = <_Card>[];
      final dismissed = <String?>[];
      await shell.pump(tester, const SizedBox.expand());
      await shell.present(tester, _presentation(made, dismissed: dismissed));
      await tester.pump();
      await untilRest(tester);
      shell.controller.dismiss(DismissTrigger.programmatic);
      await tester.pump(frame);
      expect(made.single.presence, PresenceStatus.leaving);
      shell.controller.present();
      await tester.pump();
      expect(made, hasLength(1));
      expect(made.single.presence, isNot(PresenceStatus.leaving));
      await untilRest(tester);
      expect(made.single.presence, PresenceStatus.shown);
      expect(find.byKey(_contentKey), findsOneWidget);
      expect(dismissed, isEmpty);
      shell.controller.dismiss(DismissTrigger.outsideTap);
      expect(made.single.leaves, 2);
      await untilRest(tester);
      expect(dismissed, [null]);
      expect(shell.isPresented, isFalse);
    });

    testWidgets('the controller answers as the handle does: whether a trigger '
        'would dismiss, whether it is dismissing, and the result it '
        'dismisses with', (tester) async {
      final shell = _PortalShell();
      final made = <_Card>[];
      final dismissed = <String?>[];
      await shell.pump(tester, const SizedBox.expand());
      expect(shell.controller.canDismiss(DismissTrigger.programmatic), isFalse);
      await shell.present(
        tester,
        _presentation(
          made,
          dismissed: dismissed,
          dismiss: const DismissPolicy({DismissTrigger.escape}),
        ),
      );
      await tester.pump();
      await untilRest(tester);
      expect(shell.controller.canDismiss(DismissTrigger.escape), isTrue);
      expect(shell.controller.canDismiss(DismissTrigger.outsideTap), isFalse);
      expect(shell.controller.isDismissing, isFalse);
      shell.controller.dismiss(DismissTrigger.escape, 'kept');
      expect(shell.controller.isDismissing, isTrue);
      expect(shell.controller.canDismiss(DismissTrigger.escape), isFalse);
      await untilRest(tester);
      expect(dismissed, ['kept']);
      expect(shell.controller.isDismissing, isFalse);
    });

    testWidgets('a new touch reaches what is below while it leaves, and one '
        'already on it stays', (tester) async {
      final shell = _PortalShell();
      final made = <_Card>[];
      var below = 0;
      var onIt = 0;
      await shell.pump(
        tester,
        Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (_) => below++,
          child: const SizedBox.expand(),
        ),
      );
      await shell.present(
        tester,
        _presentation(
          made,
          dismiss: DismissPolicy.allButOutside,
          onContentPointer: () => onIt++,
        ),
      );
      await tester.pump();
      await untilRest(tester);
      await tester.tapAt(const Offset(20, 20));
      await tester.pump();
      expect(below, 0);

      final held = await tester.startGesture(
        tester.getCenter(find.byKey(_contentKey)),
      );
      expect(onIt, 1);
      shell.controller.dismiss(DismissTrigger.programmatic);
      await tester.pump(frame);
      await tester.tapAt(const Offset(20, 20));
      await tester.pump();
      expect(below, 1);
      await held.moveBy(const Offset(1, 1));
      expect(onIt, 2);
      await held.up();

      shell.controller.present();
      await tester.pump();
      await tester.tapAt(const Offset(20, 20));
      await tester.pump();
      expect(below, 1);
      await untilRest(tester);
    });

    testWidgets('Tab leaves a presentation that is not modal', (tester) async {
      final shell = _PortalShell();
      final first = FocusNode();
      final outside = FocusNode();
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      await shell.pump(
        tester,
        Focus(focusNode: outside, child: const SizedBox.expand()),
      );
      await shell.present(
        tester,
        _presentation([], focus: first, modal: false),
      );
      await tester.pump();
      await tester.pump();
      expect(first.hasPrimaryFocus, isTrue);
      final visited = <FocusNode?>[];
      for (var i = 0; i < 3; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        visited.add(FocusManager.instance.primaryFocus);
      }
      expect(visited, contains(outside));
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic;
      await tester.pumpWidget(const SizedBox());
      first.dispose();
      outside.dispose();
    });

    testWidgets('a screen reader reaches it right after a source whose name '
        'sits in a node of its own', (tester) async {
      final semantics = tester.ensureSemantics();
      final shell = _PortalShell();
      final made = <_Card>[];
      await shell.pump(
        tester,
        Align(
          alignment: Alignment.bottomRight,
          child: Semantics(
            onLongPress: () {},
            child: Semantics(
              container: true,
              label: 'Source',
              child: const SizedBox(width: 80, height: 40),
            ),
          ),
        ),
      );
      await shell.present(
        tester,
        _presentation(made, barrierLabel: 'Dismiss panel'),
      );
      await tester.pump();
      await untilRest(tester);
      expect(semanticLabels(tester, traversalOrder: true), [
        'Source',
        'Panel',
        'Dismiss panel',
      ]);
      semantics.dispose();
    });

    testWidgets('takes the focus and gives it back', (tester) async {
      final shell = _PortalShell();
      final made = <_Card>[];
      final field = FocusNode();
      await shell.pump(
        tester,
        Focus(focusNode: field, autofocus: true, child: const SizedBox()),
      );
      await tester.pump();
      expect(field.hasPrimaryFocus, isTrue);
      await shell.present(tester, _presentation(made));
      await tester.pump();
      await tester.pump();
      expect(field.hasFocus, isFalse);
      shell.controller.dismiss(DismissTrigger.programmatic);
      await untilRest(tester);
      expect(field.hasPrimaryFocus, isTrue);
      field.dispose();
    });
  });

  group('PresentedProgress', () {
    test('opens to shown and leaves to hidden', () {
      final fade = _Fade();
      expect(fade.presence, PresenceStatus.hidden);
      fade.open(0);
      expect(fade.presence, PresenceStatus.opening);
      fade.advance(3);
      expect(fade.presence, PresenceStatus.shown);
      expect(fade.opacity, closeTo(1, 1e-3));
      expect(fade.leave(3), isTrue);
      expect(fade.presence, PresenceStatus.leaving);
      fade.advance(6);
      expect(fade.presence, PresenceStatus.hidden);
      fade.open(6);
      expect(fade.presence, PresenceStatus.opening);
    });

    test('without a rest of its own it rests as a presence does', () {
      final fade = _Plain()..open(0);
      final presence = Presence(openAnimation: Spring.snappy)..open(0);
      expect(fade.restTime(), presence.restTime());
      expect(fade.restTime(), isNot((_Fade()..open(0)).restTime()));
    });

    test('a leave in the middle of the opening turns from where it stands, '
        'velocity included', () {
      final fade = _Fade()..open(0);
      fade.advance(0.05);
      final at = fade.progress;
      fade.leave(0.05);
      expect(fade.progress, at);
      fade.advance(0.06);
      expect(fade.progress, greaterThan(at));
    });

    test('predictive back holds the progress at one minus the gesture, and '
        'a cancel springs back to shown', () {
      final fade = _Fade()..open(0);
      fade.advance(3);
      fade
        ..backStarted(3)
        ..backMoved(3.1, 0.4);
      expect(fade.progress, closeTo(0.6, 1e-9));
      expect(fade.presence, isNot(PresenceStatus.leaving));
      fade.backEnded(3.1, commits: false, velocity: 0);
      fade.advance(6);
      expect(fade.presence, PresenceStatus.shown);
    });

    testWidgets('a dismissal during a predictive back takes the presentation '
        'from the gesture: the route goes and the gesture ends', (
      tester,
    ) async {
      final nav = GlobalKey<NavigatorState>();
      await tester.pumpWidget(_app(const SizedBox.expand(), key: nav));
      final fade = _Fade();
      final dismissed = <String?>[];
      final route = PresentationRoute<String>(
        presentation: Presentation<String, _Fade>(
          motion: (_) => fade,
          builder: (context, motion) => const SizedBox.expand(),
          onDismissed: dismissed.add,
        ),
      );
      unawaited(nav.currentState!.push(route));
      await tester.pump();
      await untilRest(tester);
      expect(fade.presence, PresenceStatus.shown);
      await _backGesture(tester, 'startBackGesture');
      await _backGesture(tester, 'updateBackGestureProgress', progress: 0.4);
      await tester.pump(frame);
      expect(nav.currentState!.userGestureInProgress, isTrue);
      expect(fade.progress, closeTo(0.6, 1e-9));
      route.dismiss(DismissTrigger.programmatic, 'gone');
      await tester.pump(frame);
      await _backGesture(tester, 'updateBackGestureProgress', progress: 0.5);
      await tester.pump(frame);
      expect(fade.presence, PresenceStatus.leaving);
      expect(nav.currentState!.userGestureInProgress, isFalse);
      await _backGesture(tester, 'cancelBackGesture');
      await untilRest(tester);
      expect(fade.presence, PresenceStatus.hidden);
      expect(dismissed, ['gone']);
      expect(route.isActive, isFalse);
      expect(nav.currentState!.userGestureInProgress, isFalse);
    });

    testWidgets('a back gesture ends at the speed of its moves, however they '
        'fall on the frames', (tester) async {
      final clock = ManualMotionClock();
      final nav = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MotionClockScope(
          clock: clock,
          child: _app(const SizedBox.expand(), key: nav),
        ),
      );
      Future<void> run() async {
        for (var i = 0; i < 120; i++) {
          clock.advanceTo(clock.now + 1 / 60);
          await tester.pump();
        }
      }

      Future<double?> velocityOf(List<(double, double)> moves) async {
        final card = _BackCard(clock: clock);
        final route = PresentationRoute<String>(
          presentation: Presentation<String, _BackCard>(
            motion: (_) => card,
            builder: (context, motion) => const SizedBox.expand(),
          ),
        );
        unawaited(nav.currentState!.push(route));
        await run();
        await _backGesture(tester, 'startBackGesture');
        final start = clock.now;
        for (final (time, progress) in moves) {
          clock.advanceTo(start + time);
          await _backGesture(
            tester,
            'updateBackGestureProgress',
            progress: progress,
          );
        }
        await _backGesture(tester, 'commitBackGesture');
        await run();
        expect(route.isActive, isFalse);
        return card.velocity;
      }

      expect(
        await velocityOf([
          for (var i = 1; i <= 12; i++) ((i ~/ 2) / 60, i / 120),
        ]),
        closeTo(1, 1e-9),
        reason: 'two moves in each frame',
      );
      expect(
        await velocityOf([
          for (var i = 1; i <= 12; i++) (i / 60, i / 60),
          (12 / 60 + 1e-5, 0.21),
        ]),
        closeTo(1, 1e-9),
        reason: 'the last move an instant after the one before',
      );
    });

    test('a committed back leaves with the gesture velocity', () {
      final fade = _Fade()..open(0);
      fade.advance(3);
      fade
        ..backStarted(3)
        ..backMoved(3.1, 0.5)
        ..backEnded(3.1, commits: true, velocity: 2)
        ..leave(3.1);
      fade.advance(3.11);
      final fromRest = _Fade()..open(0);
      fromRest
        ..advance(3)
        ..backMoved(3.1, 0.5)
        ..leave(3.1)
        ..advance(3.11);
      expect(fade.progress, lessThan(fromRest.progress));
    });
  });

  // Flutter unmounts the deeper element first.
  for (final deeper in [0, 1]) {
    testWidgets('of two portals that go in one frame, neither gives the focus '
        'to what fades out of the other, portal $deeper first', (tester) async {
      final controllers = [
        for (var i = 0; i < 2; i++) PresentationPortalController(),
      ];
      final presentations = [
        for (var i = 0; i < 2; i++)
          Presentation<void, _Card>(
            motion: (_) => _Card(),
            builder: (context, motion) => const Focus(
              autofocus: true,
              child: SizedBox.expand(),
            ),
          ),
      ];
      var there = true;
      late StateSetter setState;
      await tester.pumpWidget(
        WidgetsApp(
          color: const Color(0xFFFFFFFF),
          pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
            pageBuilder: (context, _, _) => builder(context),
          ),
          home: StatefulBuilder(
            builder: (context, set) {
              setState = set;
              return Column(
                children: [
                  if (there)
                    for (final (i, presentation) in presentations.indexed)
                      _wrapped(
                        PresentationPortal(
                          controller: controllers[i],
                          presentation: presentation,
                          child: const SizedBox(width: 10, height: 10),
                        ),
                        times: i == deeper ? 2 : 1,
                      ),
                ],
              );
            },
          ),
        ),
      );
      for (final controller in controllers) {
        controller.present();
        await pumpFrames(tester, 4);
      }
      setState(() => there = false);
      await pumpFrames(tester, 80);
      final focused = FocusManager.instance.primaryFocus;
      expect(focused?.context?.mounted, isTrue, reason: '$focused');
    });
  }
}

Widget _wrapped(Widget child, {required int times}) =>
    times == 0 ? child : _wrapped(Center(child: child), times: times - 1);
