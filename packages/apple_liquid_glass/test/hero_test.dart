import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoPageRoute;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _tag = 'button';

Widget _page(String name, Alignment at) => Align(
  alignment: at,
  child: Hero(
    tag: _tag,
    transitionOnUserGestures: true,
    child: SizedBox(width: 100, height: 50, child: Text(name)),
  ),
);

Route<void> _glass(String name, Alignment at) =>
    GlassPageRoute<void>(builder: (context) => _page(name, at));

Route<void> _cupertino(String name, Alignment at) =>
    CupertinoPageRoute<void>(builder: (context) => _page(name, at));

void main() {
  late GlobalKey<NavigatorState> navigator;

  Future<void> pump(WidgetTester tester, Route<void> first) async {
    GlassTestWindows.iPhone.apply(tester);
    navigator = GlobalKey();
    await tester.pumpWidget(
      WidgetsApp(
        navigatorKey: navigator,
        color: const Color(0xFF000000),
        navigatorObservers: [HeroController()],
        builder: (context, child) => GlassTestScope(child: child!),
        onGenerateRoute: (settings) => first,
      ),
    );
    await tester.settleMotion();
  }

  double height(WidgetTester tester, String name) =>
      tester.getCenter(find.text(name)).dy;

  for (final (below, route) in [
    ('a Cupertino page', _cupertino),
    ('a glass page', _glass),
  ]) {
    testWidgets('the hero of $below stays in its place while a glass page '
        'with one of its tag pops or is swiped back', (tester) async {
      await pump(tester, route('Below', Alignment.topCenter));
      final at = height(tester, 'Below');
      for (final swipe in [false, true]) {
        unawaited(
          navigator.currentState!.push(
            _glass('Above', Alignment.bottomCenter),
          ),
        );
        await tester.settleMotion();
        if (swipe) {
          final finger = await tester.startGlassPageBackSwipe(0.7);
          await tester.pumpMotionFrames(2);
          expect(height(tester, 'Below'), at, reason: 'under the finger');
          expect(find.text('Above'), findsOneWidget);
          await finger.up();
        } else {
          navigator.currentState!.pop();
        }
        for (var frame = 0; frame < 20; frame++) {
          await tester.pump(glassPumpStep);
          expect(height(tester, 'Below'), at, reason: 'frame $frame');
        }
        await tester.settleMotion();
        expect(find.text('Above'), findsNothing);
      }
    });
  }

  testWidgets('a hero still flies between a glass page and a page of another '
      'library over it, both ways', (tester) async {
    await pump(tester, _glass('Below', Alignment.topCenter));
    final at = height(tester, 'Below');
    unawaited(
      navigator.currentState!.push(
        _cupertino('Above', Alignment.bottomCenter),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 16));
    expect(height(tester, 'Above'), inExclusiveRange(at, 840));
    await tester.pumpAndSettle();
    navigator.currentState!.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 16));
    expect(height(tester, 'Below'), inExclusiveRange(at, 840));
    await tester.pumpAndSettle();
    expect(height(tester, 'Below'), at);
  });
}
