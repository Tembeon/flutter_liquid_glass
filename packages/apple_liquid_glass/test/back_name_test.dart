import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _wide = Size(1180, 820);
const _narrow = Size(402, 874);

Widget _page(String title) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(title: Text(title)),
  child: const SizedBox.expand(),
);

Widget _navigator(Widget first, {GlobalKey<NavigatorState>? key}) => Navigator(
  key: key,
  onGenerateRoute: (_) => GlassPageRoute<void>(builder: (_) => first),
);

Widget _tabs(Widget first) => GlassTabScaffold(
  tabs: [
    for (final (id, child) in [('one', first), ('two', const SizedBox())])
      GlassTab(
        id: id,
        icon: const SizedBox.square(dimension: 24),
        label: Text(id),
        builder: (_) => child,
      ),
  ],
);

void main() {
  final app = GlobalKey<NavigatorState>();
  final home = ValueNotifier<String>('Home');
  setUp(() => home.value = 'Home');
  tearDownAll(home.dispose);

  void window(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Widget homePage() => ValueListenableBuilder(
    valueListenable: home,
    builder: (_, title, _) => _page(title),
  );

  void named(WidgetTester tester, String name) {
    final back = find.backButton().hitTestable();
    expect(back, findsOneWidget);
    expect(find.semantics.byLabel(name), findsOne, reason: 'named $name');
    expect(
      tester.getSemantics(find.bySemanticsLabel(name)).rect.shortestSide,
      greaterThan(0),
    );
  }

  Future<void> rename(WidgetTester tester, String title) async {
    home.value = title;
    await tester.pump();
    await tester.settleMotion();
  }

  group('the back button names the page under', () {
    for (final (what, size, page) in [
      (
        'tabs with navigators of their own',
        _narrow,
        _tabs(_navigator(_page('First'))),
      ),
      ('tabs', _narrow, _tabs(_page('First'))),
      (
        'a split view side by side',
        _wide,
        GlassSplitView(
          primary: _page('Boxes'),
          secondary: _navigator(_page('Inbox')),
        ),
      ),
      (
        'an arrangement side by side',
        _wide,
        GlassArrangement(
          primary: _page('Boxes'),
          secondary: _page('Inbox'),
        ),
      ),
      (
        'an arrangement that holds tabs side by side',
        _wide,
        GlassArrangement(
          primary: _tabs(_page('Boxes')),
          secondary: _page('Inbox'),
        ),
      ),
      (
        'tabs that hold an arrangement side by side',
        _wide,
        _tabs(
          GlassArrangement(
            primary: _page('Boxes'),
            secondary: _page('Inbox'),
          ),
        ),
      ),
    ]) {
      testWidgets(what, (tester) async {
        window(tester, size);
        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(
          GlassApp(navigatorKey: app, home: homePage()),
        );
        unawaited(
          app.currentState!.push(GlassPageRoute<void>(builder: (_) => page)),
        );
        await tester.settleMotion();
        named(tester, 'Home');
        home.value = 'House';
        await tester.pump();
        expect(
          find.semantics.byLabel('House'),
          findsOne,
          reason: 'in the frame that renames the page',
        );
        await tester.settleMotion();
        named(tester, 'House');
        await tester.tap(find.backButton().hitTestable());
        await tester.settleMotion();
        expect(find.backButton().hitTestable(), findsNothing);
        semantics.dispose();
      });
    }

    testWidgets('the secondary column of a collapsed split view', (
      tester,
    ) async {
      window(tester, _narrow);
      final semantics = tester.ensureSemantics();
      final letters = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        GlassApp(
          home: GlassSplitView(
            primary: homePage(),
            secondary: _navigator(_page('Inbox'), key: letters),
          ),
        ),
      );
      await tester.settleMotion();
      named(tester, 'Home');
      await rename(tester, 'Cabin');
      named(tester, 'Cabin');

      unawaited(
        letters.currentState!.push(
          GlassPageRoute<void>(builder: (_) => _page('Letter')),
        ),
      );
      await tester.settleMotion();
      named(tester, 'Inbox');
      await rename(tester, 'House');
      named(tester, 'Inbox');
      await tester.tap(find.backButton().hitTestable());
      await tester.settleMotion();
      named(tester, 'House');

      await tester.tap(find.backButton().hitTestable());
      await tester.settleMotion();
      expect(find.backButton().hitTestable(), findsNothing);
      semantics.dispose();
    });
  });

  testWidgets('the back button of tabs names the page that comes to be under '
      'them', (tester) async {
    window(tester, _narrow);
    final semantics = tester.ensureSemantics();
    final tabs = _tabs(_navigator(_page('First')));
    Widget stack(List<String> below) => GlassApp(
      home: Navigator(
        pages: [
          for (final title in below)
            GlassPage<void>(key: ValueKey(title), child: _page(title)),
          GlassPage<void>(key: const ValueKey('tabs'), child: tabs),
        ],
        onDidRemovePage: (_) {},
      ),
    );
    await tester.pumpWidget(stack(['Home', 'Inbox']));
    await tester.settleMotion();
    named(tester, 'Inbox');
    await tester.pumpWidget(stack(['Home']));
    await tester.settleMotion();
    named(tester, 'Home');
    await tester.pumpWidget(stack(['House']));
    await tester.settleMotion();
    named(tester, 'House');
    semantics.dispose();
  });

  testWidgets('tabs on a route that is no glass page have a back button with '
      'its plain name', (tester) async {
    window(tester, _narrow);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      GlassApp(navigatorKey: app, home: homePage()),
    );
    unawaited(
      app.currentState!.push(
        PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => _tabs(_page('First')),
        ),
      ),
    );
    await tester.settleMotion();
    named(tester, 'Back');
    await tester.tap(find.backButton().hitTestable());
    await tester.settleMotion();
    expect(find.backButton().hitTestable(), findsNothing);
    semantics.dispose();
  });
}
