// Presentations none of which is the library's, on its public API alone: a card
// thrown away, a page that unfolds from the edge and a sheet of two stages that
// becomes a page. Each does what a glass sheet does: it takes the focus and
// gives it back, is read as a route, hears the keyboard, follows Android's back
// gesture, is caught in flight, goes under what comes over it and back, and
// rests under Reduce Motion. How one stacks on a sheet, and a sheet on it, is
// held in presentations/stack_channel_test.dart, and its bars in
// sheet_in_column_test.dart.
import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'presentations/support.dart' show backGesture;
import 'support/device_time.dart';

// --- a card thrown away -----------------------------------------------------

final class _CardMotion({super.clock}) extends PresentedProgress {
  this : super(openAnimation: Spring.smooth, leaveAnimation: Spring.snappy);

  late final _x = own(MotionValue<double>(0, spring: Spring.snappy));
  late final _y = own(MotionValue<double>(0, spring: Spring.snappy));

  Offset get thrown => Offset(_x.valueAt(now), _y.valueAt(now));

  void pull(double t, Offset by) {
    hold(t, 1);
    _x.snap(t, by.dx);
    _y.snap(t, by.dy);
  }

  void back(double t) {
    release(t, shown: true);
    _x.retarget(t, 0);
    _y.retarget(t, 0);
  }

  void fling(double t, Offset velocity) {
    release(t, shown: true);
    _x
      ..setVelocity(t, velocity.dx)
      ..retarget(t, thrown.dx * 4);
    _y
      ..setVelocity(t, velocity.dy)
      ..retarget(t, thrown.dy * 4);
  }
}

Route<Object?> _card(WidgetBuilder builder) => PresentationRoute<Object?>(
  presentation: Presentation<Object?, _CardMotion>(
    motion: (environment) => _CardMotion(clock: environment.clock),
    dim: (motion) => 0.2 * motion.opacity,
    semanticsLabel: 'Card',
    barrierLabel: 'Dismiss',
    builder: (context, motion) => GlassPresentationBoundary(
      level: GlassInterfaceLevel.elevated,
      child: _Card(
        motion: motion,
        child: Builder(builder: builder),
      ),
    ),
  ),
);

class const _Card({
  required final _CardMotion motion,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final handle = PresentationHandle.of(context);
    return Center(
      child: MotionTransition(
        opacity: motion.select((m) => m.opacity),
        offset: motion.select((m) => m.thrown),
        child: InputRegion(
          interactions: [
            DragInteraction(
              onStart: (_) => handle.beginInteraction(),
              onUpdate: (drag) => motion.pull(drag.time, drag.translation),
              onEnd: (drag) {
                if (drag.translation.distance > 120) {
                  motion.fling(drag.time, drag.velocity);
                  handle.dismiss(DismissTrigger.interaction);
                } else {
                  motion.back(drag.time);
                }
                handle.endInteraction();
              },
              onCancel: (t) {
                motion.back(t);
                handle.endInteraction();
              },
            ),
          ],
          child: SizedBox(key: _body, width: 280, height: 320, child: child),
        ),
      ),
    );
  }
}

// --- a page that unfolds from the edge --------------------------------------

final class _UnfoldMotion({super.clock}) extends PresentedProgress {
  this : super(openAnimation: Spring.smooth);
}

class _UnfoldRoute(final WidgetBuilder _page)
    extends PresentationPageRoute<Object?> {
  @override
  late final Presentation<Object?, _UnfoldMotion> presentation = Presentation(
    motion: (environment) => _UnfoldMotion(clock: environment.clock),
    semanticsLabel: 'Unfolded',
    builder: (context, motion) => GlassPresentationBoundary(
      level: GlassInterfaceLevel.base,
      child: _Unfold(
        motion: motion,
        child: Builder(builder: _page),
      ),
    ),
  );
}

