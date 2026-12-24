/// The named routes of an app inside the stacks its scaffolds keep: a page of
/// a tab or a column pushes them as a page of the app does.
library;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _page(String name) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(title: Text(name)),
  child: Center(child: Text('$name body')),
);

Widget _app(Widget home, {RouteFactory? onUnknownRoute}) => GlassApp(
  home: home,
  routes: {'/about': (context) => _page('About')},
  onGenerateRoute: (settings) => settings.name == '/stock'
      ? GlassPageRoute<String>(
          settings: settings,
          builder: (context) => _page('Stock ${settings.arguments}'),
        )
      : null,
  onUnknownRoute: onUnknownRoute,
);

Widget _tabs({bool split = false}) => GlassTabScaffold(
  tabs: [
    GlassTab(
      id: 'list',
      icon: const SizedBox.square(dimension: 20),
      label: const Text('List'),
      builder: (context) => _page('List'),
      detailPlaceholderBuilder: split ? (context) => _page('Nothing') : null,
    ),
    GlassTab(
      id: 'more',
      icon: const SizedBox.square(dimension: 20),
      label: const Text('More'),
      builder: (context) => _page('More'),
    ),
  ],
);

NavigatorState _navigatorOf(WidgetTester tester, String body) =>
    Navigator.of(tester.element(find.text('$body body')));

void main() {
  testWidgets('routes the app gets while a tab is up are pushed there too', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_tabs()));
    await tester.settleMotion();
    await tester.pumpWidget(
      GlassApp(
        home: _tabs(),
        routes: {'/late': (context) => _page('Late')},
      ),
    );
    await tester.settleMotion();
    _navigatorOf(tester, 'List').pushNamed('/late').ignore();
    await tester.settleMotion();
    expect(find.text('Late body'), findsOneWidget);
  });

  testWidgets('a page of a tab pushes a named route of the app', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(_app(_tabs()));
    await tester.settleMotion();

    final result = _navigatorOf(
      tester,
      'List',
    ).pushNamed<String>('/stock', arguments: 'AAPL');
    await tester.settleMotion();
    expect(find.text('Stock AAPL body'), findsOneWidget);
    expect(
      _navigatorOf(tester, 'Stock AAPL'),
      isNot(tester.state(find.byType(Navigator).first)),
      reason: 'the page is in the tab',
    );
    expect(find.byType(GlassTabBar).hitTestable(), findsOneWidget);

    _navigatorOf(tester, 'Stock AAPL').pop('sold');
    await tester.settleMotion();
    expect(await result, 'sold');

    _navigatorOf(tester, 'List').pushNamed('/about').ignore();
    await tester.settleMotion();
    expect(find.text('About body'), findsOneWidget);
    await tester.popGlassPage();
    expect(find.text('List body'), findsOneWidget);
  });

  testWidgets('a tap on the tab selected takes a named route off as well', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(_app(_tabs()));
    await tester.settleMotion();
    _navigatorOf(tester, 'List').pushNamed('/about').ignore();
    await tester.settleMotion();
    await tester.selectGlassTab('List');
    expect(find.text('About body'), findsNothing);
    expect(find.text('List body'), findsOneWidget);
  });

  testWidgets('a name the app does not know goes to its onUnknownRoute', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        _tabs(),
        onUnknownRoute: (settings) => GlassPageRoute<void>(
          settings: settings,
          builder: (context) => _page('Lost'),
        ),
      ),
    );
    await tester.settleMotion();
    _navigatorOf(tester, 'List').pushNamed('/nowhere').ignore();
    await tester.settleMotion();
    expect(find.text('Lost body'), findsOneWidget);
  });

  testWidgets('a name nobody knows is told as in any navigator', (
    tester,
  ) async {
    await tester.pumpWidget(_app(_tabs()));
    await tester.settleMotion();
    expect(
      () => _navigatorOf(tester, 'List').pushNamed('/nowhere'),
      throwsA(
        isFlutterError.having(
          (error) => error.message,
          'message',
          contains('onUnknownRoute was not set'),
        ),
      ),
    );
  });

  for (final window in [GlassTestWindows.iPhone, GlassTestWindows.iPadFull]) {
    testWidgets('a list beside its pages pushes them too, $window', (
      tester,
    ) async {
      window.apply(tester);
      await tester.pumpWidget(_app(_tabs(split: true)));
      await tester.settleMotion();
      _navigatorOf(tester, 'List').pushNamed('/about').ignore();
      await tester.settleMotion();
      expect(find.text('About body'), findsOneWidget);
    });

    testWidgets('a split view pushes them, $window', (tester) async {
      window.apply(tester);
      await tester.pumpWidget(
        _app(GlassSplitView(primary: _page('List'), secondary: _page('Note'))),
      );
      await tester.settleMotion();
      _navigatorOf(tester, 'Note').pushNamed('/about').ignore();
      await tester.settleMotion();
      expect(find.text('About body'), findsOneWidget);
    });
  }
}
