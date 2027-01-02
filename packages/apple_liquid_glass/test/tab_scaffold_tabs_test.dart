import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _albums = GlassTabGroup(id: 'albums', label: Text('Albums'));

GlassTab _tab(
  String id, {
  bool album = false,
  bool enabled = true,
  VoidCallback? onReselected,
}) => GlassTab(
  id: id,
  icon: const SizedBox.square(dimension: 24),
  label: Text(id),
  enabled: enabled,
  group: album ? _albums : null,
  sidebarOnly: album,
  onReselected: onReselected,
  builder: (context) => _Reader('page $id'),
);

final _tabs = [
  _tab('library'),
  _tab('settings'),
  _tab('dunes', album: true),
  _tab('lakes', album: true),
];

// Says what the tabs are where it stands, and counts its builds.
class const _Reader(final String name) extends StatefulWidget {
  @override
  State<_Reader> createState() => _ReaderState();
}

class _ReaderState() extends State<_Reader> {
  late GlassTabs tabs;
  int builds = 0;

  @override
  Widget build(BuildContext context) {
    builds++;
    tabs = GlassTabs.of(context);
    return Text(
      '${widget.name}: ${[for (final tab in tabs.all) tab.id].join(' ')}, '
      'at ${tabs.selected?.id}',
    );
  }
}

Future<void> _pump(
  WidgetTester tester, {
  List<GlassTab>? tabs,
  GlassTabController? controller,
  GlassSearchController? search,
  double width = 1200,
}) async {
  tester.view
    ..physicalSize = Size(width, 800)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    GlassTestApp(
      home: GlassTabScaffold(
        controller: controller,
        search: search == null ? null : GlassTabBarSearch(controller: search),
        searchBuilder: search == null
            ? null
            : (context) => const _Reader('search'),
        sidebarHeader: const _Reader('header'),
        tabs: tabs ?? _tabs,
      ),
    ),
  );
  await tester.settleMotion();
}

_ReaderState _reader(WidgetTester tester, String name) =>
    tester.state<_ReaderState>(
      find.byWidgetPredicate(
        (widget) => widget is _Reader && widget.name == name,
        skipOffstage: false,
      ),
    );

const _all = 'library settings dunes lakes';

void main() {
  for (final width in [390.0, 1200.0]) {
    testWidgets('a page $width wide reads every tab and the selected one', (
      tester,
    ) async {
      await _pump(tester, width: width);
      expect(find.text('page library: $_all, at library'), findsOneWidget);
      final tabs = _reader(tester, 'page library').tabs;
      expect(
        [
          for (final tab in tabs.all)
            if (tab.group?.id == 'albums') tab.id,
        ],
        ['dunes', 'lakes'],
      );

      tabs.select('lakes');
      await tester.settleMotion();
      expect(find.text('page lakes: $_all, at lakes'), findsOneWidget);
      expect(
        find.text('page library: $_all, at lakes', skipOffstage: false),
        findsOneWidget,
      );
    });
  }

  testWidgets('the sidebar and a page pushed on a tab read them too', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.text('header: $_all, at library'), findsOneWidget);
    GlassTabStack.of(
      _reader(tester, 'page library').context,
    ).push(const GlassPage<void>(child: _Reader('pushed')));
    await tester.settleMotion();
    expect(find.text('pushed: $_all, at library'), findsOneWidget);
  });

  testWidgets('a reader builds as the tabs change and another is selected', (
    tester,
  ) async {
    final controller = GlassTabController(initialTab: 'library');
    addTearDown(controller.dispose);
    final tabs = [..._tabs];
    await _pump(tester, controller: controller, tabs: tabs);
    final header = _reader(tester, 'header');
    final builds = header.builds;

    controller
      ..collapsedGroups = {'albums'}
      ..sidebarWidth = 300;
    await tester.settleMotion();
    expect(header.builds, builds, reason: 'the sidebar changed, not the tabs');

    controller.selectedTab = 'settings';
    await tester.settleMotion();
    expect(header.builds, builds + 1);
    expect(find.text('header: $_all, at settings'), findsOneWidget);

    tabs.removeLast();
    await _pump(tester, controller: controller, tabs: tabs);
    expect(
      find.text('header: library settings dunes, at settings'),
      findsOneWidget,
    );
  });

  testWidgets('selecting does what a tap on the row does', (tester) async {
    final controller = GlassTabController();
    addTearDown(controller.dispose);
    var again = 0;
    await _pump(
      tester,
      controller: controller,
      tabs: [
        _tab('library'),
        _tab('settings', onReselected: () => again++),
        _tab('off', enabled: false),
      ],
    );
    final tabs = _reader(tester, 'page library').tabs;
    controller.push('library', const GlassPage(child: SizedBox()));
    await tester.settleMotion();

    tabs.select('library');
    await tester.settleMotion();
    expect(controller.pagesOf('library'), isEmpty);

    tabs
      ..select('off')
      ..select('gone');
    expect(controller.selectedTab, isNull);

    tabs.select('settings');
    expect(controller.selectedTab, 'settings');
    expect(again, 0);
    tabs.select('settings');
    expect(again, 1);
  });

  for (final width in [390.0, 1200.0]) {
    testWidgets('no tab shows over the search $width wide, and selecting one '
        'closes it', (tester) async {
      final search = GlassSearchController();
      addTearDown(search.dispose);
      await _pump(tester, search: search, width: width);
      search.openView();
      await tester.settleMotion();
      expect(find.text('search: $_all, at null'), findsOneWidget);

      _reader(tester, 'search').tabs.select('library');
      await tester.settleMotion();
      expect(search.isOpen, isFalse);
      expect(find.text('page library: $_all, at library'), findsOneWidget);
    });
  }

  testWidgets('the controller is the one the scaffold has', (tester) async {
    await _pump(tester);
    final own = _reader(tester, 'header').tabs.controller;
    own.collapsedGroups = {'albums'};
    await tester.settleMotion();
    expect(find.text('dunes'), findsNothing);

    final controller = GlassTabController();
    addTearDown(controller.dispose);
    await _pump(tester, controller: controller);
    expect(_reader(tester, 'header').tabs.controller, same(controller));
  });

  testWidgets('outside a scaffold there are none', (tester) async {
    await tester.pumpWidget(const GlassTestApp(home: SizedBox(key: Key('a'))));
    final context = tester.element(find.byKey(const Key('a')));
    expect(GlassTabs.maybeOf(context), isNull);
  });
}
