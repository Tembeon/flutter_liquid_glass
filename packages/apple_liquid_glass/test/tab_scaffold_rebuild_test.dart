// What is pushed over a tab scaffold changes nothing in its tabs: their
// pages are not built again, neither as it comes nor as it goes. Nor are
// they as another tab or the search shows: a tab is built the first time it
// is selected, and again only with the app that gives it.

import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _navigator = GlobalKey<NavigatorState>();

BuildContext get _context => _navigator.currentState!.overlay!.context;

final Map<String, void Function()> _pushes = {
  'an alert': () => unawaited(
    showGlassAlert(
      context: _context,
      title: const Text('Title'),
      actions: const [GlassAlertAction(child: Text('OK'))],
    ),
  ),
  'a sheet': () => unawaited(
    showGlassSheet<void>(
      context: _context,
      builder: (context) => const SizedBox.expand(),
    ),
  ),
  'a page': () => unawaited(
    _navigator.currentState!.push(
      GlassPageRoute<void>(builder: (context) => const SizedBox.expand()),
    ),
  ),
};

final _tabs = GlassTabController();
final _search = GlassSearchController();

Widget _app(ValueChanged<String> built) => WidgetsApp(
  color: const Color(0xFF000000),
  navigatorKey: _navigator,
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, page) => GlassScope(child: page!),
  home: _home(built),
);

Widget _home(ValueChanged<String> built) => GlassTabScaffold(
  controller: _tabs,
  search: GlassTabBarSearch(controller: _search),
  searchBuilder: (context) {
    built('search');
    return const GlassPageScaffold(child: SizedBox.expand());
  },
  tabs: [
    for (final id in const ['one', 'two'])
      GlassTab(
        id: id,
        icon: const SizedBox.square(dimension: 24),
        label: Text(id),
        builder: (context) {
          built(id);
          return GlassPageScaffold(
            navigationBar: GlassNavigationBar(title: Text('Page $id')),
            child: const SizedBox.expand(),
          );
        },
      ),
  ],
);

void main() {
  setUp(() {
    _search.closeView();
    _tabs.selectedTab = 'one';
  });

  for (final MapEntry(key: name, value: push) in _pushes.entries) {
    for (final window in [GlassTestWindows.iPhone, GlassTestWindows.iPadFull]) {
      testWidgets(
        '$name over a tab scaffold on an ${window.name} builds no tab '
        'again, coming or going',
        (tester) async {
          window.apply(tester);
          final built = <String>[];
          await tester.pumpWidget(_app(built.add));
          await tester.settleMotion();
          expect(built.toSet(), {'one'});
          built.clear();
          push();
          await tester.settleMotion();
          _navigator.currentState!.pop();
          await tester.settleMotion();
          expect(built, isEmpty);
        },
      );
    }
  }

  testWidgets('a change of tab builds the tab it shows for the first time, '
      'and the search its page, and no other', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final built = <String>[];
    await tester.pumpWidget(_app(built.add));
    await tester.settleMotion();
    Future<Set<String>> after(void Function() change) async {
      built.clear();
      change();
      await tester.settleMotion();
      return built.toSet();
    }

    expect(await after(() => _tabs.selectedTab = 'two'), {'two'});
    expect(await after(() => _tabs.selectedTab = 'one'), isEmpty);
    expect(await after(() => _tabs.selectedTab = 'two'), isEmpty);
    expect(await after(_search.openView), {'search'});
    expect(await after(_search.closeView), isEmpty);
    expect(await after(_search.openView), isEmpty);
  });

  testWidgets('an app that builds its scaffold again builds its tabs again', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    Widget app(String title) => GlassTestApp(
      home: GlassTabScaffold(
        tabs: [
          for (final id in const ['one', 'two'])
            GlassTab(
              id: id,
              icon: const SizedBox.square(dimension: 24),
              label: Text(id),
              builder: (context) => Center(child: Text(title)),
            ),
        ],
      ),
    );
    await tester.pumpWidget(app('before'));
    await tester.settleMotion();
    await tester.pumpWidget(app('after'));
    await tester.settleMotion();
    expect(find.text('after'), findsOne);
    expect(find.text('before'), findsNothing);
  });

  testWidgets('a tab scaffold on a pushed page still has its back button', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: _navigator,
        home: const SizedBox.expand(),
      ),
    );
    unawaited(
      _navigator.currentState!.push(
        GlassPageRoute<void>(builder: (context) => _home((_) {})),
      ),
    );
    await tester.settleMotion();
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.settleMotion();
    expect(find.byType(GlassTabScaffold), findsNothing);
  });
}
