import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/duo_column.dart';

const _library = GlassTabGroup(id: 'library', label: Text('Library'));

GlassTab _tab(
  String title, {
  GlassTabGroup? group,
  List<GlassMenuEntry> menu = const [],
}) => GlassTab(
  id: title,
  icon: const SizedBox.square(dimension: 24),
  label: Text(title),
  group: group,
  menuChildren: menu,
  builder: (context) => GlassPageScaffold(child: Text('$title page')),
);

Widget _scaffold(GlassTabController controller) => GlassTabScaffold(
  controller: controller,
  tabs: [
    _tab('Books', group: _library),
    _tab('Home'),
    _tab('Songs', group: _library),
  ],
);

Future<void> _pump(WidgetTester tester, Size size, Widget home) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFFFFFFFF),
      pageRouteBuilder: <T>(settings, builder) =>
          GlassPageRoute<T>(settings: settings, builder: builder),
      home: GlassTestScope(child: home),
    ),
  );
  await tester.settleMotion();
}

GlassTabController _controller() {
  final controller = GlassTabController();
  addTearDown(controller.dispose);
  return controller;
}

const _desktop = Size(1200, 800);

// Where the titles of the tabs and of the groups stand, from the top or from
// the start.
List<String> _order(WidgetTester tester, {bool across = false}) {
  final at = {
    for (final title in ['Books', 'Home', 'Songs', 'Library'])
      if (find.text(title).evaluate().isNotEmpty)
        title: tester.getCenter(find.text(title).first),
  };
  return at.keys.toList()..sort(
    (a, b) => across
        ? at[a]!.dx.compareTo(at[b]!.dx)
        : at[a]!.dy.compareTo(at[b]!.dy),
  );
}

void main() {
  testWidgets('the sidebar of a scaffold stands its tabs in groups, and its '
      'controller keeps the ones that are collapsed', (tester) async {
    final controller = _controller();
    var heard = 0;
    controller.addListener(() => heard++);
    await _pump(tester, _desktop, _scaffold(controller));
    expect(_order(tester), ['Home', 'Library', 'Books', 'Songs']);
    heard = 0;
    await tester.tap(find.text('Library'));
    await tester.settleMotion();
    expect(controller.collapsedGroups, {'library'});
    expect(heard, 1);
    expect(_order(tester), ['Home', 'Library']);
    expect(find.text('Books page'), findsOneWidget);
    expect(controller.layoutState.collapsedGroups, {'library'});

    controller.collapsedGroups = {};
    await tester.settleMotion();
    expect(_order(tester), ['Home', 'Library', 'Books', 'Songs']);
  });

  testWidgets('a key selects a tab whose row is hidden and leaves its group '
      'collapsed', (tester) async {
    final controller = _controller()..collapsedGroups = {'library'};
    await _pump(tester, _desktop, _scaffold(controller));
    controller.selectedTab = 'Songs';
    await tester.settleMotion();
    expect(find.text('Songs page'), findsOneWidget);
    expect(controller.collapsedGroups, {'library'});
    expect(_order(tester), ['Home', 'Library']);
    await tester.tap(find.text('Home'));
    await tester.settleMotion();
    expect(find.text('Home page'), findsOneWidget);
  });

  testWidgets('the rail and the sidebar show one state of the groups', (
    tester,
  ) async {
    final controller = _controller();
    await _pump(
      tester,
      _desktop,
      _scaffold(controller),
    );
    await tester.tap(find.text('Library'));
    await tester.settleMotion();
    controller.showsSidebarAsRail = true;
    await tester.settleMotion();
    expect(find.byType(GlassTabSidebarRow), findsNWidgets(2));
    await tester.tap(find.byType(GlassTabSidebarRow).at(1));
    await tester.settleMotion();
    expect(controller.collapsedGroups, isEmpty);
    expect(find.byType(GlassTabSidebarRow), findsNWidgets(4));
    controller.showsSidebarAsRail = false;
    await tester.settleMotion();
    expect(_order(tester), ['Home', 'Library', 'Books', 'Songs']);
  });

  testWidgets('a bar on the phone shows every tab in its own order, whatever '
      'group hides it', (tester) async {
    final controller = _controller()..collapsedGroups = {'library'};
    await _pump(tester, const Size(400, 800), _scaffold(controller));
    expect(find.byType(GlassTabSidebar), findsNothing);
    expect(_order(tester, across: true), ['Books', 'Home', 'Songs']);
    await tester.tap(find.text('Songs'));
    await tester.settleMotion();
    expect(find.text('Songs page'), findsOneWidget);
    expect(controller.collapsedGroups, {'library'});

    tester.view.physicalSize = _desktop;
    await tester.settleMotion();
    expect(_order(tester), ['Home', 'Library']);
    expect(find.text('Songs page'), findsOneWidget);
  });

  testWidgets("iPhone Duo's column shows every tab in its own order", (
    tester,
  ) async {
    final controller = _controller()..collapsedGroups = {'library'};
    for (final pose in [duoCover, duoInner]) {
      pose.window.apply(tester);
      await tester.pumpWidget(duoApp(_scaffold(controller), pose));
      await tester.settleMotion();
      expect(find.byType(GlassTabSidebar), findsNothing);
      expect(find.text('Library'), findsNothing);
      for (final (index, title) in ['Books', 'Home', 'Songs'].indexed) {
        final platter = tester.getRect(find.byType(RawGlassSelector));
        await tester.tapAt(
          platter.topCenter + Offset(0, platter.height * (index + 0.5) / 3),
        );
        await tester.settleMotion();
        expect(find.text('$title page'), findsOneWidget);
      }
    }
  });

  testWidgets('a menu opens from the row of a sidebar over the content, which '
      'stays', (tester) async {
    final controller = _controller();
    final chosen = <String>[];
    await _pump(
      tester,
      _desktop,
      GlassTabScaffold(
        controller: controller,
        layout: GlassTabLayoutPolicy.custom(
          (environment, size) => const GlassTabLayout.sidebar(),
        ),
        tabs: [
          _tab('Home'),
          _tab(
            'Books',
            menu: [
              GlassMenuItem(title: 'Pin', onPressed: () => chosen.add('pin')),
            ],
          ),
        ],
      ),
    );
    await tester.toggleGlassSidebar();
    expect(controller.showsSidebar, isTrue);
    await tester.pickGlassContextMenuItem(find.glassTab('Books'), 'Pin');
    expect(chosen, ['pin']);
    expect(controller.showsSidebar, isTrue);
    expect(find.text('Home page'), findsOneWidget);
  });
}
