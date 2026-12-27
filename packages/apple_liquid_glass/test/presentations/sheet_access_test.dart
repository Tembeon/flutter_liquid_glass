import 'dart:async';
import 'dart:ui' show SemanticsAction, SemanticsRole;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  Future<
    ({
      GlobalKey<NavigatorState> navigator,
      FocusNode opener,
      List<GlassSheetDetent> changes,
    })
  >
  open(
    WidgetTester tester, {
    List<GlassSheetDetent> detents = const [
      GlassSheetDetent.medium,
      GlassSheetDetent.large,
    ],
    bool showDragHandle = true,
    bool isDismissible = true,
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
    final changes = <GlassSheetDetent>[];
    unawaited(
      showGlassSheet<void>(
        context: navigator.currentContext!,
        detents: detents,
        showDragHandle: showDragHandle,
        isDismissible: isDismissible,
        semanticLabel: 'Details',
        onDetentChanged: changes.add,
        builder: (context) => const Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: EdgeInsets.only(top: 60),
            child: Text('Body'),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    return (navigator: navigator, opener: opener, changes: changes);
  }

  Finder dragHandle() => find.bySemanticsLabel('Sheet grabber');

  double top(WidgetTester tester) => tester.getTopLeft(find.text('Body')).dy;

  testWidgets('screen readers hear a dialog named by its label, and the '
      'labelled dimming dismisses it', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester, detents: const [GlassSheetDetent.large]);
    final route = routeNode(tester, SemanticsRole.dialog);
    expect(route.label, 'Details');
    final barrier = find.bySemanticsLabel('Dismiss sheet');
    expect(barrier, findsOneWidget);
    perform(tester, barrier, SemanticsAction.tap);
    await tester.settleMotion();
    expect(find.text('Body'), findsNothing);
    semantics.dispose();
  });

  testWidgets('a sheet that may not be dismissed offers no dismissal on its '
      'dimming', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester, isDismissible: false);
    expect(find.bySemanticsLabel('Dismiss sheet'), findsNothing);
    semantics.dispose();
  });

  testWidgets(
    'the drag handle is a labelled 44 point target whose value is the '
    'detent, with increase and decrease',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final sheet = await open(tester);
      final node = tester.getSemantics(dragHandle());
      var data = node.getSemanticsData();
      expect(node.rect.width, greaterThanOrEqualTo(44));
      expect(node.rect.height, greaterThanOrEqualTo(44));
      expect(data.value, 'Medium');
      expect(data.increasedValue, 'Large');
      expect(data.hasAction(SemanticsAction.increase), isTrue);
      expect(data.hasAction(SemanticsAction.decrease), isFalse);
      final medium = top(tester);
      perform(tester, dragHandle(), SemanticsAction.increase);
      await tester.settleMotion();
      expect(top(tester), lessThan(medium));
      expect(sheet.changes, [GlassSheetDetent.large]);
      data = tester.getSemantics(dragHandle()).getSemanticsData();
      expect(data.value, 'Large');
      expect(data.decreasedValue, 'Medium');
      expect(data.hasAction(SemanticsAction.increase), isFalse);
      perform(tester, dragHandle(), SemanticsAction.decrease);
      await tester.settleMotion();
      expect(top(tester), medium);
      expect(sheet.changes, [GlassSheetDetent.large, GlassSheetDetent.medium]);
      semantics.dispose();
    },
  );

  testWidgets('a tap on the drag handle steps the detent; a pull the sheet '
      'follows is no tap, however short', (tester) async {
    final sheet = await open(tester);
    final pull = await tester.startGesture(tester.getCenter(dragHandle()));
    for (var i = 0; i < 3; i++) {
      await tester.pump(glassPumpStep);
      await pull.moveBy(const Offset(0, 5));
    }
    await tester.pump(glassPumpStep);
    await pull.up();
    await tester.settleMotion();
    expect(sheet.changes, isEmpty, reason: 'a 15 point pull, past 12');
    await tester.tapAt(tester.getCenter(dragHandle()));
    await tester.settleMotion();
    expect(sheet.changes, [GlassSheetDetent.large]);
  });

  testWidgets('a sheet without a drag handle still has the target', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await open(tester, showDragHandle: false);
    expect(
      tester.getSemantics(dragHandle()).getSemanticsData().value,
      'Medium',
    );
    semantics.dispose();
  });

  testWidgets('a single detent without a handle has no drag handle', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await open(
      tester,
      detents: const [GlassSheetDetent.large],
      showDragHandle: false,
    );
    expect(dragHandle(), findsNothing);
    semantics.dispose();
  });

  testWidgets('the focused drag handle steps the detents with the arrows, Home '
      'and End', (tester) async {
    final semantics = tester.ensureSemantics();
    final sheet = await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(focusedLabel(tester), 'Sheet grabber');
    final medium = top(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.settleMotion();
    final large = top(tester);
    expect(large, lessThan(medium));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.settleMotion();
    expect(top(tester), large);
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.settleMotion();
    expect(top(tester), medium);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.settleMotion();
    expect(top(tester), large);
    expect(sheet.changes, [
      GlassSheetDetent.large,
      GlassSheetDetent.medium,
      GlassSheetDetent.large,
    ]);
    semantics.dispose();
  });

  testWidgets('in right to left the drag handle steps the same way', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final sheet = await open(tester, direction: TextDirection.rtl);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(focusedLabel(tester), 'Sheet grabber');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.settleMotion();
    expect(sheet.changes, [GlassSheetDetent.large]);
    expect(
      tester.getSemantics(dragHandle()).getSemanticsData().textDirection,
      TextDirection.rtl,
    );
    semantics.dispose();
  });

  testWidgets('Escape closes it and focus goes back to the opener', (
    tester,
  ) async {
    final sheet = await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.settleMotion();
    expect(find.text('Body'), findsNothing);
    expect(sheet.opener.hasPrimaryFocus, isTrue);
  });

  testWidgets('it is inert from the start of its close', (tester) async {
    final sheet = await open(tester);
    final band = tester.getTopLeft(find.text('Body')) - const Offset(0, 50);
    final at = Offset(tester.getCenter(find.text('Body')).dx, band.dy);
    await sheet.navigator.currentState!.maybePop();
    await tester.tapAt(at);
    await tester.pump(glassPumpStep);
    expect(sheet.changes, isEmpty);
    await tester.settleMotion();
    expect(find.text('Body'), findsNothing);
  });

  testWidgets('predictive back drags it down with the gesture and closes it '
      'on commit', (tester) async {
    final sheet = await open(tester);
    final before = top(tester);
    await backTo(tester, 0.5);
    expect(sheet.navigator.currentState!.userGestureInProgress, isTrue);
    expect(top(tester), greaterThan(before));
    await backGesture(tester, 'commitBackGesture');
    await tester.settleMotion();
    expect(find.text('Body'), findsNothing);
    expect(sheet.changes, isEmpty);
  });

  testWidgets(
    'a predictive back cancelled as a page comes over the sheet ends, '
    'and frames with it',
    (tester) async {
      final (:navigator, opener: _, changes: _) = await open(tester);
      await tester.settleMotion();
      await backGesture(tester, 'startBackGesture');
      await backGesture(tester, 'updateBackGestureProgress', progress: 0.5);
      unawaited(
        navigator.currentState!.push(
          GlassPageRoute<void>(builder: (_) => const Text('over')),
        ),
      );
      // The page covers the sheet before it is back at its detent.
      for (var i = 0; i < 72; i++) {
        await tester.pump(const Duration(milliseconds: 8));
      }
      await backGesture(tester, 'cancelBackGesture');
      await tester.settleMotion();
      expect(navigator.currentState!.userGestureInProgress, isFalse);
    },
  );

  testWidgets('a cancelled predictive back puts it back at its detent', (
    tester,
  ) async {
    final sheet = await open(tester);
    final before = top(tester);
    await backTo(tester, 0.5);
    await backGesture(tester, 'cancelBackGesture');
    await tester.settleMotion();
    expect(top(tester), before);
    expect(sheet.navigator.currentState!.userGestureInProgress, isFalse);
    expect(sheet.changes, isEmpty);
  });

  testWidgets('a predictive back cancelled under a page that covered the sheet '
      'it drags is over at once, and the app rests', (tester) async {
    final sheet = await open(tester);
    final navigator = sheet.navigator.currentState!;
    final before = top(tester);
    await backTo(tester, 0.5);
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
    await backGesture(tester, 'cancelBackGesture');
    expect(navigator.userGestureInProgress, isFalse);
    await tester.settleMotion();
    expect(tester.binding.hasScheduledFrame, isFalse);
    navigator.pop();
    await tester.settleMotion();
    expect(top(tester), before);
  });

  for (final end in ['cancelBackGesture', 'commitBackGesture']) {
    testWidgets('a predictive back that ends ($end) under a page pushed '
        'meanwhile is over, and the sheet rests as the page goes', (
      tester,
    ) async {
      final sheet = await open(tester);
      final before = top(tester);
      final navigator = sheet.navigator.currentState!;
      await backTo(tester, 0.5);
      unawaited(
        navigator.push(
          GlassPageRoute<void>(builder: (context) => const Text('Page')),
        ),
      );
      for (var i = 0; i < 90; i++) {
        await tester.pump(glassPumpStep);
      }
      await backGesture(tester, end);
      await tester.settleMotion();
      expect(navigator.userGestureInProgress, isFalse);
      navigator.pop();
      await tester.settleMotion();
      expect(find.text('Page'), findsNothing);
      expect(top(tester), before);
      await backTo(tester, 0.5);
      expect(navigator.userGestureInProgress, isTrue);
      await backGesture(tester, 'commitBackGesture');
      await tester.settleMotion();
      expect(find.text('Body'), findsNothing);
      expect(navigator.userGestureInProgress, isFalse);
    });
  }

  testWidgets(
    'a predictive back takes the sheet from the finger that drags it, '
    'which moves it no more until it drags anew',
    (tester) async {
      final sheet = await open(tester);
      final rest = top(tester);
      final finger = await tester.startGesture(Offset(200, rest + 20));
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(const Offset(0, 15));
        await tester.pump(glassPumpStep);
      }
      await backGesture(tester, 'startBackGesture');
      await backGesture(tester, 'updateBackGestureProgress', progress: 0.1);
      await tester.pump(glassPumpStep);
      for (var i = 1; i <= 6; i++) {
        final before = top(tester);
        if (i.isOdd) {
          await finger.moveBy(const Offset(0, 5));
        } else {
          await backGesture(
            tester,
            'updateBackGestureProgress',
            progress: 0.1 + i / 200,
          );
        }
        await tester.pump(glassPumpStep);
        // The two each had it 110 points from the other.
        expect(top(tester), closeTo(before, 12), reason: 'step $i');
      }
      final held = top(tester);
      await finger.up();
      await tester.pump(glassPumpStep);
      expect(top(tester), closeTo(held, 1));
      expect(sheet.navigator.currentState!.userGestureInProgress, isTrue);
      await backGesture(tester, 'cancelBackGesture');
      await tester.settleMotion();
      expect(top(tester), closeTo(rest, 0.01));
      await tester.drag(find.text('Body'), const Offset(0, 40));
      await tester.settleMotion();
      expect(top(tester), closeTo(rest, 0.01));
      expect(sheet.navigator.currentState!.userGestureInProgress, isFalse);
    },
  );

  group('a page beside an undimmed sheet that opened in one frame with', () {
    Future<BuildContext> page(WidgetTester tester) async {
      GlassTestWindows.iPhone.apply(tester);
      late BuildContext page;
      await tester.pumpWidget(
        GlassTestApp(
          home: Builder(
            builder: (context) {
              page = context;
              return const Align(
                alignment: Alignment.topCenter,
                child: Text('Page'),
              );
            },
          ),
        ),
      );
      return page;
    }

    void showUndimmed(BuildContext context, String content) => unawaited(
      showGlassSheet<void>(
        context: context,
        detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
        largestUndimmedDetent: GlassSheetDetent.medium,
        builder: (_) => Text(content),
      ),
    );

    void showAlert(BuildContext context) => unawaited(
      showGlassAlert<bool>(
        context: context,
        title: const Text('Alert'),
        actions: const [GlassAlertAction(value: true, child: Text('OK'))],
      ),
    );

    testWidgets('an alert is there for screen readers once the alert has '
        'gone', (tester) async {
      final semantics = tester.ensureSemantics();
      final context = await page(tester);
      showUndimmed(context, 'Sheet');
      showAlert(context);
      await tester.settleMotion();
      expect(find.semantics.byLabel('Page'), findsNothing);
      expect(find.semantics.byLabel('Sheet'), findsNothing);
      Navigator.of(context).pop();
      await tester.settleMotion();
      expect(find.semantics.byLabel('Sheet'), findsOne);
      expect(find.semantics.byLabel('Page'), findsOne);
      semantics.dispose();
    });

    testWidgets('another undimmed sheet is there for screen readers', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final context = await page(tester);
      showUndimmed(context, 'Below');
      showUndimmed(context, 'Above');
      await tester.settleMotion();
      expect(find.semantics.byLabel('Page'), findsOne);
      expect(find.semantics.byLabel('Below'), findsOne);
      expect(find.semantics.byLabel('Above'), findsOne);
      semantics.dispose();
    });
  });
}
