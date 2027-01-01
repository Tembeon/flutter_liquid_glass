import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/glass_failure.dart';

void _window(WidgetTester tester, Size size, {double top = 0}) {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  tester.view.padding = FakeViewPadding(top: top * 2);
  addTearDown(tester.view.reset);
}

Widget _page(String name) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(title: Text(name)),
  child: ListView(children: [Text('$name page')]),
);

List<GlassTab> _tabs({
  bool list = false,
  String inbox = 'Inbox',
  VoidCallback? onReselected,
}) => [
  GlassTab(
    id: 'inbox',
    icon: const SizedBox.square(dimension: 24),
    label: Text(inbox),
    builder: (context) => _page(inbox),
    onReselected: onReselected,
    detailPlaceholderBuilder: list
        ? (context) => const Text('Nothing open')
        : null,
  ),
  GlassTab(
    id: 'drafts',
    icon: const SizedBox.square(dimension: 24),
    label: const Text('Drafts'),
    builder: (context) => _page('Drafts'),
  ),
  GlassTab(
    id: 'sent',
    icon: const SizedBox.square(dimension: 24),
    label: const Text('Sent'),
    builder: (context) => _page('Sent'),
  ),
];

bool _searchFocused(WidgetTester tester) => tester
    .widgetList<EditableText>(
      find.descendant(
        of: find.byType(GlassSearchField),
        matching: find.byType(EditableText),
      ),
    )
    .any((field) => field.focusNode.hasFocus);

// The tab sidebar over the content, hidden into its button, and a list
// tab's column beside its pages, whatever the window.
final _sidebarOver = GlassTabLayoutPolicy.custom(
  (environment, size) => const GlassTabLayout.sidebar(),
);

