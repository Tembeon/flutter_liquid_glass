import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _hint = 'Back to Home';

Future<NavigatorState> _pumpPages(
  WidgetTester tester, {
  required GlassNavigationBar Function(BuildContext context) top,
  TextDirection direction = TextDirection.ltr,
}) async {
  final navigator = GlobalKey<NavigatorState>();
  await tester.pumpWidget(
    WidgetsApp(
      navigatorKey: navigator,
      color: const Color(0xFF000000),
      pageRouteBuilder: <T>(settings, builder) =>
          GlassPageRoute<T>(builder: builder, settings: settings),
      builder: (context, child) => Directionality(
        textDirection: direction,
        child: GlassTestScope(child: child!),
      ),
      home: const GlassPageScaffold(
        navigationBar: GlassNavigationBar(title: Text('Home')),
        child: SizedBox.expand(),
      ),
    ),
  );
  unawaited(
    navigator.currentState!.push(
      GlassPageRoute<void>(
        builder: (context) => GlassPageScaffold(
          navigationBar: top(context),
          child: const SizedBox.expand(),
        ),
      ),
    ),
  );
  await tester.settleMotion();
  return navigator.currentState!;
}

Rect _capsuleOf(WidgetTester tester) {
  final button = tester.getCenter(find.backButton());
  return [
    for (final probe in tester.probeGlassContainers())
      for (final body in probe.unions)
        if (body.frame.rect != null && body.isShown) body.scaledRect,
  ].singleWhere((rect) => rect.contains(button));
}

Rect _hintRect(WidgetTester tester, String message) => tester.getRect(
  find
      .ancestor(of: find.text(message), matching: find.byType(GlassSurface))
      .first,
);

const _away = Offset(300, 500);

Future<TestGesture> _mouse(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: _away);
  addTearDown(mouse.removePointer);
  return mouse;
}

Future<void> _rest(WidgetTester tester, TestGesture mouse, Offset at) async {
  await mouse.moveTo(at);
  await tester.pump();
  await tester.pump(GlassTooltip.waitDuration);
  await tester.settleMotion();
}

void main() {
  for (final direction in TextDirection.values) {
    for (final built in [false, true]) {
      testWidgets(
        'a mouse anywhere on the back button shows its hint clear of '
        'the capsule, ${direction.name}${built ? ', built by the app' : ''}',
        (
          tester,
        ) async {
          await _pumpPages(
            tester,
            direction: direction,
            top: (_) => GlassNavigationBar(
              title: const Text('Trip'),
              backButtonTooltip: _hint,
              style: GlassNavigationBar.styleFrom(
                itemBuilder: built ? (_, details) => details.child : null,
              ),
            ),
          );
          final capsule = _capsuleOf(tester);
          final mouse = await _mouse(tester);
          for (final at in [
            capsule.center,
            capsule.centerLeft + const Offset(3, 0),
            capsule.centerRight - const Offset(3, 0),
            capsule.topCenter + const Offset(0, 3),
            capsule.bottomCenter - const Offset(0, 3),
          ]) {
            await _rest(tester, mouse, at);
            expect(find.text(_hint), findsOneWidget, reason: 'at $at');
            expect(
              _hintRect(tester, _hint).top,
              moreOrLessEquals(capsule.bottom + 6, epsilon: 0.5),
              reason: 'at $at',
            );
            await _rest(tester, mouse, _away);
            expect(find.text(_hint), findsNothing);
          }
        },
      );
    }
  }

  testWidgets('the back button says no hint of its own', (tester) async {
    await _pumpPages(
      tester,
      top: (_) => const GlassNavigationBar(title: Text('Trip')),
    );
    final mouse = await _mouse(tester);
    await _rest(tester, mouse, _capsuleOf(tester).center);
    expect(find.text('Home'), findsNothing);
    expect(find.text('Back'), findsNothing);
  });

  testWidgets('screen readers hear the hint after the name', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpPages(
      tester,
      top: (_) => const GlassNavigationBar(
        title: Text('Trip'),
        backButtonTooltip: _hint,
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Home')),
      isSemantics(label: 'Home', tooltip: _hint, isButton: true),
    );
    handle.dispose();
  });

  testWidgets('a new hint shows in the bar that stands, and none takes it '
      'away', (tester) async {
    final hint = ValueNotifier<String?>(null);
    addTearDown(hint.dispose);
    await _pumpPages(
      tester,
      top: (context) => const GlassNavigationBar(title: Text('Trip')),
    );
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      navigator.push(
        GlassPageRoute<void>(
          builder: (_) => ValueListenableBuilder(
            valueListenable: hint,
            builder: (_, value, _) => GlassPageScaffold(
              navigationBar: GlassNavigationBar(
                title: const Text('Day'),
                backButtonTooltip: value,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final mouse = await _mouse(tester);
    final capsule = _capsuleOf(tester);
    for (final value in ['One', 'Two', null, 'Three']) {
      hint.value = value;
      await tester.pump();
      expect(_capsuleOf(tester), capsule, reason: 'the bar stands');
      await _rest(tester, mouse, capsule.center);
      for (final other in ['One', 'Two', 'Three']) {
        expect(
          find.text(other),
          other == value ? findsOneWidget : findsNothing,
          reason: 'with $value',
        );
      }
      await _rest(tester, mouse, _away);
    }
  });

  testWidgets('each page says its own hint over the one back button', (
    tester,
  ) async {
    final navigator = await _pumpPages(
      tester,
      top: (_) => const GlassNavigationBar(
        title: Text('Trip'),
        backButtonTooltip: _hint,
      ),
    );
    unawaited(
      navigator.push(
        GlassPageRoute<void>(
          builder: (_) => const GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: Text('Day'),
              backButtonTooltip: 'Back to Trip',
            ),
            child: SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final mouse = await _mouse(tester);
    await _rest(tester, mouse, _capsuleOf(tester).center);
    expect(find.text('Back to Trip'), findsOneWidget);
    expect(find.text(_hint), findsNothing);
    await _rest(tester, mouse, _away);
    navigator.pop();
    await tester.settleMotion();
    await _rest(tester, mouse, _capsuleOf(tester).center);
    expect(find.text(_hint), findsOneWidget);
  });
}
