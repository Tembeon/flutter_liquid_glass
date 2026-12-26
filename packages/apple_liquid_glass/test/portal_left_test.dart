import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Two tabs an app keeps itself, as a router's indexed shell keeps them: the
/// one left is offstage, its tickers muted. Each has a navigator.
class const _Tabs({
  required final ValueNotifier<int> shown,
  required final List<GlobalKey<NavigatorState>> navigators,
  required final Widget Function(int tab) page,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: shown,
    builder: (context, shown, _) => IndexedStack(
      index: shown,
      children: [
        for (final tab in const [0, 1])
          TickerMode(
            enabled: tab == shown,
            child: Navigator(
              key: navigators[tab],
              onGenerateRoute: (settings) =>
                  GlassPageRoute<void>(builder: (context) => page(tab)),
            ),
          ),
      ],
    ),
  );
}

void main() {
  late ValueNotifier<int> shown;
  late List<GlobalKey<NavigatorState>> navigators;
  var taps = 0;

  Widget button(String name) => Align(
    alignment: Alignment.bottomCenter,
    child: SizedBox(
      width: 200,
      height: 100,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => taps++,
        child: Text(name),
      ),
    ),
  );

  final leaves = <String, VoidCallback>{
    'a change of tab': () => shown.value = 1,
    'a page pushed over it': () => unawaited(
      navigators[0].currentState!.push(
        GlassPageRoute<void>(builder: (context) => button('New')),
      ),
    ),
  };

  Future<void> pump(WidgetTester tester, Widget anchor) async {
    GlassTestWindows.iPhone.apply(tester);
    taps = 0;
    shown = ValueNotifier(0);
    addTearDown(shown.dispose);
    navigators = [GlobalKey(), GlobalKey()];
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        pageRouteBuilder: <T>(settings, builder) =>
            GlassPageRoute<T>(builder: builder, settings: settings),
        builder: (context, child) => GlassTestScope(child: child!),
        home: _Tabs(
          shown: shown,
          navigators: navigators,
          page: (tab) => tab == 0 ? Center(child: anchor) : button('New'),
        ),
      ),
    );
    await tester.settleMotion();
  }

  Widget menu({VoidCallback? onPressed}) => GlassMenuAnchor(
    menuChildren: [GlassMenuItem(title: 'Go', onPressed: onPressed ?? () {})],
    builder: (context, controller, child) => GlassButton(
      onPressed: controller.open,
      child: const Text('Menu'),
    ),
  );

  Future<void> expectNewPageTakesTouch(WidgetTester tester) async {
    await tester.settleMotion();
    await tester.tap(find.text('New'));
    expect(taps, 1);
  }

  testWidgets("a bar item's menu that went with its tab gives the item back "
      'to touch and to screen readers', (tester) async {
    await pump(
      tester,
      GlassPageScaffold(
        navigationBar: GlassNavigationBar(
          trailing: [
            GlassBarButton(
              icon: const SizedBox.square(dimension: 22),
              semanticLabel: 'More',
              menuChildren: [GlassMenuItem(title: 'Go', onPressed: () {})],
            ),
          ],
        ),
        child: const SizedBox.expand(),
      ),
    );
    final at = tester.getCenter(find.bySemanticsLabel('More'));
    await tester.tapAt(at);
    await tester.settleMotion();
    expect(find.text('Go').hitTestable(), findsOneWidget);
    shown.value = 1;
    await tester.settleMotion();
    shown.value = 0;
    await tester.settleMotion();
    expect(
      tester.semantics.simulatedAccessibilityTraversal().map((n) => n.label),
      ['More'],
    );
    await tester.tapAt(at);
    await tester.settleMotion();
    expect(find.text('Go').hitTestable(), findsOneWidget);
  });

  for (final MapEntry(key: name, value: leave) in leaves.entries) {
    testWidgets('an open menu goes with its place at $name', (tester) async {
      await pump(tester, menu());
      await tester.tap(find.text('Menu'));
      await tester.settleMotion();
      expect(find.text('Go').hitTestable(), findsOneWidget);
      leave();
      await tester.settleMotion();
      expect(find.text('Go', skipOffstage: false), findsNothing);
      await expectNewPageTakesTouch(tester);
      shown.value = 0;
      navigators[0].currentState!.popUntil((route) => route.isFirst);
      await tester.settleMotion();
      expect(find.text('Go'), findsNothing);
      await tester.tap(find.text('Menu'));
      await tester.settleMotion();
      expect(find.text('Go').hitTestable(), findsOneWidget);
    });

    testWidgets('a menu whose item makes $name leaves nothing over the new '
        'page', (tester) async {
      await pump(tester, menu(onPressed: leave));
      await tester.pickGlassMenuItem(find.text('Menu'), 'Go');
      expect(find.text('Go', skipOffstage: false), findsNothing);
      await expectNewPageTakesTouch(tester);
    });
  }
}
