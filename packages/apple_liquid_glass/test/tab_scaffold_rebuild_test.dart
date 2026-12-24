// What is pushed over a tab scaffold changes nothing in its tabs: their
// pages are not built again, neither as it comes nor as it goes.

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

Widget _app(VoidCallback built) => WidgetsApp(
  color: const Color(0xFF000000),
  navigatorKey: _navigator,
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, page) => GlassScope(child: page!),
  home: GlassTabScaffold(
    tabs: [
      for (final id in const ['one', 'two'])
        GlassTab(
          id: id,
          icon: const SizedBox.square(dimension: 24),
          label: Text(id),
          builder: (context) {
            built();
            return GlassPageScaffold(
              navigationBar: GlassNavigationBar(title: Text('Page $id')),
              child: const SizedBox.expand(),
            );
          },
        ),
    ],
  ),
);

void main() {
  for (final MapEntry(key: name, value: push) in _pushes.entries) {
    for (final window in [GlassTestWindows.iPhone, GlassTestWindows.iPadFull]) {
      testWidgets('$name over a tab scaffold on an ${window.name} builds no tab '
          'again, coming or going', (tester) async {
        window.apply(tester);
        var builds = 0;
        await tester.pumpWidget(_app(() => builds++));
        await tester.settleMotion();
        expect(builds, greaterThan(0));
        builds = 0;
        push();
        await tester.settleMotion();
        _navigator.currentState!.pop();
        await tester.settleMotion();
        expect(builds, 0);
      });
    }
  }

  testWidgets('a tab scaffold on a pushed page still has its back button', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final scaffold = _app(() {}) as WidgetsApp;
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: _navigator,
        home: const SizedBox.expand(),
      ),
    );
    unawaited(
      _navigator.currentState!.push(
        GlassPageRoute<void>(builder: (context) => scaffold.home!),
      ),
    );
    await tester.settleMotion();
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.settleMotion();
    expect(find.byType(GlassTabScaffold), findsNothing);
  });
}
