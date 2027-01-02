import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// A page that counts its taps and says the safe area it stands in.
class const _Page(final String name) extends StatefulWidget {
  @override
  State<_Page> createState() => _PageState();
}

class _PageState() extends State<_Page> {
  int taps = 0;
  EdgeInsets padding = EdgeInsets.zero;

  @override
  Widget build(BuildContext context) {
    padding = MediaQuery.paddingOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => taps++),
      child: SizedBox.expand(
        key: Key('box ${widget.name}'),
        child: Center(child: Text('${widget.name} $taps')),
      ),
    );
  }
}

_PageState _page(WidgetTester tester, String name) =>
    tester.state(find.byWidgetPredicate((w) => w is _Page && w.name == name));

GlassTab _tab(String id, {Widget? page, bool list = false}) => GlassTab(
  id: id,
  icon: const SizedBox.square(dimension: 24),
  label: Text(id),
  builder: (context) => page ?? _Page(id),
  detailPlaceholderBuilder: list ? (context) => const Text('nothing') : null,
);

// A row of each tab, of the app's own.
class const _Panel({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final tabs = GlassTabs.of(context);
    return Column(
      children: [
        for (final tab in tabs.all)
          GestureDetector(
            onTap: () => tabs.select(tab.id),
            child: Text(
              '${tab.id == tabs.selected?.id ? 'at' : 'go to'} ${tab.id}',
            ),
          ),
      ],
    );
  }
}

Widget _beside(BuildContext context, Widget child) => Row(
  children: [
    const SizedBox(
      width: 200,
      child: GlassPane(right: false, child: _Panel(key: Key('panel'))),
    ),
    Expanded(child: GlassPane(left: false, child: child)),
  ],
);

const _wide = Size(1200, 800);
const _narrow = Size(390, 800);

Future<void> _pump(
  WidgetTester tester, {
  Size size = _wide,
  List<GlassTab>? tabs,
  GlassTabLayout none = const GlassTabLayout.none(),
  Widget Function(BuildContext context, Widget child)? chrome = _beside,
  GlassSearchController? search,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    GlassTestApp(
      home: GlassTabScaffold(
        layout: GlassTabLayoutPolicy.custom(
          (environment, size) =>
              size.width < 668 ? const GlassTabLayout.bottom() : none,
        ),
        chromeBuilder: chrome,
        search: search == null ? null : GlassTabBarSearch(controller: search),
        searchBuilder: search == null
            ? null
            : (context) => const GlassPageScaffold(
                navigationBar: GlassNavigationBar(title: Text('Search')),
                child: SizedBox.expand(),
              ),
        tabs: tabs ?? [_tab('one'), _tab('two')],
      ),
    ),
  );
  await tester.settleMotion();
}

