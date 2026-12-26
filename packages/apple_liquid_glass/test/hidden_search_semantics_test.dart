import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _rows(String at, int count) => ListView(
  children: [
    GlassListSection(
      children: [
        for (var i = 0; i < count; i++)
          GlassListRow(title: Text('$at $i'), onPressed: () {}),
      ],
    ),
  ],
);

void main() {
  // An app's own scroll view and one under the page's edges.
  for (final edges in [false, true]) {
    testWidgets('results that build and lay out again once the search has '
        'closed keep the semantics whole'
        '${edges ? ', under a GlassContentScroll' : ''}', (tester) async {
      final semantics = tester.ensureSemantics();
      const GlassTestWindow(
        'iPad in portrait',
        size: Size(1032, 1376),
      ).apply(tester);
      final search = GlassSearchController();
      final tabs = GlassTabController(initialTab: 'list');
      addTearDown(search.dispose);
      addTearDown(tabs.dispose);
      Widget page(String title, Widget rows) => GlassPageScaffold(
        navigationBar: GlassNavigationBar(largeTitle: Text(title)),
        child: edges ? GlassContentScroll(child: rows) : rows,
      );
      void open(String name) => tabs.setPages('list', [
        GlassPage<void>(
          key: ValueKey(name),
          child: page(name, _rows(name, 20)),
        ),
      ]);
      await tester.pumpWidget(
        GlassTestApp(
          home: GlassTabScaffold(
            controller: tabs,
            search: GlassTabBarSearch(controller: search),
            searchBuilder: (context) => page(
              'Search',
              ListenableBuilder(
                listenable: search,
                builder: (context, _) =>
                    _rows('Found', search.text.isEmpty ? 40 : 2),
              ),
            ),
            tabs: [
              GlassTab(
                id: 'list',
                icon: const SizedBox.square(dimension: 24),
                label: const Text('List'),
                builder: (context) => page('List', _rows('Row', 40)),
                detailPlaceholderBuilder: (context) => const Text('None open'),
              ),
              GlassTab(
                id: 'other',
                icon: const SizedBox.square(dimension: 24),
                label: const Text('Other'),
                builder: (context) => const Text('Other'),
              ),
            ],
          ),
        ),
      );
      await tester.settleMotion();
      open('First');
      await tester.settleMotion();
      search.openView();
      await tester.settleMotion();
      await tester.enterText(find.byType(EditableText), 'x');
      await tester.settleMotion();
      expect(find.semantics.byLabel('Found 1'), findsOne);

      search.closeView();
      open('Second');
      await tester.settleMotion();
      await tester.drag(find.text('Row 3'), const Offset(0, -140));
      await tester.settleMotion();
      open('Third');
      await tester.settleMotion();
      expect(tester.takeException(), isNull);
      expect(find.semantics.byLabel('Third 0'), findsOne);
      expect(find.semantics.byLabel('Found 1'), findsNothing);

      search.openView();
      await tester.settleMotion();
      expect(find.semantics.byLabel('Found 1'), findsOne);
      semantics.dispose();
    });
  }
}