void main() {
  testWidgets('find.glassTab finds a tab bar tab by its title or id, not '
      'its title elsewhere, and selectGlassTab taps it', (tester) async {
    var tab = 0;
    await tester.pumpWidget(
      GlassTestApp(
        home: StatefulBuilder(
          builder: (context, set) => Column(
            children: [
              const Text('Inbox'),
              const Spacer(),
              GlassTabBar(
                selectedIndex: tab,
                onDestinationSelected: (index) => set(() => tab = index),
                destinations: const [
                  GlassTabDestination(
                    icon: SizedBox.square(dimension: 24),
                    label: Text('Inbox'),
                  ),
                  GlassTabDestination(
                    id: 'drafts',
                    icon: SizedBox.square(dimension: 24),
                    label: Text('Drafts'),
                  ),
                  GlassTabDestination(
                    icon: SizedBox.square(dimension: 24),
                    label: Text('Sent'),
                    semanticLabel: 'Sent mail',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Inbox'), findsNWidgets(2));
    expect(find.glassTab('Inbox'), findsOneWidget);
    expect(find.glassTab('drafts'), findsOneWidget);
    expect(find.glassTab('Drafts'), findsOneWidget);
    expect(find.glassTab('Sent mail'), findsOneWidget);
    expect(find.glassTab('Outbox'), findsNothing);
    await tester.selectGlassTab('drafts');
    expect(tab, 1);
    expect(find.glassTab('drafts'), findsOneWidget, reason: 'one copy');
    await tester.selectGlassTab('Sent mail');
    expect(tab, 2);
    await tester.selectGlassTab('Inbox');
    expect(tab, 0);
  });

  testWidgets('selectGlassTab of a tab that does not show says what it takes, '
      'and which tabs show', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    Future<void> show(Widget home) async {
      await tester.pumpWidget(GlassTestApp(home: home));
      await tester.settleMotion();
    }

    Matcher failsWith(String shown) => throwsA(
      isA<FlutterError>().having(
        (error) => error.message,
        'message',
        'No tab of draft shows on screen. selectGlassTab takes the id of a '
            'tab or what it reads, its semanticLabel or its label$shown.',
      ),
    );

    await show(
      Align(
        alignment: Alignment.bottomCenter,
        child: GlassTabBar(
          selectedIndex: 0,
          onDestinationSelected: (_) {},
          destinations: const [
            GlassTabDestination(
              icon: SizedBox.square(dimension: 24),
              label: Text('Inbox'),
            ),
            GlassTabDestination(
              id: 'drafts',
              icon: SizedBox.square(dimension: 24),
              label: Text('Drafts'),
            ),
            GlassTabDestination(
              id: 'sent',
              icon: SizedBox.square(dimension: 24),
              label: Text('Sent'),
              semanticLabel: 'Sent mail',
            ),
            GlassTabDestination(
              id: 'search',
              icon: SizedBox.square(dimension: 24),
              label: Text('Search'),
              prominent: true,
            ),
          ],
        ),
      ),
    );
    await expectLater(
      tester.selectGlassTab('draft'),
      failsWith(
        ': "Inbox", \'drafts\' ("Drafts"), \'sent\' ("Sent mail"), '
        '\'search\' ("Search")',
      ),
    );

    await show(const SizedBox.expand());
    await expectLater(
      tester.selectGlassTab('draft'),
      failsWith('; none shows'),
    );

    await tester.pumpWidget(const SizedBox());
    _window(tester, const Size(1210, 834), top: 32);
    await show(GlassTabScaffold(tabs: _tabs()));
    expect(find.byType(GlassTabSidebar), findsOneWidget);
    await expectLater(
      tester.selectGlassTab('draft'),
      failsWith(
        ': \'inbox\' ("Inbox"), \'drafts\' ("Drafts"), \'sent\' ("Sent")',
      ),
    );
  });

  testWidgets("a sidebar's groups: selectGlassTab opens the one that hides "
      'its tab, toggleGlassTabGroup taps a header, and the rows open their '
      'menus', (tester) async {
    _window(tester, const Size(1210, 834), top: 32);
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    final chosen = <String>[];
    List<GlassMenuEntry> menu(String of) => [
      GlassMenuItem(title: 'Rename', onPressed: () => chosen.add(of)),
    ];
    final group = GlassTabGroup(
      id: 'lists',
      label: const Text('Lists'),
      menuChildren: menu('lists'),
    );
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassTabScaffold(
          controller: controller,
          tabs: [
            ..._tabs(),
            GlassTab(
              id: 'groceries',
              icon: const SizedBox.square(dimension: 24),
              label: const Text('Groceries'),
              group: group,
              menuChildren: menu('groceries'),
              builder: (context) => _page('Groceries'),
            ),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    expect(find.glassTabGroup('lists'), findsOneWidget);
    expect(find.glassTabGroup('Lists'), findsOneWidget);
    expect(find.glassTab('Lists'), findsNothing);
    await tester.toggleGlassTabGroup('Lists');
    expect(controller.collapsedGroups, {'lists'});
    expect(find.glassTab('groceries'), findsNothing);
    await tester.selectGlassTab('groceries');
    expect(controller.collapsedGroups, isEmpty);
    expect(find.text('Groceries page'), findsOneWidget);
    await expectLater(
      tester.toggleGlassTabGroup('people'),
      throwsA(
        isFlutterError.having(
          (error) => error.message,
          'message',
          endsWith(': \'lists\' ("Lists").'),
        ),
      ),
    );

    await tester.pickGlassContextMenuItem(find.glassTab('groceries'), 'Rename');
    await tester.pickGlassContextMenuItem(
      find.glassTabGroup('lists'),
      'Rename',
    );
    expect(chosen, ['groceries', 'lists']);
    expect(controller.collapsedGroups, isEmpty);
  });

  testWidgets('find.glassTab finds a tab whose title the bar squeezes into '
      'its room', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    var tab = 0;
    const titles = ['Notifications', 'Conversations', 'Bookmarks', 'Archive'];
    await tester.pumpWidget(
      GlassTestApp(
        home: StatefulBuilder(
          builder: (context, set) => GlassFloatingTabBar(
            tabBar: GlassTabBar(
              selectedIndex: tab,
              onDestinationSelected: (index) => set(() => tab = index),
              destinations: [
                for (final title in titles)
                  GlassTabDestination(
                    id: title.toLowerCase(),
                    icon: const SizedBox.square(dimension: 24),
                    label: Text(title),
                  ),
              ],
            ),
            child: const Align(child: Text('Conversations')),
          ),
        ),
      ),
    );
    for (final title in titles) {
      expect(find.glassTab(title), findsOneWidget);
    }
    await tester.selectGlassTab('conversations');
    expect(tab, 1);
  });

  testWidgets('selectGlassTab opens a minimized bar before it picks the tab, '
      'and fails where a page hides the bar', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final hides = ValueNotifier(false);
    addTearDown(hides.dispose);
    final pressed = <String>[];
    GlassTab tab(String title) => GlassTab(
      id: title.toLowerCase(),
      icon: const SizedBox.square(dimension: 24),
      label: Text(title),
      builder: (context) => ValueListenableBuilder(
        valueListenable: hides,
        builder: (context, hidden, _) => GlassPageScaffold(
          hidesTabBar: hidden,
          child: GlassContentScroll(
            child: ListView(
              children: [
                for (var i = 0; i < 40; i++)
                  GlassListRow(
                    title: Text('$title $i'),
                    onPressed: () => pressed.add('$title $i'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassTabScaffold(
          minimizeBehavior: GlassTabBarMinimizeBehavior.onScrollDown,
          tabs: [tab('Songs'), tab('Albums')],
        ),
      ),
    );
    await tester.scrollGlassContent(find.byType(ListView), 400);

    await tester.selectGlassTab('albums');
    expect(find.text('Albums 0').hitTestable(), findsOneWidget);

    hides.value = true;
    await tester.settleMotion();
    await expectLater(
      tester.selectGlassTab('songs'),
      throwsGlassFailure('The tab bar of songs is hidden'),
    );
    expect(pressed, isEmpty);
  });

  testWidgets('find.glassTab finds a prominent tab in its circle', (
    tester,
  ) async {
    _window(tester, const Size(402, 874));
    var tab = 0;
    await tester.pumpWidget(
      GlassTestApp(
        home: StatefulBuilder(
          builder: (context, set) => Align(
            alignment: Alignment.bottomCenter,
            child: GlassTabBar(
              selectedIndex: tab,
              onDestinationSelected: (index) => set(() => tab = index),
              destinations: const [
                GlassTabDestination(
                  icon: SizedBox.square(dimension: 24),
                  label: Text('Home'),
                ),
                GlassTabDestination(
                  icon: SizedBox.square(dimension: 24),
                  label: Text('Library'),
                ),
                GlassTabDestination(
                  icon: SizedBox.square(dimension: 24),
                  label: Text('Search'),
                  prominent: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.glassTab('Search'), findsOneWidget);
    await tester.selectGlassTab('Search');
    expect(tab, 2);
    await tester.selectGlassTab('Library');
    expect(tab, 1);
  });

  testWidgets('selectGlassTab picks a tab of a tab scaffold from its bar on '
      'a phone', (tester) async {
    _window(tester, const Size(402, 874), top: 62);
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassTabScaffold(controller: controller, tabs: _tabs()),
      ),
    );
    await tester.settleMotion();
    await tester.selectGlassTab('Sent');
    expect(controller.selectedTab, 'sent');
    expect(find.text('Sent page'), findsOneWidget);
  });

  testWidgets('selectGlassTab picks a row of the tab sidebar beside the '
      'content', (tester) async {
    _window(tester, const Size(1210, 834), top: 32);
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassTabScaffold(controller: controller, tabs: _tabs()),
      ),
    );
    await tester.settleMotion();
    expect(find.byType(GlassTabSidebar), findsOneWidget);
    await tester.selectGlassTab('drafts');
    expect(controller.selectedTab, 'drafts');
    expect(find.text('Drafts page'), findsOneWidget);
  });

  testWidgets('selectGlassTab shows a sidebar hidden into its button and '
      'picks the row', (tester) async {
    _window(tester, const Size(1032, 1376), top: 32);
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassTabScaffold(
          controller: controller,
          layout: _sidebarOver,
          tabs: _tabs(),
        ),
      ),
    );
    await tester.settleMotion();
    expect(find.glassTab('Sent'), findsNothing);
    await tester.selectGlassTab('Sent');
    expect(controller.selectedTab, 'sent');
  });

  testWidgets('toggleGlassSidebar hides and shows the list column of a '
      'split view', (tester) async {
    _window(tester, const Size(1210, 834));
    final controller = GlassSplitViewController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassSplitView(
          controller: controller,
          primary: _page('List'),
          secondary: _page('Detail'),
        ),
      ),
    );
    await tester.settleMotion();
    double listRight() => tester.getRect(find.text('List page')).right;
    expect(listRight(), greaterThan(0));
    await tester.toggleGlassSidebar();
    expect(controller.showsPrimary, isFalse);
    expect(listRight(), lessThanOrEqualTo(0));
    await tester.toggleGlassSidebar();
    expect(controller.showsPrimary, isTrue);
    expect(listRight(), greaterThan(0));
  });

  testWidgets(
    'find.glassSidebarButton needs semantics on',
    semanticsEnabled: false,
    (tester) async {
      expect(find.glassSidebarButton, throwsStateError);
    },
  );

  testWidgets('find.glassSidebarButton finds the sidebar button shown or '
      'hidden', (tester) async {
    _window(tester, const Size(1210, 834));
    final controller = GlassSplitViewController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassSplitView(
          controller: controller,
          primary: _page('List'),
          secondary: _page('Detail'),
        ),
      ),
    );
    await tester.settleMotion();
    expect(find.glassSidebarButton(), findsOneWidget);
    controller.showsPrimary = false;
    await tester.settleMotion();
    expect(find.glassSidebarButton(), findsOneWidget);
  });

  testWidgets('toggleGlassSidebar tells the tab sidebar from the list '
      "column of a tab's split view by the shell", (tester) async {
    _window(tester, const Size(1032, 1376), top: 32);
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassTabScaffold(
          controller: controller,
          layout: _sidebarOver,
          tabs: _tabs(list: true),
        ),
      ),
    );
    await tester.settleMotion();
    await expectLater(
      tester.toggleGlassSidebar(),
      throwsGlassFailure('Several shells'),
    );
    await tester.toggleGlassSidebar(find.byType(GlassSplitView));
    expect(controller.splitOf('inbox').showsPrimary, isFalse);
    for (final (shell, shown) in [
      (GlassTabScaffold, true),
      (GlassTabScaffold, false),
      (GlassTabScaffold, true),
      (GlassTabSidebar, false),
    ]) {
      await tester.toggleGlassSidebar(find.byType(shell));
      expect(controller.showsSidebar, shown, reason: '$shell');
    }
  });

  for (final physics in [
    const ClampingScrollPhysics(),
    const BouncingScrollPhysics(),
  ]) {
    testWidgets('scrollGlassContent stops at the end of the content, '
        '${physics.runtimeType}', (tester) async {
      _window(tester, const Size(402, 874));
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: ListView.builder(
            controller: scroll,
            physics: physics,
            itemCount: 40,
            itemBuilder: (context, i) =>
                SizedBox(height: 44, child: Text('Note $i')),
          ),
        ),
      );
      await tester.scrollGlassContent(find.byType(ListView), 100000);
      expect(scroll.offset, moreOrLessEquals(40 * 44 - 874, epsilon: 0.5));
      await tester.scrollGlassContent(find.byType(ListView), -100000);
      expect(scroll.offset, moreOrLessEquals(0, epsilon: 0.5));
    });
  }

  testWidgets('scrollGlassContent says so when the content does not scroll', (
    tester,
  ) async {
    _window(tester, const Size(402, 874));
    await tester.pumpWidget(
      GlassTestApp(
        home: ListView.builder(
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 40,
          itemBuilder: (context, i) =>
              SizedBox(height: 44, child: Text('Note $i')),
        ),
      ),
    );
    await expectLater(
      () => tester.scrollGlassContent(find.byType(ListView), 200),
      throwsGlassFailure('The content stopped 200.0 short'),
    );
  });

  testWidgets('scrollGlassContent scrolls the content under the bars by a '
      'finger, there and back', (tester) async {
    _window(tester, const Size(402, 874), top: 62);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassPageScaffold(
          navigationBar: const GlassNavigationBar(largeTitle: Text('Notes')),
          child: GlassContentScroll(
            child: ListView.builder(
              controller: scroll,
              itemCount: 100,
              itemBuilder: (context, i) =>
                  SizedBox(height: 44, child: Text('Note $i')),
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    await tester.scrollGlassContent(find.byType(GlassContentScroll), 300);
    expect(scroll.offset, moreOrLessEquals(300, epsilon: 0.5));
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.scrollGlassContent(find.byType(ListView), -120);
    expect(scroll.offset, moreOrLessEquals(180, epsilon: 0.5));
  });

  group('page actions', () {
    Future<GlobalKey<NavigatorState>> pushed(WidgetTester tester) async {
      _window(tester, const Size(402, 874), top: 62);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        GlassTestApp(
          navigatorKey: navigator,
          home: _page('Home'),
        ),
      );
      await tester.settleMotion();
      unawaited(
        navigator.currentState!.push(
          GlassPageRoute<void>(builder: (context) => _page('Next')),
        ),
      );
      await tester.settleMotion();
      return navigator;
    }

    testWidgets('popGlassPage taps the back button and waits for the page '
        'to go', (tester) async {
      final navigator = await pushed(tester);
      expect(find.backButton(), findsOneWidget);
      await tester.popGlassPage();
      expect(find.backButton(), findsNothing);
      expect(navigator.currentState!.canPop(), isFalse);
      expect(find.text('Next page'), findsNothing);
      expect(find.text('Home page'), findsOneWidget);
      expect(tester.binding.hasScheduledFrame, isFalse);
      await expectLater(
        tester.popGlassPage(),
        throwsGlassFailure('No navigation bar shows a back button.'),
      );
    });

    testWidgets('popGlassPage taps a back button the app made of the chevron', (
      tester,
    ) async {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        GlassTestApp(navigatorKey: navigator, home: _page('Home')),
      );
      unawaited(
        navigator.currentState!.push(
          GlassPageRoute<void>(
            builder: (context) => GlassPageScaffold(
              navigationBar: GlassNavigationBar(
                leading: [
                  GlassBarButton(
                    icon: const GlassBackChevron(),
                    semanticLabel: 'Back',
                    onPressed: () => Navigator.maybePop(context),
                  ),
                ],
              ),
              child: const Text('Next page'),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      await tester.popGlassPage();
      expect(find.text('Next page'), findsNothing);
    });

    testWidgets('popGlassPage goes from the content of a stacked split view '
        'to its sidebar', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        GlassTestApp(
          home: GlassSplitView(
            primary: _page('Side'),
            secondary: Navigator(
              onGenerateRoute: (settings) =>
                  GlassPageRoute<void>(builder: (context) => _page('Content')),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      expect(find.text('Side page'), findsNothing);
      await tester.popGlassPage();
      expect(find.text('Side page'), findsOneWidget);
    });

    testWidgets('swipeGlassPageBack pops the page from its leading edge', (
      tester,
    ) async {
      final navigator = await pushed(tester);
      await tester.swipeGlassPageBack();
      expect(navigator.currentState!.canPop(), isFalse);
      expect(find.text('Next page'), findsNothing);
      expect(tester.binding.hasScheduledFrame, isFalse);
    });

    testWidgets('startGlassPageBackSwipe holds the page where it has come, '
        'and a release short of half returns it', (tester) async {
      final navigator = await pushed(tester);
      final rest = tester.getTopLeft(find.text('Next page'));
      final gesture = await tester.startGlassPageBackSwipe(0.3);
      expect(
        tester.getTopLeft(find.text('Next page')).dx - rest.dx,
        moreOrLessEquals(402 * 0.3, epsilon: 0.5),
      );
      await gesture.up();
      await tester.settleMotion();
      expect(navigator.currentState!.canPop(), isTrue);
      expect(tester.getTopLeft(find.text('Next page')), rest);
    });
  });

  for (final (window, bar) in const [
    (GlassTestWindows.iPhone, GlassTabPlacement.bottom),
    (GlassTestWindows.duoCover, GlassTabPlacement.column),
    (GlassTestWindows.iPadFull, GlassTabPlacement.sidebar),
  ]) {
    testWidgets(
      '$window: a tab that stands in the sidebar alone is found there only, '
      'and the tabs around it where they stand',
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      (tester) async {
        final controller = GlassTabController();
        addTearDown(controller.dispose);
        window.apply(tester);
        const glyph = SizedBox.square(dimension: 24);
        await tester.pumpWidget(
          GlassTestApp(
            home: GlassTabScaffold(
              controller: controller,
              layout: const GlassTabLayoutPolicy.desktop(),
              tabs: [
                for (final (id, title, alone, prominent) in const [
                  ('inbox', Text('Inbox'), false, false),
                  ('old notes', Text('Notes'), true, false),
                  ('new', Text('New'), false, true),
                  ('notes', Text('Notes'), false, false),
                  ('trash', Text('Trash'), true, false),
                ])
                  GlassTab(
                    id: id,
                    icon: glyph,
                    label: title,
                    sidebarOnly: alone,
                    prominent: prominent,
                    builder: (_) => _page(id),
                  ),
              ],
            ),
          ),
        );
        await tester.settleMotion();
        final stands = bar == GlassTabPlacement.sidebar;
        for (final tab in ['old notes', 'trash']) {
          expect(
            find.glassTab(tab),
            stands ? findsOneWidget : findsNothing,
            reason: tab,
          );
        }
        for (final tab in [
          'notes',
          if (bar != GlassTabPlacement.column) 'new',
          'inbox',
          if (stands) ...['trash', 'old notes'],
        ]) {
          await tester.selectGlassTab(tab);
          expect(controller.selectedTab, tab);
        }
        if (stands) return;
        await expectLater(
          tester.selectGlassTab('trash'),
          throwsGlassFailure('No tab of trash shows on screen'),
        );
      },
    );
  }

  for (final window in const [
    GlassTestWindows.duoCover,
    GlassTestWindows.duoInner,
  ]) {
    testWidgets(
      "$window: the tabs and the search of iPhone Duo's column of bars",
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      (tester) async {
        final search = GlassSearchController();
        addTearDown(search.dispose);
        window.apply(tester);
        await tester.pumpWidget(
          GlassTestApp(
            home: GlassTabScaffold(
              tabs: _tabs(),
              search: GlassTabBarSearch(controller: search),
              searchBuilder: (_) => _page('Results'),
            ),
          ),
        );
        await tester.settleMotion();
        expect(find.byType(GlassTabBar), findsNothing);
        expect(find.text('Drafts'), findsNothing);
        for (final (tab, page) in [
          ('drafts', 'Drafts page'),
          ('Sent', 'Sent page'),
          ('inbox', 'Inbox page'),
        ]) {
          expect(find.glassTab(tab), findsWidgets);
          await tester.selectGlassTab(tab);
          expect(find.text(page), findsOneWidget);
        }

        await tester.openGlassSearch();
        expect(search.isOpen, isTrue);
        expect(_searchFocused(tester), isTrue);
        await tester.enterGlassText(find.byType(GlassSearchField), 'lake');
        expect(search.text, 'lake');
        await tester.closeGlassSearch();
        expect(search.text, isEmpty);
        final stays = window == GlassTestWindows.duoInner;
        expect(search.isOpen, stays);
        expect(
          find.text(stays ? 'Results page' : 'Inbox page'),
          findsOneWidget,
        );
        await tester.selectGlassTab('Drafts');
        expect(search.isOpen, isFalse);
        expect(find.text('Drafts page'), findsOneWidget);
      },
    );
  }

  testWidgets(
    "the bar items, their overflow and the back button of iPhone Duo's column "
    'of bars',
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    (tester) async {
      final tapped = <String>[];
      GlassBarItem item(String name) => GlassBarItem(
        icon: const SizedBox.square(dimension: 20),
        semanticLabel: name,
        onPressed: () => tapped.add(name),
      );
      GlassTestWindows.duoCover.apply(tester);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        GlassTestApp(
          navigatorKey: navigator,
          home: _page('Notes'),
        ),
      );
      unawaited(
        navigator.currentState!.push(
          GlassPageRoute<void>(
            builder: (_) => GlassPageScaffold(
              navigationBar: GlassNavigationBar(
                title: const Text('Note'),
                trailing: [
                  for (final name in ['Add', 'Share', 'Flag', 'Print', 'Info'])
                    item(name),
                ],
              ),
              toolbar: GlassToolbar(
                items: [
                  for (final name in ['Trash', 'Move', 'Reply', 'New'])
                    item(name),
                ],
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      await tester.tapGlassBarItem('Add');
      await tester.pickGlassMenuItem(find.glassBarItem('More'), 'Reply');
      expect(tapped, ['Add', 'Reply']);
      await tester.popGlassPage();
      expect(find.text('Notes page'), findsOneWidget);
    },
  );

  group('search actions', () {
    late GlassSearchController search;

    setUp(() => search = GlassSearchController());
    tearDown(() => search.dispose());

    // A stacked search does not follow a controller: its field's focus
    // alone says it is open.
    Future<void> openTypeAndClose(WidgetTester tester) async {
      await tester.openGlassSearch();
      expect(search.isOpen, isTrue);
      expect(_searchFocused(tester), isTrue);
      expect(tester.binding.hasScheduledFrame, isFalse);
      await tester.enterText(
        find.descendant(
          of: find.byType(GlassSearchField),
          matching: find.byType(EditableText),
        ),
        'fern',
      );
      await tester.settleMotion();
      await tester.closeGlassSearch();
      expect(search.isOpen, isFalse);
      expect(search.text, isEmpty);
      expect(_searchFocused(tester), isFalse);
      expect(tester.binding.hasScheduledFrame, isFalse);
    }

    testWidgets("a toolbar's search item", (tester) async {
      _window(tester, const Size(402, 874), top: 62);
      await tester.pumpWidget(
        GlassTestApp(
          home: GlassPageScaffold(
            navigationBar: const GlassNavigationBar(title: Text('Mail')),
            toolbar: GlassToolbar(
              items: [GlassBarItem.search(controller: search)],
            ),
            child: const SizedBox.expand(),
          ),
        ),
      );
      await tester.settleMotion();
      await openTypeAndClose(tester);
    });

    testWidgets("a navigation bar's stacked search", (tester) async {
      _window(tester, const Size(402, 874), top: 62);
      await tester.pumpWidget(
        GlassTestApp(
          home: GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              largeTitle: const Text('Notes'),
              searchField: GlassSearchField(controller: search),
            ),
            child: GlassContentScroll(
              child: ListView(children: const [Text('Notes page')]),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      await openTypeAndClose(tester);
    });

    testWidgets("a tab bar's search tab", (tester) async {
      _window(tester, const Size(402, 874), top: 62);
      await tester.pumpWidget(
        GlassTestApp(
          home: GlassTabScaffold(
            tabs: _tabs(),
            search: GlassTabBarSearch(controller: search),
            searchBuilder: (context) => _page('Search'),
          ),
        ),
      );
      await tester.settleMotion();
      await openTypeAndClose(tester);
      expect(find.text('Inbox page'), findsOneWidget);
    });

    // A selected tab whose title is as long as the gallery's Components:
    // the middle of its title lies on the field beside the circle.
    Future<void> searchUnderLongTitle(
      WidgetTester tester, {
      VoidCallback? onReselected,
    }) async {
      _window(tester, const Size(402, 874), top: 62);
      await tester.pumpWidget(
        GlassTestApp(
          home: GlassTabScaffold(
            tabs: _tabs(inbox: 'Components', onReselected: onReselected),
            search: GlassTabBarSearch(controller: search),
            searchBuilder: (context) => _page('Search'),
          ),
        ),
      );
      await tester.settleMotion();
    }

    testWidgets("a tab bar's search tab beside a long title", (tester) async {
      await searchUnderLongTitle(tester);
      await openTypeAndClose(tester);
      expect(find.text('Components page'), findsOneWidget);
    });

    testWidgets('selectGlassTab of the selected tab during a search leaves '
        'the search by the circle', (tester) async {
      var reselected = 0;
      await searchUnderLongTitle(tester, onReselected: () => reselected++);
      await tester.openGlassSearch();
      await tester.selectGlassTab('Components');
      expect(search.isOpen, isFalse);
      expect(find.text('Components page'), findsOneWidget);
      expect(reselected, 0);
    });

    testWidgets('selectGlassTab of another tab during a search leaves the '
        'search, then picks the tab', (tester) async {
      await searchUnderLongTitle(tester);
      await tester.openGlassSearch();
      await tester.selectGlassTab('drafts');
      expect(search.isOpen, isFalse);
      expect(find.text('Drafts page'), findsOneWidget);
    });

    testWidgets('of several searches, the one its finder finds', (
      tester,
    ) async {
      _window(tester, const Size(402, 874), top: 62);
      final stacked = GlassSearchController();
      addTearDown(stacked.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              largeTitle: const Text('Notes'),
              searchField: GlassSearchField(controller: stacked),
            ),
            toolbar: GlassToolbar(
              items: [GlassBarItem.search(controller: search)],
            ),
            child: GlassContentScroll(
              child: ListView(children: const [Text('Notes page')]),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      await expectLater(tester.openGlassSearch(), throwsFlutterError);
      await tester.openGlassSearch(find.byType(GlassToolbar));
      expect(search.isOpen, isTrue);
      expect(stacked.isOpen, isFalse);
    });
  });

  group('scrollGlassTo', () {
    final list = find.byKey(const Key('list'));

    Widget page(List<Widget> children) => GlassTestApp(
      home: GlassPageScaffold(
        navigationBar: const GlassNavigationBar(largeTitle: Text('Settings')),
        toolbar: GlassToolbar(
          items: [
            GlassBarButton(label: const Text('Add'), onPressed: () {}),
          ],
        ),
        child: GlassContentScroll(
          child: ListView(key: const Key('list'), children: children),
        ),
      ),
    );

    Widget row(int i) => SizedBox(height: 60, child: Text('Row $i'));

    double scrolled(WidgetTester tester) => tester
        .state<ScrollableState>(
          find.descendant(of: list, matching: find.byType(Scrollable)).first,
        )
        .position
        .pixels;

    testWidgets('brings a control clear of the bars, where ensureVisible '
        'leaves it under one', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final heard = <bool>[];
      await tester.pumpWidget(
        page([
          for (var i = 0; i < 8; i++) row(i),
          GlassSwitch(value: false, onChanged: heard.add),
          for (var i = 8; i < 40; i++) row(i),
        ]),
      );
      final control = find.byType(GlassSwitch);
      await tester.ensureVisible(control);
      await tester.settleMotion();
      await expectLater(
        () => tester.toggleGlassSwitch(control),
        throwsGlassFailure('A finger does not reach GlassSwitch'),
      );
      await tester.scrollGlassTo(control);
      await tester.toggleGlassSwitch(control);
      expect(heard, [true]);

      final at = scrolled(tester);
      await tester.scrollGlassTo(control);
      expect(scrolled(tester), at, reason: 'it is clear already');
    });

    testWidgets('finds a row the list has not built, below and above', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(page([for (var i = 0; i < 200; i++) row(i)]));
      expect(find.text('Row 150'), findsNothing);
      await tester.scrollGlassTo(find.text('Row 150'));
      expect(find.text('Row 150').hitTestable(), findsOneWidget);
      await tester.scrollGlassTo(find.text('Row 3'), scrollView: list);
      expect(find.text('Row 3').hitTestable(), findsOneWidget);
      expect(tester.binding.hasScheduledFrame, isFalse);
      await expectLater(
        () => tester.scrollGlassTo(find.text('Row 200')),
        throwsGlassFailure('scrollGlassTo scrolled ListView'),
      );
    });

    testWidgets('scrolls a row of cards inside the page too, in either '
        'direction', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      for (final direction in TextDirection.values) {
        await tester.pumpWidget(
          Directionality(
            textDirection: direction,
            child: KeyedSubtree(
              key: ValueKey(direction),
              child: GlassTestApp(
                textDirection: direction,
                home: ListView(
                  children: [
                    for (var i = 0; i < 16; i++) row(i),
                    SizedBox(
                      height: 100,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (var i = 0; i < 12; i++)
                              SizedBox(width: 120, child: Text('Card $i')),
                          ],
                        ),
                      ),
                    ),
                    for (var i = 16; i < 40; i++) row(i),
                  ],
                ),
              ),
            ),
          ),
        );
        final card = find.text('Card 9');
        expect(card.hitTestable(), findsNothing);
        await tester.scrollGlassTo(card);
        expect(card.hitTestable(), findsOneWidget, reason: direction.name);
      }
    });

    testWidgets('leaves the wheel of a picker alone, as scrollGlassContent '
        'does', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final turned = <int>[];
      await tester.pumpWidget(
        page([
          for (var i = 0; i < 4; i++) row(i),
          GlassPicker(
            columns: [
              GlassPickerColumn(
                titles: [for (var i = 0; i < 40; i++) 'Size $i'],
                value: 20,
                onChanged: turned.add,
              ),
            ],
          ),
          for (var i = 4; i < 40; i++) row(i),
        ]),
      );
      await tester.settleMotion();
      final wheel = tester.getRect(find.byType(RawGlassWheel));
      expect(wheel.contains(tester.getCenter(list)), isTrue);
      await tester.scrollGlassContent(list, 40);
      await tester.scrollGlassTo(find.text('Row 30'));
      expect(turned, isEmpty);
    });

    testWidgets('fails under an alert', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(page([for (var i = 0; i < 40; i++) row(i)]));
      unawaited(
        showGlassAlert(
          context: tester.element(list),
          title: const Text('Reset?'),
          actions: const [GlassAlertAction(value: 'OK', child: Text('OK'))],
        ),
      );
      await tester.settleMotion();
      await expectLater(
        () => tester.scrollGlassTo(find.text('Row 11')),
        throwsGlassFailure('A finger does not reach Scrollable'),
      );
      await expectLater(
        () => tester.scrollGlassTo(find.text('Row 5')),
        throwsA(isA<FlutterError>()),
      );
    });
  });

  testWidgets('a page swipes back beside a sidebar that floats over its edge', (
    tester,
  ) async {
    GlassTestWindows.iPadFull.apply(tester);
    for (final direction in TextDirection.values) {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        GlassTestApp(
          key: ValueKey(direction),
          textDirection: direction,
          home: GlassTabScaffold(
            tabs: [
              GlassTab(
                id: 'inbox',
                icon: const SizedBox.square(dimension: 24),
                label: const Text('Inbox'),
                builder: (context) => Center(
                  key: navigator,
                  child: GlassButton(
                    onPressed: () => Navigator.of(context).push(
                      GlassPageRoute<void>(builder: (context) => _page('Mail')),
                    ),
                    child: const Text('Open'),
                  ),
                ),
              ),
              ..._tabs().skip(1),
            ],
          ),
        ),
      );
      await tester.settleMotion();
      Future<void> open() async {
        await tester.tap(find.text('Open'));
        await tester.settleMotion();
        expect(find.text('Mail page'), findsOneWidget);
      }

      await open();
      final rest = tester.getTopLeft(find.text('Mail page')).dx;
      final finger = await tester.startGlassPageBackSwipe(0.3);
      final width = GlassTestWindows.iPadFull.size.width;
      expect(
        (tester.getTopLeft(find.text('Mail page')).dx - rest).abs(),
        moreOrLessEquals(width * 0.3, epsilon: 1),
      );
      await finger.cancel();
      await tester.settleMotion();
      await tester.swipeGlassPageBack();
      expect(find.text('Mail page'), findsNothing, reason: direction.name);
    }
  });

  testWidgets('a toolbar the tab bar lies over fails by the tab bar, not by a '
      'page over it', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassTabScaffold(
          tabs: [
            GlassTab(
              id: 'inbox',
              icon: const SizedBox.square(dimension: 24),
              label: const Text('Inbox'),
              builder: (context) => Align(
                alignment: const Alignment(-0.6, 0.92),
                child: GlassSwitch(value: false, onChanged: (_) {}),
              ),
            ),
            ..._tabs().skip(1),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    await expectLater(
      () => tester.toggleGlassSwitch(find.byType(GlassSwitch)),
      throwsA(
        isA<FlutterError>().having(
          (error) => error.message,
          'message',
          allOf(contains('GlassTabBar'), isNot(contains('Close that first'))),
        ),
      ),
    );
  });

  testWidgets('swipeGlassPageBack fails on a page no finger swipes back, and '
      'says why', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      GlassTestApp(navigatorKey: navigator, home: _page('Notes')),
    );
    const start = 'The page on top does not follow a swipe back: ';
    await expectLater(
      () => tester.swipeGlassPageBack(),
      throwsGlassFailure('${start}it is the first page'),
    );
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          builder: (context) => PopScope(canPop: false, child: _page('Draft')),
        ),
      ),
    );
    await tester.settleMotion();
    await expectLater(
      () => tester.startGlassPageBackSwipe(0.4),
      throwsGlassFailure('${start}a PopScope on it refuses to pop'),
    );
    expect(find.text('Draft page'), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse);
    unawaited(
      navigator.currentState!.push(
        PageRouteBuilder<void>(pageBuilder: (context, _, _) => _page('Info')),
      ),
    );
    await tester.settleMotion();
    await expectLater(
      () => tester.swipeGlassPageBack(),
      throwsGlassFailure('${start}it is a PageRouteBuilder<void>'),
    );
  });

  testWidgets('find.glassBarItem finds a bar item by its key, and '
      'tapGlassBarItem taps it', (tester) async {
    var shared = 0;
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Notes'),
            trailing: [
              GlassBarItem(
                key: const ValueKey('share'),
                icon: const SizedBox.square(dimension: 20),
                semanticLabel: 'Share',
                onPressed: () => shared++,
              ),
            ],
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.settleMotion();
    expect(find.glassBarItem(const ValueKey('share')), findsOneWidget);
    expect(find.glassBarItem(const ValueKey('edit')), findsNothing);
    await tester.tapGlassBarItem(const ValueKey('share'));
    expect(shared, 1);
  });

  testWidgets('a bar item is found and tapped by its title, as a screen '
      'reader reads it', (tester) async {
    final tapped = <String>[];
    GlassBarItem item(String name, {String? semanticLabel, Widget? icon}) =>
        GlassBarItem(
          icon: icon,
          label: icon == null ? Text(name) : null,
          semanticLabel: semanticLabel,
          onPressed: () => tapped.add(name),
        );
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Next'),
            trailing: [
              item('Next'),
              item(
                'share',
                semanticLabel: 'Share',
                icon: const SizedBox.square(dimension: 20),
              ),
            ],
          ),
          child: const Center(child: Text('Share')),
        ),
      ),
    );
    await tester.settleMotion();
    expect(find.glassBarItem('Next'), findsOneWidget);
    await tester.tapGlassBarItem('Next');
    await tester.tapGlassBarItem('Share');
    expect(tapped, ['Next', 'share']);
  });

  testWidgets('tapGlassBarItem of an item that does not show says what it '
      'takes, and which items show', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    Future<void> failsWith(Object item, String shown) => expectLater(
      () => tester.tapGlassBarItem(item),
      throwsA(
        isA<FlutterError>().having(
          (error) => error.message,
          'message',
          'No bar item of $item shows on screen. tapGlassBarItem takes the key '
              'of an item or what it reads, its semanticLabel or its '
              'label$shown.',
        ),
      ),
    );

    GlassBarItem item(String name, {LocalKey? key}) =>
        GlassBarItem(key: key, label: Text(name), onPressed: () {});
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            leading: [item('Cancel')],
            title: const Text('Note'),
            trailing: [
              GlassBarItem(
                key: const ValueKey('share'),
                icon: const SizedBox.square(dimension: 20),
                semanticLabel: 'Share',
                onPressed: () {},
              ),
            ],
          ),
          toolbar: GlassToolbar(
            items: [
              item('Edit', key: const ValueKey('edit')),
              const GlassBarSpacer(),
              const GlassBarItem.custom(
                key: ValueKey('count'),
                child: Text('3 notes'),
              ),
            ],
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.settleMotion();
    const shown =
        ': [<\'edit\'>] ("Edit"), [<\'count\'>], "Cancel", '
        '[<\'share\'>] ("Share")';
    await failsWith('share', shown);
    await failsWith(const ValueKey('save'), shown);
    await failsWith(0, shown);

    await tester.pumpWidget(
      const GlassTestApp(home: GlassPageScaffold(child: SizedBox.expand())),
    );
    await tester.settleMotion();
    await failsWith('share', '; none shows');
  });
  group('a bar item that its bar does not draw', () {
    final tapped = <String>[];
    setUp(tapped.clear);

    Future<void> pump(WidgetTester tester, List<String> items) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        GlassTestApp(
          home: GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: const Text('Notes'),
              trailing: [
                for (final name in items)
                  GlassBarItem(
                    key: ValueKey(name),
                    icon: const SizedBox.square(dimension: 22),
                    semanticLabel: name,
                    onPressed: () => tapped.add(name),
                  ),
              ],
            ),
            child: const SizedBox.expand(),
          ),
        ),
      );
      await tester.settleMotion();
    }

    testWidgets('is not found: an item of the app named More is the only one '
        'where all have room', (tester) async {
      await pump(tester, ['Share', 'More']);
      expect(find.glassBarItem('More'), findsOneWidget);
      await tester.tapGlassBarItem('More');
      expect(tapped, ['More']);
    });

    testWidgets('is not found where it has no room, until it has some again', (
      tester,
    ) async {
      final many = [for (var i = 0; i < 8; i++) 'Item $i'];
      await pump(tester, many);
      expect(find.glassBarItem('Item 0'), findsOneWidget);
      expect(find.glassBarItem('Item 7'), findsNothing);
      expect(find.glassBarItem(const ValueKey('Item 7')), findsNothing);

      await tester.pickGlassMenuItem(find.glassBarItem('More'), 'Item 7');
      expect(tapped, ['Item 7']);

      await pump(tester, many.sublist(4));
      expect(find.glassBarItem('Item 7'), findsOneWidget);
      expect(find.glassBarItem('More'), findsNothing);
    });

    testWidgets('fails a tap with the items that show, the overflow button '
        'among them', (tester) async {
      await pump(tester, [for (var i = 0; i < 8; i++) 'Item $i']);
      await expectLater(
        () => tester.tapGlassBarItem('Item 7'),
        throwsA(
          isA<FlutterError>().having(
            (error) => error.message,
            'message',
            allOf(
              startsWith('No bar item of Item 7 shows on screen.'),
              contains('("Item 5")'),
              isNot(contains('("Item 6")')),
              endsWith(', "More".'),
            ),
          ),
        ),
      );
    });
  });
}
