import 'dart:ui' show Tristate;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/duo_column.dart';
import 'support/tab_bar.dart' show dragContentUp;

const _albums = GlassTabGroup(id: 'albums', label: Text('Albums'));

// Two albums stand in the sidebar alone, among the tabs of the bar.
const _names = ['Library', 'Dunes', 'Lakes', 'For You', 'Settings'];
const _only = {'Dunes', 'Lakes'};

GlassTabDestination _destination(String name, {String? prominent}) =>
    GlassTabDestination(
      id: name,
      icon: SizedBox.square(key: Key('glyph $name'), dimension: 24),
      label: Text(name),
      group: _only.contains(name) ? _albums : null,
      sidebarOnly: _only.contains(name),
      prominent: name == prominent,
    );

// A bar that keeps what it asks for, as an app does.
class const _Bar({
  required final int? selected,
  final String? prominent,
  final List<String> names = _names,
  super.key,
}) extends StatefulWidget {
  @override
  State<_Bar> createState() => _BarState();
}

class _BarState() extends State<_Bar> {
  late int? selected = widget.selected;
  final picks = <int>[];

  void select(int? index) => setState(() => selected = index);

  @override
  Widget build(BuildContext context) => GlassTabBar(
    destinations: [
      for (final name in widget.names)
        _destination(name, prominent: widget.prominent),
    ],
    selectedIndex: selected,
    onDestinationSelected: (index) {
      picks.add(index);
      select(index);
    },
  );
}

