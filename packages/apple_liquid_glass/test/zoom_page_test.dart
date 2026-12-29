import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart'
    show
        AnnotatedRegionLayer,
        ClipRRectLayer,
        Layer,
        OpacityLayer,
        RenderProxyBox;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'motion/fixtures/resolve_rounds.dart';
import 'support/device_time.dart';
import 'support/page_zoom.dart';

const _card = Key('card');
const _page = Key('page');

// Each case runs on flat glass and on the liquid renderer.
GlassRenderer _renderer = const FlatGlassRenderer();

Widget _app(GlobalKey<NavigatorState> navigator, MotionSource link) =>
    WidgetsApp(
      navigatorKey: navigator,
      color: const Color(0xFF000000),
      pageRouteBuilder: <T>(settings, builder) =>
          GlassPageRoute<T>(builder: builder, settings: settings),
      builder: (context, child) =>
          GlassScope(renderer: _renderer, child: child!),
      home: ColoredBox(
        color: const Color(0xFFF2F2F7),
        child: Align(
          alignment: const Alignment(0, -0.3),
          child: GlassZoomSource(
            source: link,
            borderRadius: BorderRadius.circular(16),
            child: const SizedBox(
              key: _card,
              width: 160,
              height: 100,
              child: ColoredBox(color: Color(0xFF3478F6)),
            ),
          ),
        ),
      ),
    );

Route<void> _route(MotionSource link, {Color? dim}) => GlassPageRoute<void>(
  source: link,
  zoomDimmingColor: dim,
  builder: (context) => const ColoredBox(
    key: _page,
    color: Color(0xFFFFFFFF),
    child: Center(child: Text('Detail')),
  ),
);

void main() {
  for (final renderer in const [FlatGlassRenderer(), LiquidGlassRenderer()]) {
    group('${renderer.runtimeType}', () {
      setUp(() => _renderer = renderer);
      _cases();
    });
  }
}

