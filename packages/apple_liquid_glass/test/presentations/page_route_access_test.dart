import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  Future<({GlobalKey<NavigatorState> navigator, FocusNode opener})> open(
    WidgetTester tester, {
    TextDirection direction = TextDirection.ltr,
  }) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final opener = FocusNode(debugLabel: 'opener');
    addTearDown(opener.dispose);
    await tester.pumpWidget(
      overlayApp(navigator, opener: opener, direction: direction),
    );
    opener.requestFocus();
    await tester.pump();
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          builder: (context) => const ColoredBox(
            color: Color(0xFFFFFFFF),
            child: Center(child: Text('Page')),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    return (navigator: navigator, opener: opener);
  }

  double left(WidgetTester tester) => tester.getTopLeft(find.text('Page')).dx;

  testWidgets('Escape pops the page and focus goes back to the opener', (
    tester,
  ) async {
    final page = await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.settleMotion();
    expect(find.text('Page'), findsNothing);
    expect(page.opener.hasPrimaryFocus, isTrue);
  });

  testWidgets('predictive back slides the page with the gesture and pops it '
      'on commit', (tester) async {
    final page = await open(tester);
    final rest = left(tester);
    final navigator = page.navigator.currentState!;
    await backTo(tester, 0.3);
    expect(navigator.userGestureInProgress, isTrue);
    final moved = left(tester) - rest;
    expect(moved, closeTo(0.3 * 402, 1));
    expect(find.text('Opener'), findsOneWidget);
    await backGesture(tester, 'commitBackGesture');
    await tester.settleMotion();
    expect(find.text('Page'), findsNothing);
    expect(navigator.userGestureInProgress, isFalse);
  });

  testWidgets('in right to left the page slides toward the left', (
    tester,
  ) async {
    await open(tester, direction: TextDirection.rtl);
    final rest = left(tester);
    await backTo(tester, 0.3);
    expect(left(tester) - rest, closeTo(-0.3 * 402, 1));
    await backGesture(tester, 'commitBackGesture');
    await tester.settleMotion();
    expect(find.text('Page'), findsNothing);
  });

  testWidgets('a sheet removed under a back gesture leaves the one on it at '
      'rest', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final home = GlobalKey();
    final content = GlobalKey();
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        home: SizedBox.expand(key: home),
      ),
    );
    final below = glassSheetRoute<void>(
      context: home.currentContext!,
      builder: (_) => SizedBox.expand(key: content),
    );
    unawaited(navigator.currentState!.push(below));
    await tester.settleMotion();
    await backTo(tester, 0.3);
    unawaited(
      navigator.currentState!.push(
        glassSheetRoute<void>(
          context: content.currentContext!,
          builder: (_) => const SizedBox.expand(),
        ),
      ),
    );
    await tester.pumpMotionFrames(60);
    navigator.currentState!.removeRoute(below);
    await tester.settleMotion();
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(navigator.currentState!.userGestureInProgress, isFalse);
  });

  testWidgets('a page pushed over a back gesture on a cover ends it', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      GlassTestApp(navigatorKey: navigator, home: const SizedBox.expand()),
    );
    unawaited(
      navigator.currentState!.push(
        glassFullScreenRoute<void>(builder: (_) => const SizedBox.expand()),
      ),
    );
    await tester.settleMotion();
    await backTo(tester, 0.3);
    final page = GlassPageRoute<void>(builder: (_) => const SizedBox.expand());
    unawaited(navigator.currentState!.push(page));
    await tester.pumpMotionFrames(60);
    await backGesture(tester, 'cancelBackGesture');
    await tester.settleMotion();
    expect(page.isCurrent, isTrue);
    expect(navigator.currentState!.userGestureInProgress, isFalse);
  });

  group('the page a gesture reveals has the focus', () {
    /// Shows a page over the home and [over] on it, and whether the page has
    /// the focus once [goes] has taken [over] away.
    Future<bool> focused(
      WidgetTester tester,
      Route<void> Function(MotionSource source) over,
      Future<void> Function(NavigatorState navigator) goes,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      final navigator = GlobalKey<NavigatorState>();
      final source = MotionSource();
      await tester.pumpWidget(
        GlassTestApp(navigatorKey: navigator, home: const SizedBox.expand()),
      );
      final page = GlassPageRoute<void>(
        builder: (_) => Center(
          child: GlassZoomSource(
            source: source,
            child: const SizedBox(width: 100, height: 50),
          ),
        ),
      );
      unawaited(navigator.currentState!.push(page));
      await tester.settleMotion();
      unawaited(navigator.currentState!.push(over(source)));
      await tester.settleMotion();
      await goes(navigator.currentState!);
      await tester.settleMotion();
      expect(page.isCurrent, isTrue);
      final has = FocusManager.instance.primaryFocus?.context;
      return has != null && ModalRoute.of(has) == page;
    }

    testWidgets('as a finger drags a zoomed page down', (tester) async {
      Future<void> drag(NavigatorState _) => tester.timedDragFrom(
        const Offset(200, 300),
        const Offset(0, 400),
        const Duration(milliseconds: 200),
      );
      expect(
        await focused(
          tester,
          (source) => GlassPageRoute<void>(
            source: source,
            builder: (_) => const SizedBox.expand(),
          ),
          drag,
        ),
        isTrue,
      );
    });

    testWidgets('as code pops in the frame that ends the gesture', (
      tester,
    ) async {
      expect(
        await focused(
          tester,
          (_) => GlassPageRoute<void>(builder: (_) => const SizedBox.expand()),
          (navigator) async {
            navigator.didStartUserGesture();
            await tester.pump();
            navigator
              ..didStopUserGesture()
              ..pop();
          },
        ),
        isTrue,
      );
    });
  });

  testWidgets('a button that changes while a finger drags the page off it is '
      'focusable to a screen reader once the page is gone', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final unread = ValueNotifier(1);
    addTearDown(unread.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        home: Center(
          child: ValueListenableBuilder(
            valueListenable: unread,
            builder: (context, count, _) =>
                GlassButton(onPressed: () {}, child: Text('$count unread')),
          ),
        ),
      ),
    );
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(builder: (_) => const SizedBox.expand()),
      ),
    );
    await tester.settleMotion();
    await backTo(tester, 0.3);
    unread.value = 2;
    await backTo(tester, 0.5);
    await backGesture(tester, 'commitBackGesture');
    await tester.settleMotion();
    expect(
      tester.getSemantics(find.text('2 unread')),
      isSemantics(isButton: true, isFocusable: true),
    );
  });

  testWidgets('a zoom source is focusable again after its page went under a '
      'finger in a turned window', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final source = MotionSource();
    await tester.pumpWidget(
      GlassTestApp(
        home: Align(
          alignment: Alignment.bottomCenter,
          child: GlassZoomSource(
            source: source,
            openRoute: () => GlassPageRoute<void>(
              source: source,
              builder: (_) => const Center(child: Text('Player')),
            ),
            child: const SizedBox(
              height: 48,
              child: Center(child: Text('Song')),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Song'));
    await tester.settleMotion();
    tester.view.physicalSize = tester.view.physicalSize.flipped;
    await tester.settleMotion();
    await tester.timedDragFrom(
      const Offset(300, 200),
      const Offset(0, 190),
      const Duration(milliseconds: 250),
    );
    await tester.settleMotion();
    expect(find.text('Player'), findsNothing);
    expect(
      tester.getSemantics(find.text('Song')),
      isSemantics(isFocusable: true),
    );
  });

  testWidgets('a cancelled predictive back returns the page', (tester) async {
    final page = await open(tester);
    final rest = left(tester);
    final navigator = page.navigator.currentState!;
    await backTo(tester, 0.4);
    await backGesture(tester, 'cancelBackGesture');
    await tester.settleMotion();
    expect(left(tester), rest);
    expect(navigator.userGestureInProgress, isFalse);
    expect(navigator.canPop(), isTrue);
    await backTo(tester, 0.2);
    expect(navigator.userGestureInProgress, isTrue);
    await backGesture(tester, 'commitBackGesture');
    await tester.settleMotion();
    expect(find.text('Page'), findsNothing);
  });

  testWidgets('a cancelled predictive back is over once a page covers the one '
      'it returns', (tester) async {
    final page = await open(tester);
    final navigator = page.navigator.currentState!;
    await backTo(tester, 0.4);
    await backGesture(tester, 'cancelBackGesture');
    unawaited(
      navigator.push(
        PageRouteBuilder<void>(
          transitionDuration: Duration.zero,
          pageBuilder: (context, _, _) => const SizedBox.expand(),
        ),
      ),
    );
    await tester.pump(glassPumpStep);
    await tester.pump(glassPumpStep);
    expect(navigator.userGestureInProgress, isFalse);
    navigator.pop();
    await tester.settleMotion();
    expect(left(tester), greaterThan(0));
    expect(find.text('Opener'), findsNothing);
    await backTo(tester, 0.2);
    expect(navigator.userGestureInProgress, isTrue);
    await backGesture(tester, 'commitBackGesture');
    await tester.settleMotion();
    expect(find.text('Page'), findsNothing);
  });

  testWidgets('a page a PopScope keeps takes no predictive back', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final opener = FocusNode();
    addTearDown(opener.dispose);
    await tester.pumpWidget(overlayApp(navigator, opener: opener));
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          builder: (context) =>
              const PopScope(canPop: false, child: Center(child: Text('Page'))),
        ),
      ),
    );
    await tester.settleMotion();
    final rest = left(tester);
    await backTo(tester, 0.3);
    expect(navigator.currentState!.userGestureInProgress, isFalse);
    expect(left(tester), rest);
    await backGesture(tester, 'commitBackGesture');
    await tester.settleMotion();
    expect(find.text('Page'), findsOneWidget);
  });
}
