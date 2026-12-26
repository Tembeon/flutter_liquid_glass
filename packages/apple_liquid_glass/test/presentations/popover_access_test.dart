import 'dart:async';
import 'dart:ui' show SemanticsAction, SemanticsRole;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

class const _Content({required final List<String> taps})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 200,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final name in ['First', 'Second'])
          GlassButton(
            onPressed: () => taps.add(name),
            child: Text(name),
          ),
      ],
    ),
  );
}

void main() {
  Future<
    ({GlobalKey<NavigatorState> navigator, FocusNode opener, List<String> taps})
  >
  open(WidgetTester tester, {bool keyboard = false}) async {
    GlassTestWindows.iPhone.apply(tester);
    if (keyboard) {
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      addTearDown(
        () => FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.automatic,
      );
    }
    final navigator = GlobalKey<NavigatorState>();
    final opener = FocusNode(debugLabel: 'opener');
    addTearDown(opener.dispose);
    await tester.pumpWidget(overlayApp(navigator, opener: opener));
    opener.requestFocus();
    await tester.pump();
    final taps = <String>[];
    unawaited(
      showGlassPopover<void>(
        context: navigator.currentContext!,
        anchor: const GlassAnchor.rect(Rect.fromLTWH(180, 600, 40, 40)),
        adaptation: GlassPopoverAdaptation.none,
        semanticLabel: 'Options',
        builder: (context) => _Content(taps: taps),
      ),
    );
    await tester.settleMotion();
    return (navigator: navigator, opener: opener, taps: taps);
  }

  testWidgets('screen readers hear a dialog named by its label, and the '
      'labelled dimming dismisses it', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    final route = routeNode(tester, SemanticsRole.dialog);
    expect(route.label, 'Options');
    final barrier = find.bySemanticsLabel('Dismiss popover');
    expect(barrier, findsOneWidget);
    perform(tester, barrier, SemanticsAction.tap);
    await tester.settleMotion();
    expect(find.text('First'), findsNothing);
    semantics.dispose();
  });

  testWidgets('with the keyboard in use focus goes to the first control, '
      'Tab stays inside and Escape hands focus back to the opener', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final popover = await open(tester, keyboard: true);
    expect(focusedLabel(tester), 'First');
    final seen = <String?>[];
    for (var i = 0; i < 3; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      seen.add(focusedLabel(tester));
    }
    expect(seen, ['Second', 'First', 'Second']);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.settleMotion();
    expect(find.text('First'), findsNothing);
    expect(popover.opener.hasPrimaryFocus, isTrue);
    semantics.dispose();
  });

  testWidgets('it is inert from the start of its close', (tester) async {
    final popover = await open(tester);
    final first = tester.getCenter(find.text('First'));
    await popover.navigator.currentState!.maybePop();
    await tester.pump(glassPumpStep);
    await tester.tapAt(first);
    await tester.settleMotion();
    expect(popover.taps, isEmpty);
  });

  testWidgets('predictive back shrinks it with the gesture and closes it on '
      'commit', (tester) async {
    final popover = await open(tester);
    final before = tester.getRect(find.text('First'));
    await backTo(tester, 0.5);
    expect(popover.navigator.currentState!.userGestureInProgress, isTrue);
    expect(tester.getRect(find.text('First')).width, lessThan(before.width));
    await backGesture(tester, 'commitBackGesture');
    await tester.settleMotion();
    expect(find.text('First'), findsNothing);
  });

  testWidgets('a cancelled predictive back springs it back', (tester) async {
    final popover = await open(tester);
    final before = tester.getRect(find.text('First'));
    await backTo(tester, 0.5);
    await backGesture(tester, 'cancelBackGesture');
    await tester.settleMotion();
    expect(tester.getRect(find.text('First')), before);
    expect(popover.navigator.currentState!.userGestureInProgress, isFalse);
    await tester.tap(find.text('Second'));
    await tester.pump();
    expect(popover.taps, ['Second']);
  });

  group('a menu that code opens under a popover', () {
    Future<({GlassMenuController page, GlassMenuController popover})> menus(
      WidgetTester tester, {
      bool open = false,
      bool together = false,
    }) async {
      GlassTestWindows.iPadPro11.apply(tester);
      final page = GlassMenuController();
      final popover = GlassMenuController();
      final navigator = GlobalKey<NavigatorState>();
      Widget anchor(String name, GlassMenuController controller) => Center(
        child: GlassMenuAnchor(
          controller: controller,
          menuChildren: [GlassMenuItem(title: '$name row', onPressed: () {})],
          child: Text(name),
        ),
      );
      await tester.pumpWidget(
        GlassTestApp(navigatorKey: navigator, home: anchor('Page', page)),
      );
      if (open) {
        page.open();
        if (!together) await tester.settleMotion();
      }
      unawaited(
        showGlassPopover<void>(
          context: navigator.currentContext!,
          anchor: const GlassAnchor.rect(Rect.fromLTWH(380, 200, 40, 40)),
          builder: (context) => SizedBox(
            width: 200,
            height: 200,
            child: anchor('Popover', popover),
          ),
        ),
      );
      await tester.settleMotion();
      return (page: page, popover: popover);
    }

    // Escape closes the menu, and the next one the popover, not the page
    // under it.
    Future<void> escapes(WidgetTester tester) async {
      expect(find.text('Page row'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.settleMotion();
      expect(find.text('Page row'), findsNothing);
      expect(find.text('Popover'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.settleMotion();
      expect(find.text('Popover'), findsNothing);
      expect(find.text('Page'), findsOneWidget);
    }

    testWidgets('gives the keys back to it where what had them has gone', (
      tester,
    ) async {
      final menu = await menus(tester);
      menu.popover.open();
      await tester.settleMotion();
      menu.page.open();
      await tester.settleMotion();
      menu.popover.close();
      await tester.settleMotion();
      await escapes(tester);
    });

    testWidgets('gives the keys back to it where the menu was opened again as '
        'it closed', (tester) async {
      final menu = await menus(tester, open: true);
      menu.page.close();
      await tester.pump(glassPumpStep);
      menu.page.open();
      await tester.settleMotion();
      await escapes(tester);
    });

    testWidgets('gives the keys back to it where both opened in one frame', (
      tester,
    ) async {
      await menus(tester, open: true, together: true);
      await escapes(tester);
    });
  });
}