void _cases() {
  testWidgets('right to left a source whose corner is given by its start has '
      'it on the right', (tester) async {
    final link = MotionSource();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: Center(
          child: GlassZoomSource(
            source: link,
            borderRadius: const BorderRadiusDirectional.only(
              topStart: Radius.circular(16),
            ),
            child: const SizedBox(width: 160, height: 100),
          ),
        ),
      ),
    );
    expect(
      link.geometry!.borderRadius,
      const BorderRadius.only(topRight: Radius.circular(16)),
    );
  });

  testWidgets('the page grows out of the card and fills the screen; the card '
      'hides meanwhile', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    await tester.pumpWidget(_app(navigator, link));
    final card = tester.getRect(find.byKey(_card));
    navigator.currentState!.push(_route(link));
    await tester.pump();
    await tester.pump(glassPumpStep);
    final early = tester.getRect(find.byKey(_page));
    expect(early.width, lessThan(402));
    expect(early.width, greaterThan(card.width - 1));
    expect(
      await tester.settleMotion(),
      lessThan(90),
      reason: 'it rests within 90 frames',
    );
    expect(
      tester.getRect(find.byKey(_page)),
      const Rect.fromLTWH(0, 0, 402, 874),
    );
    expect(link.isHidden, isTrue);
  });

  testWidgets('a shown page at rest runs no resolve round for its source in '
      'frames drawn for something else', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    await tester.pumpWidget(_app(navigator, link));
    navigator.currentState!.push(_route(link));
    await tester.settleMotion();
    expect(
      await viewFlushesPerFrame(
        tester,
        frames: 4,
        frame: () => frameDrivenElsewhere(tester),
      ),
      [1, 1, 1, 1],
    );
  });

  testWidgets('a pop zooms back into the card, which shows again', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    await tester.pumpWidget(_app(navigator, link));
    final card = tester.getRect(find.byKey(_card));
    navigator.currentState!.push(_route(link));
    await tester.settleMotion();
    navigator.currentState!.pop();
    await tester.pumpMotionFrames(10);
    final shrinking = tester.getRect(find.byKey(_page));
    expect(shrinking.width, lessThan(402));
    await tester.settleMotion();
    expect(find.byKey(_page), findsNothing);
    expect(link.isHidden, isFalse);
    expect(tester.getRect(find.byKey(_card)), card);
  });

  testWidgets('a pop in the same frame as the push waits for it: the page '
      'fills the screen, then zooms back into the card, which shows again', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    await tester.pumpWidget(_app(navigator, link));
    final card = tester.getRect(find.byKey(_card));
    var popped = false;
    unawaited(
      navigator.currentState!.push(_route(link)).then((_) => popped = true),
    );
    navigator.currentState!.pop();
    await tester.pump();
    var widest = 0.0;
    var frames = 0;
    for (; frames < 200 && find.byKey(_page).evaluate().isNotEmpty; frames++) {
      await tester.pump(glassPumpStep);
      if (find.byKey(_page).evaluate().isEmpty) break;
      final page = tester.getRect(find.byKey(_page));
      if (page.width > widest) widest = page.width;
      if (page.width > 401.5) expect(link.isHidden, isTrue);
    }
    expect(widest, moreOrLessEquals(402, epsilon: 0.5));
    expect(frames, greaterThan(40), reason: 'the pop ran after the push');
    await tester.pumpMotionFrames(30);
    expect(find.byKey(_page), findsNothing);
    expect(link.isHidden, isFalse);
    expect(tester.getRect(find.byKey(_card)), card);
    expect(popped, isTrue);
  });

  testWidgets('a drag down past the threshold dismisses, a short one '
      'returns', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    await tester.pumpWidget(_app(navigator, link));
    navigator.currentState!.push(_route(link));
    await tester.settleMotion();
    final gesture = await tester.startGesture(const Offset(200, 400));
    for (var i = 0; i < 8; i++) {
      await gesture.moveBy(const Offset(0, 8));
      await tester.pump(glassPumpStep);
    }
    expect(tester.getRect(find.byKey(_page)).width, lessThan(402));
    await tester.pump(const Duration(milliseconds: 300));
    await gesture.up();
    await tester.settleMotion();
    expect(find.byKey(_page), findsOneWidget, reason: 'a short drag returns');
    expect(
      tester.getRect(find.byKey(_page)),
      const Rect.fromLTWH(0, 0, 402, 874),
    );
    await tester.flingFrom(const Offset(200, 300), const Offset(0, 300), 1500);
    await tester.settleMotion();
    expect(find.byKey(_page), findsNothing);
  });

  testWidgets('a touch cancelled past the threshold returns the page, as a '
      'sliding page does: a drag, a pinch', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    await tester.pumpWidget(_app(navigator, link));
    navigator.currentState!.push(_route(link));
    await tester.settleMotion();

    void returned(String reason) => expect(
      find.byKey(_page).evaluate().isEmpty
          ? null
          : tester.getRect(find.byKey(_page)),
      const Rect.fromLTWH(0, 0, 402, 874),
      reason: reason,
    );

    final drag = await tester.startGesture(const Offset(200, 300));
    for (var i = 0; i < 30; i++) {
      await drag.moveBy(const Offset(0, 10));
      await tester.pump(glassPumpStep);
    }
    await drag.cancel();
    await tester.settleMotion();
    returned('a drag 290 points down');

    final fingers = [
      await tester.startGesture(const Offset(150, 400), pointer: 1),
      await tester.startGesture(const Offset(250, 400), pointer: 2),
    ];
    for (var i = 0; i < 10; i++) {
      await fingers[0].moveBy(const Offset(4, 0));
      await fingers[1].moveBy(const Offset(-4, 0));
      await tester.pump(glassPumpStep);
    }
    for (final finger in fingers) {
      await finger.cancel();
    }
    await tester.settleMotion();
    returned('a pinch to a fifth');
  });

  testWidgets('a drag that lifts on the move after it began projects at the '
      "finger's speed, the travel before it began counted once", (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    await tester.pumpWidget(_app(navigator, link));
    navigator.currentState!.push(_route(link));
    await tester.settleMotion();
    final now = pinDeviceTime(tester);

    // 750 points a second: 8 points past the slop project to 82, short of
    // 150.
    final gesture = await tester.createGesture();
    await gesture.down(const Offset(200, 400), timeStamp: now());
    for (var i = 1; i <= 3; i++) {
      await tester.pump(const Duration(milliseconds: 8));
      await gesture.moveTo(Offset(200, 400 + 6.0 * i), timeStamp: now());
    }
    await gesture.up(timeStamp: now());
    await tester.settleMotion();
    expect(find.byKey(_page), findsOneWidget);
  });

  testWidgets('a drag from the leading edge takes the page with no cones '
      'and pops it only past 200 points from where it began, where a drag '
      'elsewhere pops past 150 (measured)', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    await tester.pumpWidget(_app(navigator, link));
    navigator.currentState!.push(_route(link));
    await tester.settleMotion();

    Future<void> edgeDrag(int moves) async {
      final gesture = await tester.startGesture(const Offset(5, 400));
      for (var i = 0; i < moves; i++) {
        await gesture.moveBy(const Offset(4, 0));
        await tester.pump(glassPumpStep);
      }
      expect(tester.getRect(find.byKey(_page)).width, lessThan(402));
      await gesture.up();
      await tester.settleMotion();
    }

    await edgeDrag(40);
    expect(find.byKey(_page), findsOneWidget, reason: '148 + 25 < 200');
    expect(
      tester.getRect(find.byKey(_page)),
      const Rect.fromLTWH(0, 0, 402, 874),
    );
    await edgeDrag(60);
    expect(find.byKey(_page), findsNothing, reason: '228 + 25 > 200');

    navigator.currentState!.push(_route(link));
    await tester.settleMotion();
    await tester.flingFrom(const Offset(5, 300), const Offset(0, 300), 1500);
    await tester.settleMotion();
    expect(
      find.byKey(_page),
      findsNothing,
      reason: 'a swipe down from the edge strip is the swipe down',
    );
  });

  testWidgets('two fingers pinching in shrink the page about the point '
      'between them, held over a quarter of its size by a rubber band, and '
      'pop it when released under half its size or 200 points lower; '
      'otherwise it returns (measured)', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    await tester.pumpWidget(_app(navigator, link));
    navigator.currentState!.push(_route(link));
    await tester.settleMotion();

    Future<List<TestGesture>> pinch(double span, {double drop = 0}) async {
      final fingers = [
        await tester.startGesture(const Offset(150, 400), pointer: 1),
        await tester.startGesture(const Offset(250, 400), pointer: 2),
      ];
      const steps = 10;
      final inward = (100 - span) / 2 / steps;
      for (var i = 0; i < steps; i++) {
        await fingers[0].moveBy(Offset(inward, drop / steps));
        await fingers[1].moveBy(Offset(-inward, drop / steps));
        await tester.pump(glassPumpStep);
      }
      // The page follows the fingers on the drag's tracking spring, so it
      // comes to the frame they hold a few frames after they stop.
      await tester.pumpMotionFrames(10);
      return fingers;
    }

    Future<void> release(List<TestGesture> fingers) async {
      for (final finger in fingers) {
        await finger.up();
      }
      await tester.settleMotion();
    }

    var fingers = await pinch(70);
    final held = tester.getRect(find.byKey(_page));
    expect(held.width, moreOrLessEquals(402 * 0.7, epsilon: 0.5));
    expect(
      held.center,
      offsetMoreOrLessEquals(
        const Offset(200 + 1 * 0.7, 400 + 37 * 0.7),
        epsilon: 0.5,
      ),
    );
    await release(fingers);
    expect(
      tester.getRect(find.byKey(_page)),
      const Rect.fromLTWH(0, 0, 402, 874),
    );

    await release(await pinch(70, drop: 250));
    expect(find.byKey(_page), findsNothing);

    navigator.currentState!.push(_route(link));
    await tester.settleMotion();
    fingers = await pinch(10);
    expect(
      tester.getRect(find.byKey(_page)).width,
      moreOrLessEquals(402 * 0.2048, epsilon: 0.5),
      reason: '0.1 shows 0.25 less a resisted 0.15 over 0.1',
    );
    await release(fingers);
    expect(find.byKey(_page), findsNothing);
  });

  testWidgets('a pinch whose one move closes the fingers to 0.4 of their '
      'span and lifts at once pops the page', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    await tester.pumpWidget(_app(navigator, link));
    navigator.currentState!.push(_route(link));
    await tester.settleMotion();

    final fingers = [
      await tester.startGesture(const Offset(150, 400), pointer: 1),
      await tester.startGesture(const Offset(250, 400), pointer: 2),
    ];
    await fingers[0].moveBy(const Offset(60, 0));
    await tester.pump(glassPumpStep);
    for (final finger in fingers) {
      await finger.up();
    }
    await tester.settleMotion();
    expect(find.byKey(_page), findsNothing);
  });

  Future<void> pushRefused(
    WidgetTester tester, {
    Color? dim,
  }) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    await tester.pumpWidget(_app(navigator, link));
    navigator.currentState!.push(
      GlassPageRoute<void>(
        source: link,
        zoomDismissShouldBegin: () => false,
        zoomDimmingColor: dim,
        builder: (context) => const ColoredBox(
          key: _page,
          color: Color(0xFFFFFFFF),
          child: Center(child: Text('Detail')),
        ),
      ),
    );
  }

  testWidgets('a gate that refuses keeps the page under a drag', (
    tester,
  ) async {
    await pushRefused(tester);
    await tester.settleMotion();
    await tester.flingFrom(const Offset(200, 300), const Offset(0, 300), 1500);
    await tester.settleMotion();
    expect(
      tester.getRect(find.byKey(_page)),
      const Rect.fromLTWH(0, 0, 402, 874),
    );
  });

  testWidgets("a route's own dimming color dims the page below", (
    tester,
  ) async {
    const dim = Color(0x40FF0000);
    await pushRefused(tester, dim: dim);
    await tester.pumpMotionFrames(20);
    expect(
      find.byType(Navigator),
      dimsThePageBelow(dim, strength: 0.9),
      reason: 'the dimming color of its own, near full strength',
    );
  });

  testWidgets('a page out of a card that a window turned since makes larger '
      'lands with its text as large as the card shows it', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    const label = Key('label');
    await tester.pumpWidget(
      WidgetsApp(
        navigatorKey: navigator,
        color: const Color(0xFF000000),
        pageRouteBuilder: <T>(settings, builder) =>
            GlassPageRoute<T>(builder: builder, settings: settings),
        builder: (context, child) =>
            GlassScope(renderer: _renderer, child: child!),
        // A cell of a grid: as wide as a third of the window, and square.
        home: Align(
          child: FractionallySizedBox(
            widthFactor: 1 / 3,
            child: AspectRatio(
              aspectRatio: 1,
              child: GlassZoomSource(
                source: link,
                child: const Center(child: Text('Card', key: label)),
              ),
            ),
          ),
        ),
      ),
    );
    navigator.currentState!.push(_route(link));
    await tester.settleMotion();
    tester.view.physicalSize = tester.view.physicalSize.flipped;
    await tester.settleMotion();
    navigator.currentState!.pop();
    var landing = 0.0;
    for (var i = 0; i < 200; i++) {
      await tester.pump(glassPumpStep);
      final shown = find.byKey(label);
      if (find.byKey(_page).evaluate().isEmpty) break;
      landing = tester.getRect(shown.last).height;
    }
    await tester.settleMotion();
    expect(
      landing,
      moreOrLessEquals(tester.getRect(find.byKey(label)).height, epsilon: 0.2),
    );
  });

  testWidgets('the page underneath recedes about its center while the page '
      'zooms over it, and comes back as it zooms out', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    await tester.pumpWidget(_app(navigator, link));
    final card = tester.getRect(find.byKey(_card));
    navigator.currentState!.push(_route(link));
    await tester.settleMotion();
    // At rest the page underneath stops painting; a finger that takes the
    // page shows it again, receded in full.
    final gesture = await tester.startGesture(const Offset(200, 400));
    await gesture.moveBy(const Offset(0, 12));
    await tester.pump(glassPumpStep);
    const scale = (402 - 104 / 3) / 402;
    const center = Offset(201, 437);
    // The zoom draws a copy of the card in the page; the source comes first.
    final receded = tester.getRect(find.byKey(_card).first);
    expect(receded.width, moreOrLessEquals(160 * scale, epsilon: 0.01));
    expect(
      receded.center,
      offsetMoreOrLessEquals(center + (card.center - center) * scale),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await gesture.up();
    await tester.settleMotion();
    navigator.currentState!.pop();
    await tester.settleMotion();
    expect(tester.getRect(find.byKey(_card).first), card);
  });

  testWidgets('under Reduce Motion the page fades in and out in place, the '
      'source left showing and the page underneath where it is', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData.fromView(
          tester.view,
        ).copyWith(disableAnimations: true),
        child: _app(navigator, link),
      ),
    );
    final card = tester.getRect(find.byKey(_card));
    navigator.currentState!.push(_route(link));
    await tester.pump();
    await tester.pumpMotionFrames(3);
    expect(
      tester.getRect(find.byKey(_page)),
      const Rect.fromLTWH(0, 0, 402, 874),
    );
    expect(link.isHidden, isFalse);
    expect(tester.getRect(find.byKey(_card).first), card);
    await tester.settleMotion();
    navigator.currentState!.pop();
    await tester.pumpMotionFrames(3);
    expect(
      tester.getRect(find.byKey(_page)),
      const Rect.fromLTWH(0, 0, 402, 874),
    );
    expect(tester.getRect(find.byKey(_card).first), card);
    await tester.settleMotion();
    expect(find.byKey(_page), findsNothing);
    expect(link.isHidden, isFalse);
  });

  for (final reduced in [true, false]) {
    testWidgets('Reduce Motion switched ${reduced ? 'on' : 'off'} while the '
        'page is open is how Back takes it away', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      const screen = Rect.fromLTWH(0, 0, 402, 874);
      final navigator = GlobalKey<NavigatorState>();
      final link = MotionSource();
      Widget app({required bool reduceMotion}) => MediaQuery(
        data: MediaQueryData.fromView(
          tester.view,
        ).copyWith(disableAnimations: reduceMotion),
        child: _app(navigator, link),
      );
      await tester.pumpWidget(app(reduceMotion: !reduced));
      final card = tester.getRect(find.byKey(_card));
      navigator.currentState!.push(_route(link));
      await tester.settleMotion();
      expect(link.isHidden, reduced);
      await tester.pumpWidget(app(reduceMotion: reduced));
      await tester.settleMotion();

      navigator.currentState!.pop();
      await tester.pump();
      expect(link.isHidden, !reduced);
      expect(tester.getRect(find.byKey(_page)), screen);
      expect(
        tester.getRect(find.byKey(_card).first).width,
        reduced ? card.width : lessThan(card.width * 0.95),
        reason: 'the page below stands as under any page that goes this way',
      );
      await tester.pumpMotionFrames(12);
      final page = tester.getRect(find.byKey(_page));
      if (reduced) {
        expect(page, screen, reason: 'it fades in place');
      } else {
        final left = (page.width - card.width) / (screen.width - card.width);
        expect(left, inExclusiveRange(0.05, 0.5));
        expect(
          (page.topCenter - card.topCenter).distance,
          closeTo(left * (screen.topCenter - card.topCenter).distance, 1),
          reason: 'its place goes back by as much of the way as its size',
        );
      }
      await tester.settleMotion();
      expect(find.byKey(_page), findsNothing);
      expect(link.isHidden, isFalse);
      expect(tester.getRect(find.byKey(_card)), card);
    });
  }

  testWidgets('a finger that takes a page opened under Reduce Motion hides its '
      'source under it, over a page that stands where it is, and Back shows it '
      'again', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData.fromView(
          tester.view,
        ).copyWith(disableAnimations: true),
        child: _app(navigator, link),
      ),
    );
    final card = tester.getRect(find.byKey(_card));
    navigator.currentState!.push(_route(link));
    await tester.settleMotion();
    final gesture = await tester.startGesture(const Offset(200, 400));
    await gesture.moveBy(const Offset(0, 12));
    await tester.pump(glassPumpStep);
    expect(link.isHidden, isTrue);
    expect(tester.getRect(find.byKey(_card).first), card);
    await gesture.moveBy(const Offset(0, 60));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.getRect(find.byKey(_page)).width, lessThan(395));
    expect(tester.getRect(find.byKey(_card).first), card);
    await gesture.up();
    await tester.settleMotion();
    navigator.currentState!.pop();
    await tester.pump();
    expect(link.isHidden, isFalse);
    await tester.settleMotion();
    expect(find.byKey(_page), findsNothing);
  });

  testWidgets('under Reduce Motion the page below is as dim under a finger as '
      'without it', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    const dim = Color(0x40FF0000);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData.fromView(
          tester.view,
        ).copyWith(disableAnimations: true),
        child: _app(navigator, link),
      ),
    );
    navigator.currentState!.push(_route(link, dim: dim));
    await tester.settleMotion();
    final gesture = await tester.startGesture(const Offset(200, 400));
    addTearDown(gesture.cancel);
    await gesture.moveBy(const Offset(0, 12));
    await gesture.moveBy(const Offset(0, 60));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(Navigator), dimsThePageBelow(dim, strength: 0.99));
  });

  testWidgets('a finger that takes a page still fading in under Reduce Motion '
      'and throws it away never hides its source beside it', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    await tester.pumpWidget(
      MediaQuery(
        data: MediaQueryData.fromView(
          tester.view,
        ).copyWith(disableAnimations: true),
        child: _app(navigator, link),
      ),
    );
    navigator.currentState!.push(_route(link));
    await tester.pump();
    await tester.pumpMotionFrames(6);
    final gesture = await tester.startGesture(const Offset(200, 400));
    for (var i = 0; i < 8; i++) {
      await gesture.moveBy(const Offset(0, 30));
      await tester.pump(glassPumpStep);
      expect(link.isHidden, isFalse, reason: 'under the finger, frame $i');
    }
    expect(tester.getRect(find.byKey(_page)).width, lessThan(395));
    await gesture.up();
    for (var i = 0; i < 60; i++) {
      await tester.pump(glassPumpStep);
      expect(link.isHidden, isFalse, reason: 'let go, frame $i');
    }
    await tester.settleMotion();
    expect(find.byKey(_page), findsNothing);
  });

  testWidgets('a bar button zooms the page out of its place in the bar', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    await tester.pumpWidget(
      WidgetsApp(
        navigatorKey: navigator,
        color: const Color(0xFF000000),
        pageRouteBuilder: <T>(settings, builder) =>
            GlassPageRoute<T>(builder: builder, settings: settings),
        builder: (context, child) =>
            GlassScope(renderer: _renderer, child: child!),
        home: GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Notes'),
            trailing: [
              GlassBarItem(
                icon: const SizedBox.square(key: Key('new'), dimension: 22),
                semanticLabel: 'New',
                zoomSource: link,
                onPressed: () {},
              ),
            ],
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.pumpMotionFrames(2);
    final button = tester.getRect(find.byKey(const Key('new')));
    navigator.currentState!.push(_route(link));
    await tester.pump();
    await tester.pump(glassPumpStep);
    final early = tester.getRect(find.byKey(_page));
    expect(early.width, lessThan(200));
    expect((early.center - button.center).distance, lessThan(60));
    await tester.settleMotion();
    expect(
      tester.getRect(find.byKey(_page)),
      const Rect.fromLTWH(0, 0, 402, 874),
    );
    navigator.currentState!.pop();
    await tester.pumpMotionFrames(12);
    final late = tester.getRect(find.byKey(_page));
    expect(late.width, lessThan(260));
    expect((late.center - button.center).distance, lessThan(120));
    await tester.settleMotion();
    expect(find.byKey(_page), findsNothing);
    expect(find.byKey(const Key('new')), findsOneWidget);
  });

  testWidgets('a page out of a glass button looks for its glass as the zoom '
      'starts and turns, and not in every frame', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    var asked = 0;
    await tester.pumpWidget(
      WidgetsApp(
        navigatorKey: navigator,
        color: const Color(0xFF000000),
        pageRouteBuilder: <T>(settings, builder) =>
            GlassPageRoute<T>(builder: builder, settings: settings),
        builder: (context, child) =>
            GlassScope(renderer: _renderer, child: child!),
        home: Center(
          child: GlassZoomSource(
            source: link,
            child: _Asked(
              onAsked: () => asked++,
              child: GlassButton(onPressed: () {}, child: const Text('Open')),
            ),
          ),
        ),
      ),
    );
    // What follows the source asks where it is three or four times a frame, and
    // for the corners of its glass each time.
    Future<void> zooms(String way) async {
      await tester.pump(glassPumpStep);
      for (var i = 0; i < 12; i++) {
        asked = 0;
        await tester.pump(glassPumpStep);
        expect(asked, inInclusiveRange(1, 4), reason: '$way, frame $i');
      }
      await tester.settleMotion();
    }

    await tester.settleMotion();
    unawaited(navigator.currentState!.push(_route(link)));
    await zooms('out');
    navigator.currentState!.pop();
    await zooms('back');
  });

  testWidgets('a page out of a glass button starts as its capsule and lands '
      'in it', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final link = MotionSource();
    late BuildContext home;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        pageRouteBuilder: <T>(settings, builder) =>
            GlassPageRoute<T>(builder: builder, settings: settings),
        builder: (context, child) =>
            GlassScope(renderer: _renderer, child: child!),
        home: Builder(
          builder: (context) {
            home = context;
            return Center(
              child: GlassZoomSource(
                source: link,
                child: GlassButton(
                  onPressed: () {},
                  child: const SizedBox(width: 120, height: 20),
                ),
              ),
            );
          },
        ),
      ),
    );
    final button = link.geometry!.rect;
    final half = button.height / 2;
    expect(link.geometry!.borderRadius, BorderRadius.circular(half));

    // The container the zoom clips the page to, where it is no larger than
    // the button.
    Iterable<RRect> landed() => tester.layers
        .whereType<ClipRRectLayer>()
        .map((layer) => layer.clipRRect!)
        .where((clip) => clip.width < button.width + 1);
    final navigator = Navigator.of(home);
    unawaited(navigator.push(_route(link)));
    await tester.pump();
    expect(landed().single.tlRadiusX, moreOrLessEquals(half, epsilon: 0.5));
    await tester.settleMotion();
    expect(landed(), isEmpty);

    navigator.pop();
    var frames = 0;
    while (link.isHidden) {
      await tester.pump(glassPumpStep);
      for (final clip in landed()) {
        frames++;
        expect(clip.tlRadiusX, moreOrLessEquals(half, epsilon: 1));
        expect(clip.brRadiusX, moreOrLessEquals(half, epsilon: 1));
      }
    }
    expect(frames, greaterThan(3));
  });

  testWidgets("a bar button zooms the page out of its capsule and back into "
      "it: the bar hides the capsule's glass while the page holds it", (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    await tester.pumpWidget(
      WidgetsApp(
        navigatorKey: navigator,
        color: const Color(0xFF000000),
        pageRouteBuilder: <T>(settings, builder) =>
            GlassPageRoute<T>(builder: builder, settings: settings),
        builder: (context, child) =>
            GlassScope(renderer: _renderer, child: child!),
        home: GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Notes'),
            trailing: [
              GlassBarItem(
                icon: const SizedBox.square(key: Key('new'), dimension: 22),
                semanticLabel: 'New',
                zoomSource: link,
                onPressed: () {},
              ),
            ],
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.settleMotion();
    final glyph = tester.getRect(find.byKey(const Key('new')));
    Iterable<Rect> capsules() => [
      for (final probe in tester.probeGlassContainers(
        find.byType(GlassContainer),
      ))
        for (final body in probe.unions)
          if (body.frame.rect != null && body.isShown) body.scaledRect,
    ].where((rect) => rect.contains(glyph.center));
    final capsule = capsules().single;
    expect(capsule.width, greaterThan(glyph.width + 8));
    expect(link.geometry?.rect, rectMoreOrLessEquals(capsule, epsilon: 0.01));
    navigator.currentState!.push(_route(link));
    await tester.pump();
    await tester.pump(glassPumpStep);
    expect(link.isHidden, isTrue);
    expect(capsules(), isEmpty);
    await tester.settleMotion();
    navigator.currentState!.pop();
    await tester.pumpMotionFrames(6);
    expect(link.isHidden, isTrue);
    expect(capsules(), isEmpty);
    await tester.settleMotion();
    expect(link.isHidden, isFalse);
    expect(capsules().single, rectMoreOrLessEquals(capsule, epsilon: 0.01));
  });

  testWidgets("a page carries the bar button it grows out of whole, whatever "
      "the page's own bar shows", (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    // How much of the button's glyph shows in each frame, as it goes and as it
    // comes back.
    Future<List<double>> shown({required bool withBar}) async {
      final navigator = GlobalKey<NavigatorState>();
      final link = MotionSource();
      const icon = AnnotatedRegion<String>(
        value: 'new',
        child: SizedBox.square(
          dimension: 22,
          child: ColoredBox(color: Color(0xFF3478F6)),
        ),
      );
      await tester.pumpWidget(
        WidgetsApp(
          key: UniqueKey(),
          navigatorKey: navigator,
          color: const Color(0xFF000000),
          pageRouteBuilder: <T>(settings, builder) =>
              GlassPageRoute<T>(builder: builder, settings: settings),
          builder: (context, child) =>
              GlassScope(renderer: _renderer, child: child!),
          home: GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: const Text('Notes'),
              trailing: [
                GlassBarItem(
                  key: const ValueKey('new'),
                  icon: icon,
                  semanticLabel: 'New',
                  zoomSource: link,
                  onPressed: () {},
                ),
              ],
            ),
            child: const SizedBox.expand(),
          ),
        ),
      );
      await tester.settleMotion();
      double glyph() {
        var most = 0.0;
        for (final region
            in tester.layers.whereType<AnnotatedRegionLayer<String>>()) {
          var opacity = 1.0;
          for (Layer? at = region; at != null; at = at.parent) {
            if (at is OpacityLayer) opacity *= at.alpha! / 255;
          }
          most = math.max(most, opacity);
        }
        return most;
      }

      final frames = <double>[];
      Future<void> watch() async {
        for (var frame = 0; frame < 24; frame++) {
          await tester.pump(glassPumpStep);
          frames.add(glyph());
        }
        await tester.settleMotion();
      }

      expect(glyph(), 1);
      navigator.currentState!.push(
        GlassPageRoute<void>(
          source: link,
          builder: (_) => withBar
              ? GlassPageScaffold(
                  navigationBar: GlassNavigationBar(
                    title: const Text('Note'),
                    trailing: [
                      GlassBarItem(
                        icon: const SizedBox.square(dimension: 22),
                        semanticLabel: 'Share',
                        onPressed: () {},
                      ),
                    ],
                  ),
                  child: const SizedBox.expand(),
                )
              : const ColoredBox(color: Color(0xFFFFFFFF)),
        ),
      );
      await watch();
      navigator.currentState!.pop();
      await watch();
      return frames;
    }

    final alone = await shown(withBar: false);
    expect(alone.first, greaterThan(0.9));
    expect(alone.last, greaterThan(0.9));
    final frames = await shown(withBar: true);
    for (final (frame, opacity) in frames.indexed) {
      expect(
        opacity,
        moreOrLessEquals(alone[frame], epsilon: 0.02),
        reason: 'frame $frame',
      );
    }
  });

  testWidgets('a page grows out of a prominent bar button in its tint', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    const tint = Color(0xFF3478F6);
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        home: GlassPageScaffold(
          toolbar: GlassToolbar(
            items: [
              GlassBarItem.prominent(
                icon: const SizedBox.square(dimension: 22),
                semanticLabel: 'New',
                tint: tint,
                zoomSource: link,
                onPressed: () {},
              ),
            ],
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.settleMotion();
    // The tints of the glass that the page carries of the button.
    Set<Color?> carried() => {
      for (final surface in tester.widgetList<GlassSurface>(
        find.descendant(
          of: find.byWidgetPredicate(
            (widget) => '${widget.runtimeType}' == '_CapsuleLook',
          ),
          matching: find.byType(GlassSurface),
        ),
      ))
        surface.glass.tint,
    };
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          source: link,
          builder: (_) => const GlassPageScaffold(
            navigationBar: GlassNavigationBar(title: Text('Note')),
            child: SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.pump();
    for (var frame = 0; frame < 4; frame++) {
      await tester.pump(glassPumpStep);
      expect(carried(), {tint}, reason: 'frame $frame');
    }
    await tester.settleMotion();
    navigator.currentState!.pop();
    await tester.pump();
    for (var frame = 0; frame < 4; frame++) {
      await tester.pump(glassPumpStep);
      expect(carried(), {tint}, reason: 'frame $frame back');
    }
    await tester.settleMotion();
  });

  Route<void> listRoute(
    MotionSource link, {
    int rows = 40,
    bool? primary,
  }) => GlassPageRoute<void>(
    source: link,
    builder: (context) => ColoredBox(
      key: _page,
      color: const Color(0xFFFFFFFF),
      child: ListView(
        primary: primary,
        children: [
          for (var i = 0; i < rows; i++)
            SizedBox(height: 44, child: Text('Row $i')),
        ],
      ),
    ),
  );

  ScrollPosition listOf(WidgetTester tester) => tester
      .state<ScrollableState>(
        find.descendant(
          of: find.byKey(_page),
          matching: find.bySubtype<Scrollable>(),
        ),
      )
      .position;

  Future<TestGesture> dragDown(
    WidgetTester tester,
    double travel,
    double step,
  ) async {
    final gesture = await tester.startGesture(const Offset(200, 400));
    for (var moved = 0.0; moved < travel; moved += step) {
      await gesture.moveBy(Offset(0, step));
      await tester.pump(glassPumpStep);
    }
    return gesture;
  }

  // A frame apart, 3 points a move project short of 150 points, 10 and 24
  // past them.
  for (final (step, closes) in [(3.0, false), (10.0, true), (24.0, true)]) {
    testWidgets('over a list at its top a swipe down in $step point steps '
        'shrinks the page, the list kept still, and lets it go where its '
        'travel and speed project past 150 points', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final navigator = GlobalKey<NavigatorState>();
      final link = MotionSource();
      await tester.pumpWidget(_app(navigator, link));
      navigator.currentState!.push(listRoute(link));
      await tester.settleMotion();
      final gesture = await dragDown(tester, 120, step);
      expect(tester.getRect(find.byKey(_page)).width, lessThan(395));
      expect(listOf(tester).pixels, 0);
      await gesture.up();
      await tester.settleMotion();
      if (closes) {
        expect(find.byKey(_page), findsNothing);
        expect(link.isHidden, isFalse);
      } else {
        expect(
          tester.getRect(find.byKey(_page)),
          const Rect.fromLTWH(0, 0, 402, 874),
        );
      }
    });
  }

  testWidgets('over a list at its top a cancelled swipe down returns the '
      'page', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    await tester.pumpWidget(_app(navigator, link));
    navigator.currentState!.push(listRoute(link));
    await tester.settleMotion();
    final gesture = await dragDown(tester, 300, 10);
    await gesture.cancel();
    await tester.settleMotion();
    expect(find.byKey(_page), findsOneWidget);
    expect(
      tester.getRect(find.byKey(_page)),
      const Rect.fromLTWH(0, 0, 402, 874),
    );
  });

  for (final (what, listed) in [('it', false), ('the list under it', true)]) {
    for (final gone in ['page', 'app', if (listed) 'list']) {
      testWidgets('a finger holds a zoomed page by $what as the $gone goes', (
        tester,
      ) async {
        GlassTestWindows.iPhone.apply(tester);
        final navigator = GlobalKey<NavigatorState>();
        final link = MotionSource();
        final loading = ValueNotifier(false);
        addTearDown(loading.dispose);
        await tester.pumpWidget(_app(navigator, link));
        final route = GlassPageRoute<void>(
          source: link,
          builder: (context) => ColoredBox(
            key: _page,
            color: const Color(0xFFFFFFFF),
            child: ValueListenableBuilder(
              valueListenable: loading,
              builder: (context, loading, child) => loading || !listed
                  ? const SizedBox.expand()
                  : ListView(
                      children: [
                        for (var i = 0; i < 40; i++)
                          SizedBox(height: 44, child: Text('Row $i')),
                      ],
                    ),
            ),
          ),
        );
        unawaited(navigator.currentState!.push(route));
        await tester.settleMotion();
        final finger = await tester.startGesture(const Offset(200, 300));
        for (var i = 0; i < 12; i++) {
          await finger.moveBy(const Offset(0, 8));
          await tester.pump(glassPumpStep);
        }
        expect(navigator.currentState!.userGestureInProgress, isTrue);
        switch (gone) {
          case 'page':
            navigator.currentState!.removeRoute(route);
          case 'app':
            await tester.pumpWidget(const SizedBox());
          case 'list':
            loading.value = true;
        }
        await tester.pump(glassPumpStep);
        expect(tester.takeException(), isNull);
        await finger.up();
        if (gone == 'app') return;
        await tester.settleMotion();
        expect(navigator.currentState!.userGestureInProgress, isFalse);
        final page = find.byKey(_page);
        if (gone == 'page') {
          expect(page, findsNothing);
          expect(link.isHidden, isFalse);
        } else {
          expect(tester.getRect(page), const Rect.fromLTWH(0, 0, 402, 874));
          expect(route.animation!.status, AnimationStatus.completed);
          await tester.dragGlassZoomClosed(page);
          expect(page, findsNothing);
        }
      });
    }
  }

  for (final primary in [null, true]) {
    testWidgets('on a desktop a list, which Flutter gives the primary '
        'controller where primary is true, hands on a swipe down from its top: '
        'primary $primary', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final navigator = GlobalKey<NavigatorState>();
      final link = MotionSource();
      await tester.pumpWidget(_app(navigator, link));
      navigator.currentState!.push(listRoute(link, primary: primary));
      await tester.settleMotion();
      final gesture = await dragDown(tester, 120, 10);
      expect(tester.getRect(find.byKey(_page)).width, lessThan(395));
      expect(listOf(tester).pixels, 0);
      await gesture.up();
      await tester.settleMotion();
      expect(find.byKey(_page), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
  }

  testWidgets('over a list scrolled down the list scrolls and the page '
      'stays, also when the same drag carries the list past its top', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    await tester.pumpWidget(_app(navigator, link));
    navigator.currentState!.push(listRoute(link));
    await tester.settleMotion();
    for (final step in [3.0, 24.0]) {
      listOf(tester).jumpTo(300);
      await tester.pump();
      var gesture = await dragDown(tester, 120, step);
      expect(
        tester.getRect(find.byKey(_page)),
        const Rect.fromLTWH(0, 0, 402, 874),
      );
      expect(listOf(tester).pixels, lessThan(300));
      await gesture.up();
      await tester.settleMotion();
      listOf(tester).jumpTo(100);
      await tester.pump();
      gesture = await dragDown(tester, 300, step);
      expect(listOf(tester).pixels, 0);
      expect(
        tester.getRect(find.byKey(_page)),
        const Rect.fromLTWH(0, 0, 402, 874),
      );
      await gesture.up();
      await tester.settleMotion();
    }
    expect(find.byKey(_page), findsOneWidget);
  });

  testWidgets('a swipe down between the rows of a scrolled list scrolls it '
      'as one on a row does', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    await tester.pumpWidget(_app(navigator, link));
    navigator.currentState!.push(
      GlassPageRoute<void>(
        source: link,
        builder: (context) => ColoredBox(
          key: _page,
          color: const Color(0xFFFFFFFF),
          child: ListView.separated(
            itemCount: 40,
            itemBuilder: (context, i) =>
                SizedBox(height: 60, child: Text('Row $i')),
            separatorBuilder: (context, i) => const SizedBox(height: 40),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    listOf(tester).jumpTo(700);
    await tester.pump();
    // The finger lands in the middle of a gap of 40.
    final row = tester.getRect(find.text('Row 10'));
    listOf(tester).jumpTo(700 + row.bottom - 380);
    await tester.pump();
    final from = listOf(tester).pixels;
    final gesture = await dragDown(tester, 120, 4);
    expect(
      tester.getRect(find.byKey(_page)),
      const Rect.fromLTWH(0, 0, 402, 874),
    );
    expect(listOf(tester).pixels, lessThan(from - 90));
    await gesture.up();
    await tester.settleMotion();
    expect(find.byKey(_page), findsOneWidget);
  });

  for (final own in [false, true]) {
    testWidgets('a page of one box scrolls as a list does and hands on a swipe '
        'down from its top${own ? ', its controller its own' : ''}', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      final navigator = GlobalKey<NavigatorState>();
      final link = MotionSource();
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(_app(navigator, link));
      navigator.currentState!.push(
        GlassPageRoute<void>(
          source: link,
          builder: (context) => ColoredBox(
            key: _page,
            color: const Color(0xFFFFFFFF),
            child: SingleChildScrollView(
              controller: own ? scroll : null,
              child: Column(
                children: [
                  for (var i = 0; i < 40; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 40),
                      child: SizedBox(height: 60, child: Text('Row $i')),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      for (final step in [3.0, 24.0]) {
        listOf(tester).jumpTo(700);
        await tester.pump();
        final gesture = await dragDown(tester, 120, step);
        expect(
          tester.getRect(find.byKey(_page)),
          const Rect.fromLTWH(0, 0, 402, 874),
        );
        expect(listOf(tester).pixels, lessThan(610));
        await gesture.up();
        await tester.settleMotion();
      }
      listOf(tester).jumpTo(0);
      await tester.pump();
      final gesture = await dragDown(tester, 120, 10);
      expect(tester.getRect(find.byKey(_page)).width, lessThan(395));
      await gesture.up();
      await tester.settleMotion();
      expect(find.byKey(_page), findsNothing);
    });
  }

  testWidgets('a wheel and lines of text in a zoomed page keep a swipe down', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    final text = TextEditingController(
      text: [for (var i = 0; i < 80; i++) 'Line $i'].join('\n'),
    );
    addTearDown(text.dispose);
    await tester.pumpWidget(_app(navigator, link));
    for (final inner in [
      GlassPicker(
        columns: [
          GlassPickerColumn(
            titles: [for (var i = 0; i < 40; i++) 'Row $i'],
            value: 20,
            onChanged: (_) {},
          ),
        ],
      ),
      GlassTextView(controller: text),
    ]) {
      navigator.currentState!.push(
        GlassPageRoute<void>(
          source: link,
          builder: (context) => ColoredBox(
            key: _page,
            color: const Color(0xFFFFFFFF),
            child: Center(child: inner),
          ),
        ),
      );
      await tester.settleMotion();
      listOf(tester).jumpTo(400);
      await tester.pump();
      final gesture = await dragDown(tester, 80, 8);
      expect(
        tester.getRect(find.byKey(_page)),
        const Rect.fromLTWH(0, 0, 402, 874),
        reason: '${inner.runtimeType}',
      );
      expect(
        listOf(tester).pixels,
        lessThan(380),
        reason: '${inner.runtimeType}',
      );
      await gesture.up();
      await tester.settleMotion();
      navigator.currentState!.pop();
      await tester.settleMotion();
    }
  });

  testWidgets('over a list a mouse, which no list drags, shrinks the page; '
      "a trackpad's pan at the list's top is the list's", (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    await tester.pumpWidget(_app(navigator, link));
    navigator.currentState!.push(
      GlassPageRoute<void>(
        source: link,
        builder: (context) => ListView(
          key: _page,
          physics: const BouncingScrollPhysics(),
          children: [
            for (var i = 0; i < 40; i++)
              SizedBox(height: 44, child: Text('Row $i')),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    final mouse = await tester.startGesture(
      const Offset(200, 400),
      kind: PointerDeviceKind.mouse,
    );
    for (var i = 0; i < 6; i++) {
      await mouse.moveBy(const Offset(0, 10));
      await tester.pump(glassPumpStep);
    }
    expect(tester.getRect(find.byKey(_page)).width, lessThan(395));
    expect(listOf(tester).pixels, 0);
    await mouse.up();
    await tester.settleMotion();
    expect(
      tester.getRect(find.byKey(_page)),
      const Rect.fromLTWH(0, 0, 402, 874),
    );
    final trackpad = await tester.createGesture(
      kind: PointerDeviceKind.trackpad,
    );
    await trackpad.panZoomStart(const Offset(200, 400));
    for (var i = 1; i <= 12; i++) {
      await trackpad.panZoomUpdate(
        const Offset(200, 400),
        pan: Offset(0, 10.0 * i),
      );
      await tester.pump(glassPumpStep);
    }
    expect(listOf(tester).pixels, lessThan(-5), reason: 'the list bounces');
    expect(
      tester.getRect(find.byKey(_page)),
      const Rect.fromLTWH(0, 0, 402, 874),
    );
    await trackpad.panZoomEnd();
    await tester.settleMotion();
    expect(find.byKey(_page), findsOneWidget);
  });

  testWidgets('over a list too short to scroll a swipe down shrinks the '
      'page', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    await tester.pumpWidget(_app(navigator, link));
    navigator.currentState!.push(listRoute(link, rows: 3));
    await tester.settleMotion();
    final gesture = await dragDown(tester, 120, 10);
    expect(tester.getRect(find.byKey(_page)).width, lessThan(395));
    await gesture.up();
    await tester.settleMotion();
  });

  testWidgets('over a list a gate that refuses leaves the swipe to the '
      'list', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    await tester.pumpWidget(_app(navigator, link));
    navigator.currentState!.push(
      GlassPageRoute<void>(
        source: link,
        zoomDismissShouldBegin: () => false,
        builder: (context) => ListView(
          key: _page,
          children: [
            for (var i = 0; i < 40; i++)
              SizedBox(height: 44, child: Text('Row $i')),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    listOf(tester).jumpTo(300);
    await tester.pump();
    final gesture = await dragDown(tester, 120, 10);
    expect(
      tester.getRect(find.byKey(_page)),
      const Rect.fromLTWH(0, 0, 402, 874),
    );
    expect(listOf(tester).pixels, lessThan(300));
    await gesture.up();
    await tester.pumpMotionFrames(30);
    listOf(tester).jumpTo(0);
    await tester.pump();
    await tester.flingFrom(const Offset(200, 300), const Offset(0, 300), 1500);
    await tester.settleMotion();
    expect(
      tester.getRect(find.byKey(_page)),
      const Rect.fromLTWH(0, 0, 402, 874),
    );
  });

  testWidgets('without an attached source the page slides', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(navigator, MotionSource()));
    navigator.currentState!.push(_route(MotionSource()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final rect = tester.getRect(find.byKey(_page));
    expect(rect.width, closeTo(402, 1e-9), reason: 'a slide keeps the width');
    expect(rect.left, greaterThan(0));
    await tester.settleMotion();
  });

  testWidgets('out of a source scrolled below the window the page zooms, and '
      'the source hides', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final link = MotionSource();
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        home: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.only(top: 900),
            child: Center(
              child: GlassZoomSource(
                source: link,
                child: const SizedBox.square(dimension: 100),
              ),
            ),
          ),
        ),
      ),
    );
    unawaited(navigator.currentState!.push(_route(link)));
    await tester.pumpMotionFrames(6);
    expect(link.isHidden, isTrue);
    expect(tester.getRect(find.byKey(_page)).width, lessThan(402));
    await tester.settleMotion();
    expect(link.isHidden, isTrue);
  });
}

/// Tells of each time anything asks where [child], or a box in it, is on the
/// screen.
class const _Asked({required final VoidCallback onAsked, super.child})
    extends SingleChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderAsked(onAsked);
}

class _RenderAsked(final VoidCallback onAsked) extends RenderProxyBox {
  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) {
    onAsked();
    super.applyPaintTransform(child, transform);
  }
}