void main() {
  testWidgets("an app's own panel stands in place of the bar and the sidebar", (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byType(GlassTabBar), findsNothing);
    expect(find.byType(GlassTabSidebar), findsNothing);
    expect(
      tester.getRect(find.byKey(const Key('box one'))),
      const Rect.fromLTWH(200, 0, 1000, 800),
    );

    await tester.tap(find.text('go to two'));
    await tester.settleMotion();
    expect(find.text('at two'), findsOneWidget);
    expect(find.text('two 0'), findsOneWidget);
    expect(find.text('one 0'), findsNothing);
  });

  testWidgets('without one the tabs fill the scaffold', (tester) async {
    await _pump(tester, chrome: null);
    expect(
      tester.getRect(find.byKey(const Key('box one'))),
      Offset.zero & _wide,
    );
  });

  testWidgets('a tab keeps its state and its pages from the bar to the panel '
      'and back', (tester) async {
    final controllers = <GlassTabController>{};
    Widget chrome(BuildContext context, Widget child) {
      controllers.add(GlassTabs.of(context).controller);
      return _beside(context, child);
    }

    await _pump(tester, size: _narrow, chrome: chrome);
    expect(find.byType(GlassTabBar), findsOneWidget);
    expect(find.byKey(const Key('panel')), findsNothing);
    await tester.tap(find.text('one 0'));
    GlassTabStack.of(
      _page(tester, 'one').context,
    ).push(const GlassPage<void>(child: _Page('pushed')));
    await tester.settleMotion();
    await tester.tap(find.text('pushed 0'));

    await _pump(tester, chrome: chrome);
    expect(find.byKey(const Key('panel')), findsOneWidget);
    expect(find.text('pushed 1'), findsOneWidget);
    await tester.tap(find.text('go to two'));
    await tester.settleMotion();

    await _pump(tester, size: _narrow, chrome: chrome);
    expect(find.byKey(const Key('panel')), findsNothing);
    await tester.selectGlassTab('one');
    expect(find.text('pushed 1'), findsOneWidget);
    await tester.selectGlassTab('one');
    expect(find.text('one 1'), findsOneWidget);
    expect(controllers, hasLength(1));
  });

  testWidgets('pages clear a bar that floats there, and hide it', (
    tester,
  ) async {
    final tabs = [
      _tab(
        'one',
        page: const GlassPageScaffold(child: _Page('inner')),
      ),
      _tab('two'),
    ];
    await _pump(tester, size: _narrow, tabs: tabs);
    final cleared = _page(tester, 'inner').padding.bottom;
    expect(cleared, greaterThan(60));

    await _pump(
      tester,
      tabs: tabs,
      chrome: (context, child) => GlassFloatingTabBar.custom(
        height: 62,
        metrics: GlassTabBarMetrics.compact,
        bar: const _Panel(key: Key('panel')),
        child: child,
      ),
    );
    expect(_page(tester, 'inner').padding.bottom, cleared);
    expect(find.text('at one').hitTestable(), findsOneWidget);

    GlassTabStack.of(_page(tester, 'inner').context).push(
      const GlassPage<void>(
        child: GlassPageScaffold(hidesTabBar: true, child: _Page('covering')),
      ),
    );
    await tester.settleMotion();
    expect(find.text('at one').hitTestable(), findsNothing);
    expect(_page(tester, 'covering').padding.bottom, 0);
  });

  testWidgets('a page runs on under a panel that lies over it, and pads its '
      'width', (tester) async {
    for (final direction in TextDirection.values) {
      await _pump(
        tester,
        chrome: (context, child) => Directionality(
          textDirection: direction,
          child: Stack(
            children: [
              Positioned.fill(
                child: GlassPane(
                  covered: const EdgeInsetsDirectional.only(start: 200),
                  child: child,
                ),
              ),
              const PositionedDirectional(
                start: 0,
                top: 0,
                bottom: 0,
                width: 200,
                child: GlassPane(child: _Panel()),
              ),
            ],
          ),
        ),
      );
      expect(
        tester.getRect(find.byKey(const Key('box one'))),
        Offset.zero & _wide,
      );
      expect(
        _page(tester, 'one').padding,
        const EdgeInsetsDirectional.only(start: 200).resolve(direction),
      );
    }
  });

  testWidgets('a panel goes by the controller: the keys hide it, and the saved '
      'state keeps its width and groups', (tester) async {
    late GlassTabController controller;
    await _pump(
      tester,
      chrome: (context, child) {
        controller = GlassTabs.of(context).controller;
        return Actions(
          actions: {
            GlassToggleSidebarIntent: CallbackAction<GlassToggleSidebarIntent>(
              onInvoke: (_) =>
                  controller.showsSidebar = !(controller.showsSidebar ?? true),
            ),
          },
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, panel) => Row(
              children: [
                if (controller.showsSidebar ?? true) panel!,
                Expanded(child: child),
              ],
            ),
            child: const SizedBox(width: 200, child: _Panel(key: Key('panel'))),
          ),
        );
      },
    );
    await tester.tap(find.text('one 0'));
    Actions.invoke(
      _page(tester, 'one').context,
      const GlassToggleSidebarIntent(),
    );
    await tester.settleMotion();
    expect(find.byKey(const Key('panel')), findsNothing);
    expect(find.text('one 1'), findsOneWidget);

    controller
      ..sidebarWidth = 240
      ..collapsedGroups = {'albums'};
    expect(controller.layoutState.sidebarWidth, 240);
    expect(controller.layoutState.collapsedGroups, {'albums'});
  });

  testWidgets('a panel takes the safe area of its side', (tester) async {
    tester.view.padding = const FakeViewPadding(left: 44, right: 44);
    await _pump(tester);
    expect(_page(tester, 'one').padding.left, 0);
    expect(_page(tester, 'one').padding.right, 44);
    expect(
      MediaQuery.paddingOf(tester.element(find.byKey(const Key('panel')))).left,
      44,
    );
  });

  testWidgets('the search page has the field in its bar', (tester) async {
    final search = GlassSearchController();
    addTearDown(search.dispose);
    await _pump(tester, search: search);
    search.openView();
    await tester.settleMotion();
    expect(
      find.descendant(
        of: find.byType(GlassNavigationBar),
        matching: find.byType(GlassSearchField),
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('go to two'));
    await tester.settleMotion();
    expect(search.isOpen, isFalse);
    expect(find.text('two 0'), findsOneWidget);
  });

  testWidgets('a list tab stands beside its pages, and a key hides the list', (
    tester,
  ) async {
    await _pump(
      tester,
      none: const GlassTabLayout.none(list: GlassSplitViewMode.beside),
      tabs: [_tab('list', list: true), _tab('two')],
    );
    expect(find.text('nothing'), findsOneWidget);
    expect(find.text('list 0').hitTestable(), findsOneWidget);
    Actions.invoke(
      tester.element(find.text('nothing')),
      const GlassToggleSidebarIntent(),
    );
    await tester.settleMotion();
    expect(find.text('list 0').hitTestable(), findsNothing);
  });
}