class const _Unfold({
  required final _UnfoldMotion motion,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_Unfold> createState() => _UnfoldState();
}

class _UnfoldState() extends State<_Unfold> {
  double _from = 1;
  double _width = 1;

  _UnfoldMotion get _motion => widget.motion;

  void _letGo(double t, {double speed = 0, bool leaves = false}) {
    final handle = PresentationHandle.of(context);
    _motion.release(t, shown: true, velocity: speed);
    if (leaves) handle.dismiss(DismissTrigger.interaction);
    handle.endInteraction();
  }

  @override
  Widget build(BuildContext context) {
    _width = MediaQuery.sizeOf(context).width;
    final trailing = Directionality.of(context) == TextDirection.ltr ? 1 : -1;
    return MotionTransition(
      translateX: _motion.select((m) => trailing * _width * (1 - m.progress)),
      child: InputRegion(
        interactions: [
          DragInteraction(
            axis: Axis.horizontal,
            followsTextDirection: true,
            onStart: (drag) {
              PresentationHandle.of(context).beginInteraction();
              _motion.hold(drag.time, _from = _motion.progress);
            },
            onUpdate: (drag) => _motion.hold(
              drag.time,
              (_from - drag.translation.dx / _width).clamp(0, 1),
            ),
            onEnd: (drag) => _letGo(
              drag.time,
              speed: -drag.velocity.dx / _width,
              leaves: _motion.progress < 0.5,
            ),
            onCancel: _letGo,
          ),
        ],
        child: ColoredBox(
          key: _body,
          color: const Color(0xFFFFFFFF),
          child: widget.child,
        ),
      ),
    );
  }
}

// --- a sheet of two stages that becomes a page ------------------------------

final class _StagedMotion(final double height, {super.clock})
    extends Motion
    with Presented, PredictiveBack {
  late final _shown = own(
    MotionValue<double>(
      0,
      converter: MotionConverter.length,
    ),
  );
  bool _up = false;
  bool _held = false;
  bool _full = false;
  double _backFrom = 0;

  /// How much of it shows, in points.
  double get shown => _shown.valueAt(now);

  bool get isPage => _full && isSettled && _up;

  double get half => height / 2;

  @override
  bool get holds => _held;

  @override
  PresenceStatus get presence =>
      PresenceStatus.of(shown: _up, settled: isSettled);

  @override
  void open(double t) {
    advance(t);
    _up = true;
    _go(t);
  }

  void _go(double t) {
    _held = false;
    changed();
    _shown.retarget(t, _up ? (_full ? height : half) : 0);
  }

  @override
  bool leave(double t) {
    advance(t);
    _up = false;
    _go(t);
    return true;
  }

  void stage(double t, {required bool full}) {
    advance(t);
    _full = full;
    _go(t);
  }

  void hold(double t, double to) {
    advance(t);
    _held = true;
    changed();
    _shown.snap(t, to.clamp(0, height));
  }

  void letGo(double t, double velocity) {
    advance(t);
    _shown.setVelocity(t, velocity);
    _go(t);
  }

  @override
  void backStarted(double t) => _backFrom = shown;

  @override
  void backMoved(double t, double progress) =>
      hold(t, _backFrom * (1 - progress));

  @override
  void backEnded(double t, {required bool commits, required double velocity}) {
    if (!commits) letGo(t, 0);
  }
}

class _StagedRoute(WidgetBuilder page) extends PresentationRoute<Object?> {
  this : super(presentation: _describe(page));

  static Presentation<Object?, _StagedMotion> _describe(WidgetBuilder page) =>
      Presentation(
        motion: (environment) =>
            _StagedMotion(environment.bounds.height, clock: environment.clock),
        dim: (motion) => 0.2 * (motion.shown / motion.half).clamp(0.0, 1.0),
        semanticsLabel: 'Staged',
        barrierLabel: 'Dismiss',
        builder: (context, motion) => _Staged(
          motion: motion,
          child: Builder(builder: page),
        ),
      );
}

class const _Staged({
  required final _StagedMotion motion,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_Staged> createState() => _StagedState();
}

class _StagedState() extends State<_Staged> {
  _StagedMotion get _motion => widget.motion;
  double _from = 0;

  late final _drag = DragInteraction(
    axis: Axis.vertical,
    global: true,
    onStart: (drag) {
      PresentationHandle.of(context).beginInteraction();
      _from = _motion.shown;
    },
    onUpdate: (drag) => _motion.hold(drag.time, _from - drag.translation.dy),
    onEnd: (drag) {
      final to = Projection.fast.landing(_motion.shown, -drag.velocity.dy);
      if (to < _motion.half / 2) {
        PresentationHandle.of(context).dismiss(DismissTrigger.interaction);
      }
      if (PresentationHandle.of(context).isDismissing) {
        PresentationHandle.of(context).endInteraction();
        return;
      }
      _motion.stage(drag.time, full: to > _motion.half * 1.5);
      PresentationHandle.of(context).endInteraction();
    },
    onCancel: (t) {
      _motion.letGo(t, 0);
      PresentationHandle.of(context).endInteraction();
    },
  );
  late final _scroll = ScrollHandoffController.drag(
    _drag,
    isAway: () => _motion.shown < _motion.height,
  );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GlassPresentationBoundary(
    level: GlassInterfaceLevel.elevated,
    child: MotionTransition(
      translateY: _motion.select((m) => m.height - m.shown),
      child: InputRegion(
        interactions: [_drag],
        child: ColoredBox(
          key: _body,
          color: const Color(0xFFFFFFFF),
          child: PrimaryScrollController(
            controller: _scroll,
            child: widget.child,
          ),
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------

const _body = Key('body');

final _makes = <String, Route<Object?> Function(WidgetBuilder builder)>{
  'card': _card,
  'unfold': _UnfoldRoute.new,
  'staged': _StagedRoute.new,
};

class _Run(final WidgetTester tester, final Route<Object?> route) {
  final navigator = GlobalKey<NavigatorState>();
  final opener = FocusNode(debugLabel: 'opener');
  late final Duration Function() now = pinDeviceTime(tester);

  NavigatorState get nav => navigator.currentState!;

  Future<void> open({
    TextDirection direction = TextDirection.ltr,
    bool reduceMotion = false,
  }) async {
    addTearDown(opener.dispose);
    GlassTestWindows.iPhone.apply(tester);
    now();
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        textDirection: direction,
        traits: GlassTraitsOverrideData(reduceMotion: reduceMotion),
        home: Focus(focusNode: opener, child: const Text('home')),
      ),
    );
    opener.requestFocus();
    await tester.pump();
    unawaited(nav.push(route));
    await tester.settleMotion();
  }

  Rect get at => tester.getRect(find.byKey(_body));
}

Widget _content(BuildContext context) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    const Text('content'),
    GlassButton(onPressed: () {}, child: const Text('act')),
  ],
);

void main() {
  for (final MapEntry(key: name, value: make) in _makes.entries) {
    group('an own $name', () {
      testWidgets('has the focus, is read as a route, and gives the focus back '
          'as Escape closes it', (tester) async {
        final semantics = tester.ensureSemantics();
        final run = _Run(tester, make(_content));
        await run.open();
        expect(run.opener.hasFocus, isFalse);
        expect(
          find.semantics.byPredicate(
            (node) => node.getSemanticsData().flagsCollection.namesRoute,
          ),
          findsAtLeast(1),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.settleMotion();
        expect(run.route.isActive, isFalse);
        expect(run.opener.hasFocus, isTrue);
        semantics.dispose();
      });

      testWidgets("follows Android's back gesture, is caught by a finger as it "
          'returns, and goes on a commit', (tester) async {
        final run = _Run(tester, make(_content));
        await run.open();
        await backGesture(tester, 'startBackGesture');
        await backGesture(tester, 'updateBackGestureProgress', progress: 0.5);
        await tester.pumpMotionFrames(2);
        expect(run.nav.userGestureInProgress, isTrue);
        expect(find.text('home'), findsOneWidget);
        await backGesture(tester, 'cancelBackGesture');
        await tester.settleMotion();
        expect(run.nav.userGestureInProgress, isFalse);
        expect(run.route.isActive, isTrue);
        await backGesture(tester, 'startBackGesture');
        await backGesture(tester, 'updateBackGestureProgress', progress: 0.6);
        await tester.pumpMotionFrames(2);
        await backGesture(tester, 'commitBackGesture');
        await tester.settleMotion();
        expect(run.route.isActive, isFalse);
        expect(run.nav.userGestureInProgress, isFalse);
      });

      testWidgets('is let go of, caught on its way back and rests again', (
        tester,
      ) async {
        final run = _Run(tester, make(_content));
        await run.open();
        final rest = run.at;
        final by = name == 'unfold' ? const Offset(12, 0) : const Offset(0, 9);
        Future<TestGesture> pull(int pointer) async {
          final finger = await tester.createGesture(pointer: pointer);
          await finger.down(
            run.at.topLeft + const Offset(150, 200),
            timeStamp: run.now(),
          );
          for (var i = 0; i < 9; i++) {
            await finger.moveBy(by, timeStamp: run.now());
            await tester.pump(glassPumpStep);
          }
          for (var i = 0; i < 4; i++) {
            await finger.moveBy(-by / 9, timeStamp: run.now());
            await tester.pump(glassPumpStep);
          }
          return finger;
        }

        await (await pull(1)).up(timeStamp: run.now());
        await tester.pump(glassPumpStep);
        expect(run.at, isNot(rest));
        expect(run.nav.userGestureInProgress, isTrue);
        expect(find.text('home'), findsOneWidget);
        final again = await pull(2);
        final held = run.at;
        await tester.pumpMotionFrames(40);
        expect(run.at, rectMoreOrLessEquals(held, epsilon: 1));
        await again.cancel(timeStamp: run.now());
        await tester.settleMotion();
        expect(run.at, rectMoreOrLessEquals(rest, epsilon: 0.5));
        expect(run.nav.userGestureInProgress, isFalse);
        expect(run.route.isActive, isTrue);
      });

      testWidgets('hears the keyboard, and closes over it', (
        tester,
      ) async {
        final run = _Run(tester, make(_content));
        await run.open();
        double inset() => MediaQuery.viewInsetsOf(
          tester.element(find.text('content')),
        ).bottom;
        expect(inset(), 0);
        tester.setGlassKeyboardInset(336);
        await tester.settleMotion();
        expect(inset(), 336);
        run.nav.pop();
        await tester.settleMotion();
        expect(run.route.isActive, isFalse);
      });

      testWidgets('goes under a page and a sheet and comes back', (
        tester,
      ) async {
        final run = _Run(tester, make(_content));
        await run.open();
        final rest = run.at;
        unawaited(
          run.nav.push(
            GlassPageRoute<void>(builder: (_) => const Text('over')),
          ),
        );
        await tester.settleMotion();
        run.nav.pop();
        await tester.settleMotion();
        expect(run.at, rectMoreOrLessEquals(rest, epsilon: 0.01));
        unawaited(
          showGlassSheet<void>(
            context: tester.element(find.text('content')),
            builder: (_) => const Text('sheet'),
          ),
        );
        await tester.settleMotion();
        expect(find.text('sheet'), findsOneWidget);
        run.nav.pop();
        await tester.settleMotion();
        expect(run.at, rectMoreOrLessEquals(rest, epsilon: 0.01));
      });

      testWidgets('comes to rest under Reduce Motion and right to left', (
        tester,
      ) async {
        final run = _Run(tester, make(_content));
        await run.open(direction: TextDirection.rtl, reduceMotion: true);
        expect(run.at.top, greaterThanOrEqualTo(0));
        expect(tester.binding.hasScheduledFrame, isFalse);
      });
    });
  }
}