Future<_BarState> _pumpBar(
  WidgetTester tester,
  _Bar bar, {
  GlassRenderer renderer = const FlatGlassRenderer(),
  TextDirection direction = TextDirection.ltr,
  bool disableAnimations = false,
}) async {
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFFFFFFFF),
      builder: (context, _) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(disableAnimations: disableAnimations),
        child: GlassScope(
          renderer: renderer,
          child: Directionality(
            textDirection: direction,
            child: FocusScope(
              autofocus: true,
              child: Center(child: SizedBox(width: 360, child: bar)),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return tester.state<_BarState>(find.byType(_Bar));
}

double _lens(WidgetTester tester) => tester
    .widgetList<GlassSurface>(find.byType(GlassSurface))
    .where((surface) => surface.role == GlassRole.lens)
    .single
    .frame!
    .value
    .opacity;

// The tabs a screen reader finds, each with whether it is selected.
Map<String, bool> _tabsRead(WidgetTester tester) => {
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    if (node.getSemanticsData() case SemanticsData(
      role: SemanticsRole.tab,
      :final label,
      :final flagsCollection,
    ))
      label: flagsCollection.isSelected == Tristate.isTrue,
};

List<GlassTab> _tabs({Set<String> only = _only}) => [
  for (final name in _names)
    GlassTab(
      id: name,
      icon: SizedBox.square(key: Key('glyph $name'), dimension: 24),
      label: Text(name),
      group: only.contains(name) ? _albums : null,
      sidebarOnly: only.contains(name),
      builder: (_) => _Page(name),
    ),
];

// A page with a state of its own.
class const _Page(final String name) extends StatefulWidget {
  @override
  State<_Page> createState() => _PageState();
}

class _PageState() extends State<_Page> {
  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    child: GlassContentScroll(
      child: ListView(
        children: [
          Text('${widget.name} page'),
          const SizedBox(height: 3000),
        ],
      ),
    ),
  );
}

Widget _app(Widget home) => WidgetsApp(
  color: const Color(0xFFFFFFFF),
  builder: (_, _) => GlassTestScope(child: home),
);

Color _colorOf(WidgetTester tester, Finder glyph) =>
    IconTheme.of(tester.element(glyph)).color!;

void main() {
  group('a tab bar', () {
    testWidgets('leaves out the tabs a sidebar alone shows, lays out as a bar '
        'without them, and tells a tab by its place among the destinations', (
      tester,
    ) async {
      for (final direction in TextDirection.values) {
        final bar = await _pumpBar(
          tester,
          _Bar(key: ValueKey(direction), selected: 3),
          direction: direction,
        );
        expect(_tabsRead(tester), {
          'Library': false,
          'For You': true,
          'Settings': false,
        }, reason: '$direction');
        final size = tester.getSize(find.byType(RawGlassSelector));

        await tester.selectGlassTab('Settings');
        await tester.selectGlassTab('Library');
        expect(bar.picks, [4, 0], reason: '$direction');
        expect(_tabsRead(tester)['Library'], isTrue);

        await _pumpBar(
          tester,
          _Bar(
            key: ValueKey((direction, 'alone')),
            selected: 1,
            names: const ['Library', 'For You', 'Settings'],
          ),
          direction: direction,
        );
        expect(tester.getSize(find.byType(RawGlassSelector)), size);
      }
    });

    for (final (name, renderer) in [
      ('flat', const FlatGlassRenderer()),
      ('liquid', const LiquidGlassRenderer()),
      ('fake', const FakeGlassRenderer()),
    ]) {
      testWidgets('marks no tab while one it leaves out is selected, or none: '
          'the lens fades out over 0.25 s and the next tab has it in its '
          'place, $name glass', (tester) async {
        final bar = await _pumpBar(
          tester,
          const _Bar(selected: 0),
          renderer: renderer,
        );
        expect(_lens(tester), 1);

        bar.select(1);
        await tester.pump();
        await tester.pumpMotionFrames(8);
        expect(_lens(tester), inExclusiveRange(0.2, 0.8));
        await tester.settleMotion();
        expect(_lens(tester), 0);
        expect(_tabsRead(tester).values, everyElement(isFalse));

        bar.select(null);
        await tester.pump();
        expect(_lens(tester), 0);
        expect(_tabsRead(tester).values, everyElement(isFalse));

        await tester.tap(find.glassTab('Settings').first);
        await tester.pump();
        expect(bar.picks, [4]);
        final selector = tester.getRect(find.byType(RawGlassSelector));
        expect(
          tester
              .widgetList<GlassSurface>(find.byType(GlassSurface))
              .singleWhere((surface) => surface.role == GlassRole.lens)
              .frame!
              .value
              .rect!
              .center
              .dx,
          greaterThan(selector.width * 2 / 3),
          reason: 'the lens does not travel from the tab it showed last',
        );
        await tester.settleMotion();
        expect(_lens(tester), 1);
      });
    }

    testWidgets('that starts with none marked shows no lens from its first '
        'frame, and the keys enter it at its first tab', (tester) async {
      for (final selected in [null, 2]) {
        final bar = await _pumpBar(
          tester,
          _Bar(key: ValueKey(selected), selected: selected),
        );
        expect(_lens(tester), 0, reason: '$selected');

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.settleMotion();
        expect(bar.picks, [3], reason: '$selected');
        expect(_lens(tester), 1);
      }
    });

    testWidgets('the lens goes and comes under Reduce Motion too', (
      tester,
    ) async {
      final bar = await _pumpBar(
        tester,
        const _Bar(selected: 0),
        disableAnimations: true,
      );
      bar.select(1);
      await tester.settleMotion();
      expect(_lens(tester), 0);
      bar.select(3);
      await tester.settleMotion();
      expect(_lens(tester), 1);
    });

    testWidgets('keeps the places of a prominent tab and of the tabs after it '
        'beside those it leaves out', (tester) async {
      final bar = await _pumpBar(
        tester,
        const _Bar(selected: 4, prominent: 'For You'),
      );
      expect(_tabsRead(tester), {'Library': false, 'Settings': true});

      await tester.tap(find.byType(RawGlassButton));
      await tester.settleMotion();
      await tester.tap(find.glassTab('Settings').first);
      await tester.settleMotion();
      expect(bar.picks, [3, 4]);
    });

    testWidgets('a tab that goes from the bar into the sidebar alone keeps '
        'the lens on its tab', (tester) async {
      var only = const <String>{};
      late StateSetter set;
      await tester.pumpWidget(
        _app(
          Center(
            child: SizedBox(
              width: 360,
              child: StatefulBuilder(
                builder: (context, setState) {
                  set = setState;
                  return GlassTabBar(
                    destinations: [
                      for (final name in const ['One', 'Two', 'Three'])
                        GlassTabDestination(
                          id: name,
                          icon: const SizedBox.square(dimension: 24),
                          label: Text(name),
                          sidebarOnly: only.contains(name),
                        ),
                    ],
                    selectedIndex: 2,
                    onDestinationSelected: (_) {},
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      set(
        () =>
            withSpring(const Spring.response(0.3), () => only = const {'One'}),
      );
      await tester.settleMotion();
      expect(_tabsRead(tester), {'Two': false, 'Three': true});
      expect(_lens(tester), 1);
    });
  });

  test('a tab is not prominent and in the sidebar alone', () {
    expect(
      () => GlassTabDestination(
        icon: const SizedBox(),
        label: const Text('Add'),
        prominent: true,
        sidebarOnly: _only.isNotEmpty,
      ),
      throwsAssertionError,
    );
  });

  group('a tab scaffold', () {
    testWidgets('shows such a tab as a row of its sidebar, and keeps its page '
        'with no tab marked as the window gets too narrow for one', (
      tester,
    ) async {
      final controller = GlassTabController(initialTab: 'Library');
      addTearDown(controller.dispose);
      GlassTestWindows.iPadPro11.apply(tester);
      final app = _app(
        GlassTabScaffold(
          controller: controller,
          layout: const GlassTabLayoutPolicy.desktop(),
          tabs: _tabs(),
        ),
      );
      await tester.pumpWidget(app);
      await tester.settleMotion();
      expect(find.byType(GlassTabSidebar), findsOneWidget);
      await tester.selectGlassTab('Lakes');
      expect(controller.selectedTab, 'Lakes');
      final page = tester.state(find.byType(_Page));

      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(app);
      await tester.settleMotion();
      expect(find.byType(GlassTabBar), findsOneWidget);
      expect(controller.selectedTab, 'Lakes');
      expect(tester.state(find.byType(_Page)), same(page));
      expect(_tabsRead(tester), {
        'Library': false,
        'For You': false,
        'Settings': false,
      });
      expect(_lens(tester), 0);

      await tester.selectGlassTab('For You');
      expect(controller.selectedTab, 'For You');
      expect(find.text('For You page'), findsOneWidget);
      controller.selectedTab = 'Dunes';
      await tester.settleMotion();
      expect(find.text('Dunes page'), findsOneWidget);

      GlassTestWindows.iPadPro11.apply(tester);
      await tester.pumpWidget(app);
      await tester.settleMotion();
      final row = tester
          .widgetList<GlassTabSidebarRow>(find.byType(GlassTabSidebarRow))
          .singleWhere((row) => row.details.isSelected);
      expect(row.details.destination.id, 'Dunes');
    });

    testWidgets("a minimized bar's circle keeps the tab marked before, "
        'untinted, and a tap on it selects that tab', (tester) async {
      final controller = GlassTabController(initialTab: 'For You');
      addTearDown(controller.dispose);
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        _app(
          GlassTabScaffold(
            controller: controller,
            minimizeBehavior: GlassTabBarMinimizeBehavior.onScrollDown,
            tabs: _tabs(),
          ),
        ),
      );
      await tester.pump();
      controller.selectedTab = 'Dunes';
      await tester.settleMotion();
      await dragContentUp(tester, 200);
      expect(_tabsRead(tester), {'For You': false});
      expect(
        {
          for (final glyph
              in find
                  .descendant(
                    of: find.byType(RawGlassSelector),
                    matching: find.byKey(const Key('glyph For You')),
                  )
                  .evaluate())
            IconTheme.of(glyph).color,
        },
        {
          _colorOf(
            tester,
            find
                .descendant(
                  of: find.byType(RawGlassSelector),
                  matching: find.byKey(const Key('glyph Settings')),
                )
                .first,
          ),
        },
        reason: 'no copy of the glyph has the tint',
      );

      await tester.tapAt(const Offset(52, 822));
      await tester.settleMotion();
      expect(controller.selectedTab, 'For You');
      expect(_lens(tester), 1);
    });

    testWidgets('its search closes onto the tab its circle shows, or by '
        'itself onto the tab it was opened over', (tester) async {
      final controller = GlassTabController(initialTab: 'For You');
      final search = GlassSearchController();
      addTearDown(controller.dispose);
      addTearDown(search.dispose);
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        _app(
          GlassTabScaffold(
            controller: controller,
            search: GlassTabBarSearch(controller: search),
            searchBuilder: (_) => const GlassPageScaffold(child: SizedBox()),
            tabs: _tabs(),
          ),
        ),
      );
      await tester.pump();
      controller.selectedTab = 'Dunes';
      await tester.settleMotion();

      search.openView();
      await tester.settleMotion();
      search.closeView();
      await tester.settleMotion();
      expect(controller.selectedTab, 'Dunes');
      expect(_lens(tester), 0);

      search.openView();
      await tester.settleMotion();
      await tester.selectGlassTab('For You');
      expect(search.isOpen, isFalse);
      expect(controller.selectedTab, 'For You');
      expect(_lens(tester), 1);
    });

    testWidgets("leaves it out of iPhone Duo's column, which marks no tab "
        'while it is selected', (tester) async {
      final controller = GlassTabController(initialTab: 'Library');
      addTearDown(controller.dispose);
      duoCover.window.apply(tester);
      await tester.pumpWidget(
        duoApp(
          GlassTabScaffold(controller: controller, tabs: _tabs()),
          duoCover,
        ),
      );
      await tester.settleMotion();
      expect(_tabsRead(tester), {
        'Library': true,
        'For You': false,
        'Settings': false,
      });
      expect(
        tester.getSize(find.byType(RawGlassSelector)).height,
        3 * 50 + 12,
      );
      controller.selectedTab = 'Lakes';
      await tester.settleMotion();
      expect(_tabsRead(tester).values, everyElement(isFalse));
      expect(find.text('Lakes page'), findsOneWidget);
      await tester.selectGlassTab('Settings');
      expect(controller.selectedTab, 'Settings');
    });

    testWidgets('a tab number counts it', (tester) async {
      final controller = GlassTabController(initialTab: 'Library');
      addTearDown(controller.dispose);
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        _app(GlassTabScaffold(controller: controller, tabs: _tabs())),
      );
      await tester.pump();
      Actions.invoke(
        tester.element(find.byType(_Page)),
        const GlassSelectTabIntent.at(1),
      );
      await tester.settleMotion();
      expect(controller.selectedTab, 'Dunes');
    });
  });

  testWidgets("an app's own shell shows more tabs in its sidebar than in its "
      'bar, each widget with a list and a selection of its own', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const _Shell()));
    Future<void> resize(GlassTestWindow window) async {
      window.apply(tester);
      await tester.pumpWidget(_app(const _Shell()));
      await tester.settleMotion();
    }

    await resize(GlassTestWindows.iPadPro11);
    await tester.selectGlassTab('Lakes');
    expect(find.text('Lakes page'), findsOneWidget);

    await resize(GlassTestWindows.iPhone);
    expect(find.text('Lakes page'), findsOneWidget);
    expect(_tabsRead(tester), {'Library': false, 'Settings': false});
    expect(_lens(tester), 0);

    await tester.selectGlassTab('Settings');
    expect(find.text('Settings page'), findsOneWidget);
    expect(_lens(tester), 1);

    await resize(GlassTestWindows.iPadPro11);
    expect(
      tester
          .widget<GlassTabSidebar>(find.byType(GlassTabSidebar))
          .selectedIndex,
      3,
    );
  });
}

// A shell of the package's blocks, which asks neither of them about the other.
class const _Shell() extends StatefulWidget {
  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState() extends State<_Shell> {
  static const _inBar = ['Library', 'Settings'];
  static const _inSidebar = ['Library', 'Dunes', 'Lakes', 'Settings'];

  String _shown = 'Library';

  List<GlassTabDestination> _of(List<String> names) => [
    for (final name in names)
      GlassTabDestination(
        id: name,
        icon: const SizedBox.square(dimension: 24),
        label: Text(name),
      ),
  ];

  @override
  Widget build(BuildContext context) {
    final page = Text('$_shown page');
    final at = _inBar.indexOf(_shown);
    return MediaQuery.sizeOf(context).width < 700
        ? GlassFloatingTabBar(
            tabBar: GlassTabBar(
              destinations: _of(_inBar),
              selectedIndex: at < 0 ? null : at,
              onDestinationSelected: (index) =>
                  setState(() => _shown = _inBar[index]),
            ),
            child: page,
          )
        : Row(
            children: [
              SizedBox(
                width: 280,
                child: GlassTabSidebar(
                  destinations: _of(_inSidebar),
                  selectedIndex: _inSidebar.indexOf(_shown),
                  onDestinationSelected: (index) =>
                      setState(() => _shown = _inSidebar[index]),
                ),
              ),
              Expanded(child: page),
            ],
          );
  }
}
