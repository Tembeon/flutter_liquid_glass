import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _page(String title) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(title: Text(title)),
  child: Text('body of $title'),
);

void main() {
  for (final (name, pages) in [
    ('its secondary column', null),
    (
      'its pages',
      [GlassPage<void>(key: const ValueKey('page'), child: _page('Detail'))],
    ),
  ]) {
    testWidgets('a split view out of sight moves $name between its columns '
        'and its stack, and a screen reader reads it once it shows again', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final hidden = ValueNotifier(false);
      addTearDown(hidden.dispose);
      const wide = GlassTestWindows.iPadFull;
      const narrow = GlassTestWindows.iPhone;
      for (final (from, to) in [(wide, narrow), (narrow, wide)]) {
        from.apply(tester);
        hidden.value = false;
        await tester.pumpWidget(
          GlassTestApp(
            key: ValueKey(from),
            // As a tab scaffold keeps the tabs it does not show.
            home: ValueListenableBuilder(
              valueListenable: hidden,
              builder: (context, hidden, child) =>
                  Offstage(offstage: hidden, child: child),
              child: GlassSplitView(
                primary: _page('List'),
                secondary: _page('Detail'),
                secondaryPages: pages,
                onDidRemoveSecondaryPage: pages == null ? null : (_) {},
              ),
            ),
          ),
        );
        await tester.settleMotion();
        hidden.value = true;
        await tester.settleMotion();
        to.apply(tester);
        await tester.settleMotion();
        expect(tester.takeException(), isNull, reason: '$from to $to');
        hidden.value = false;
        await tester.settleMotion();
        expect(find.semantics.byLabel('body of Detail'), findsOne);
      }
      handle.dispose();
    });
  }

  testWidgets('a tab that shows its list beside a detail is read as the window '
      'narrows past the sidebar and widens again', (tester) async {
    final handle = tester.ensureSemantics();
    const wide = GlassTestWindow('wide', size: Size(1194, 834));
    const narrow = GlassTestWindow('narrow', size: Size(700, 834));
    wide.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassTabScaffold(
          tabs: [
            GlassTab(
              id: 'mail',
              icon: const SizedBox.square(dimension: 20),
              label: const Text('Mail'),
              builder: (_) => _page('List'),
              detailPlaceholderBuilder: (_) => const Text('Nothing open'),
            ),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    expect(find.semantics.byLabel('Nothing open'), findsOne);
    for (final window in [narrow, wide]) {
      window.apply(tester);
      await tester.settleMotion();
      expect(tester.takeException(), isNull, reason: '$window');
      expect(find.semantics.byLabel('Nothing open'), findsOne);
    }
    expect(find.semantics.byLabel('body of List'), findsOne);
    handle.dispose();
  });

  testWidgets('a sidebar that hides scrolled under a screen reader takes '
      'another title out of sight, and is read once it shows again', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    const GlassTestWindow(
      'wide',
      size: Size(1194, 834),
      padding: EdgeInsets.only(top: 24, bottom: 20),
    ).apply(tester);
    final split = GlassSplitViewController();
    addTearDown(split.dispose);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    Widget app({required bool large}) => GlassTestApp(
      home: GlassSplitView(
        controller: split,
        primary: GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('List'),
            largeTitle: large ? const Text('All lists') : null,
          ),
          child: GlassContentScroll(
            child: ListView.builder(
              controller: scroll,
              itemCount: 30,
              itemBuilder: (_, i) =>
                  GlassListRow(title: Text('row $i'), onPressed: () {}),
            ),
          ),
        ),
        secondary: _page('Detail'),
      ),
    );
    await tester.pumpWidget(app(large: true));
    await tester.settleMotion();
    scroll.jumpTo(260);
    await tester.settleMotion();
    split.hide(GlassSplitViewColumn.primary);
    await tester.settleMotion();
    await tester.pumpWidget(app(large: false));
    await tester.settleMotion();
    expect(tester.takeException(), isNull);
    expect(find.semantics.byLabel('row 9'), findsNothing);
    split.show(GlassSplitViewColumn.primary);
    await tester.settleMotion();
    expect(find.semantics.byLabel('row 9'), findsOne);
    handle.dispose();
  });
}
