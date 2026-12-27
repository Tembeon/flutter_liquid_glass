// The order in which a screen reader reads the shells with everything they
// can hold, right to left as left to right, and in which Tab goes through
// the columns of a split view.

import 'dart:ui' show Tristate;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/duo_column.dart';

// A locale gives its direction to the layout and to semantics.
class const _Direction(final TextDirection direction)
    extends LocalizationsDelegate<WidgetsLocalizations> {
  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<WidgetsLocalizations> load(Locale locale) =>
      SynchronousFuture(_Localizations(direction));

  @override
  bool shouldReload(_Direction old) => direction != old.direction;
}

class const _Localizations(@override final TextDirection textDirection)
    extends DefaultWidgetsLocalizations;

const _icon = SizedBox.square(dimension: 24);

GlassButton _button(String label) =>
    GlassButton(onPressed: () {}, child: Text(label));

GlassBarItem _item(String label) =>
    GlassBarItem(label: Text(label), onPressed: () {});

// Without [trailing] the bar has room for its title in a narrow column.
Widget _page({String at = '', bool trailing = true}) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(
    title: Text('Title$at'),
    leading: [_item('Edit$at')],
    trailing: [if (trailing) _item('Add$at')],
  ),
  toolbar: GlassToolbar(items: [_item('Reply$at')]),
  child: ListView(
    children: [
      GlassListSection(
        header: Text('Head$at'),
        footer: Text('Foot$at'),
        children: [
          for (final row in ['One', 'Two'])
            GlassListRow(title: Text('$row$at'), onPressed: () {}),
        ],
      ),
    ],
  ),
);

List<String> _pageOrder([String at = '']) => [
  for (final label in [
    'Edit',
    'Title',
    'Add',
    'Head',
    'One',
    'Two',
    'Foot',
    'Reply',
  ])
    '$label$at',
];

Widget _tabs(GlassSearchController? search) => GlassTabScaffold(
  search: search == null ? null : GlassTabBarSearch(controller: search),
  searchBuilder: search == null ? null : (_) => const SizedBox(),
  sidebarHeader: _button('Library'),
  sidebarFooter: _button('Account'),
  bottomAccessory: _button('Playing'),
  tabs: [
    for (final name in ['A', 'B'])
      GlassTab(
        id: name,
        icon: _icon,
        label: Text('Tab $name'),
        builder: (_) => _page(),
      ),
  ],
);

void main() {
  final search = GlassSearchController();
  tearDownAll(search.dispose);
  final split = GlassSplitView(
    primary: _page(at: ' 1', trailing: false),
    secondary: _page(at: ' 2'),
  );
  final arrangement = GlassArrangement(
    layout: const GlassArrangementLayout.split(
      axes: {Axis.horizontal, Axis.vertical},
    ),
    primary: _page(at: ' 1'),
    secondary: _page(at: ' 2'),
  );
  final shells = <String, (GlassTestWindow, Widget, List<String>)>{
    'a page': (GlassTestWindows.iPhone, _page(), _pageOrder()),
    'a tab bar': (
      GlassTestWindows.iPhone,
      _tabs(search),
      [..._pageOrder(), 'Playing', 'Tab A', 'Tab B', 'Search'],
    ),
    'a tab sidebar': (
      GlassTestWindows.iPadFull,
      _tabs(null),
      [
        'Hide Sidebar',
        'Library',
        'Tab A',
        'Tab B',
        'Account',
        'Column divider',
        ..._pageOrder(),
        'Playing',
      ],
    ),
    'a split view': (
      GlassTestWindows.iPadFull,
      split,
      [
        'Edit 1',
        'Title 1',
        'Hide Sidebar',
        'Head 1',
        'One 1',
        'Two 1',
        'Foot 1',
        'Reply 1',
        'Column divider',
        ..._pageOrder(' 2'),
      ],
    ),
    for (final (name, window) in [
      ('side by side', GlassTestWindows.iPadFull),
      ('stacked', GlassTestWindows.iPhone),
    ])
      'an arrangement $name': (
        window,
        arrangement,
        [..._pageOrder(' 1'), ..._pageOrder(' 2')],
      ),
    'a row of two panes, a stack of pages in each,': (
      GlassTestWindows.iPadFull,
      Row(
        children: [
          for (final at in [' 1', ' 2'])
            Expanded(
              child: GlassPane(
                child: Navigator(
                  onGenerateRoute: (_) =>
                      GlassPageRoute<void>(builder: (_) => _page(at: at)),
                ),
              ),
            ),
        ],
      ),
      [..._pageOrder(' 1'), ..._pageOrder(' 2')],
    ),
  };

  Future<void> pump(
    WidgetTester tester,
    GlassTestWindow window,
    TextDirection direction,
    Widget home, {
    bool byLocale = true,
  }) async {
    window.apply(tester);
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        localizationsDelegates: [if (byLocale) _Direction(direction)],
        pageRouteBuilder: <T>(settings, builder) =>
            GlassPageRoute<T>(builder: builder, settings: settings),
        builder: (context, page) => GlassTestScope(
          child: Directionality(textDirection: direction, child: page!),
        ),
        home: home,
      ),
    );
    await tester.settleMotion();
  }

  List<String> read(WidgetTester tester) => [
    for (final node in tester.semantics.simulatedAccessibilityTraversal())
      if (node.getSemanticsData().label case final label when label.isNotEmpty)
        label,
  ];

  for (final (direction, byLocale) in const [
    (TextDirection.ltr, true),
    (TextDirection.rtl, true),
    (TextDirection.rtl, false),
  ]) {
    final by = byLocale ? "the locale's" : "the app's own";
    for (final MapEntry(key: name, value: (window, home, order))
        in shells.entries) {
      testWidgets('$name reads in its order, ${direction.name}, $by', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        await pump(tester, window, direction, home, byLocale: byLocale);
        expect(read(tester), order);
        semantics.dispose();
      });
    }

    testWidgets('a sheet reads its handle and then its page in order, '
        '${direction.name}, $by', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(
        tester,
        GlassTestWindows.iPhone,
        direction,
        Builder(
          builder: (context) => GlassButton(
            onPressed: () => showGlassSheet<void>(
              context: context,
              detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
              builder: (_) => _page(),
            ),
            child: const Text('Open'),
          ),
        ),
        byLocale: byLocale,
      );
      await tester.tap(find.text('Open'));
      await tester.settleMotion();
      expect(read(tester), ['Sheet grabber', ..._pageOrder(), 'Dismiss sheet']);
      semantics.dispose();
    });

    for (final (name, home, second) in [
      // The divider between them, and then the second one's own.
      ('column of a split view', split, 1 + 5),
      ('child of an arrangement', arrangement, 5),
    ]) {
      testWidgets('Tab goes through one $name, then through the '
          'other, ${direction.name}, $by', (tester) async {
        await pump(
          tester,
          GlassTestWindows.iPadFull,
          direction,
          home,
          byLocale: byLocale,
        );
        // The column of each stop, 1 or 2.
        final middle = tester.getRect(find.text('Head 2'));
        final columns = <int>[];
        final seen = <FocusNode>{};
        for (var i = 0; i < 30; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          final node = FocusManager.instance.primaryFocus!;
          if (!seen.add(node)) break;
          final x = node.rect.center.dx;
          final inSecond = direction == TextDirection.ltr
              ? x > middle.left - 40
              : x < middle.right + 40;
          columns.add(inSecond ? 2 : 1);
        }
        expect(columns.where((column) => column == 1), hasLength(5));
        expect(columns.where((column) => column == 2), hasLength(second));
        expect(columns, [...columns]..sort());
      });
    }
  }

  Widget rows(String at) => GlassPageScaffold(
    navigationBar: GlassNavigationBar(
      title: Text('Title$at'),
      trailing: [
        _item('Save$at'),
        GlassBarItem(
          icon: _icon,
          semanticLabel: 'Share$at',
          onPressed: () {},
        ),
      ],
    ),
    toolbar: GlassToolbar(
      items: [
        GlassBarItem(icon: _icon, semanticLabel: 'Flag$at', onPressed: () {}),
      ],
    ),
    child: ListView(
      children: [
        for (final row in ['AB', 'CD'])
          Row(
            children: [
              for (final button in row.split(''))
                Expanded(child: _button('$button$at')),
            ],
          ),
      ],
    ),
  );
  List<String> rowsOrder([String at = '']) => [
    for (final label in ['Title', 'Save', 'A', 'B', 'C', 'D', 'Share', 'Flag'])
      '$label$at',
  ];

  // The column is as high as the page, so a page read by place went down its
  // own columns: C before B. The secondary column of a split view has it, and
  // the children of an arrangement one over the other a part of it each.
  for (final (name, pose, home, order) in [
    (
      'a page beside the column of an iPhone Duo',
      duoCover,
      rows(''),
      rowsOrder(),
    ),
    (
      'a page beside the column of an iPhone Duo on the left',
      duoCoverCameraLeft,
      rows(''),
      rowsOrder(),
    ),
    (
      'a split view with the column of an iPhone Duo',
      duoInner,
      GlassSplitView(primary: rows(' 1'), secondary: rows(' 2')),
      [
        // The primary keeps its items in its row, which has no room for the
        // title.
        'Save 1',
        'Share 1',
        'Hide Sidebar',
        'A 1',
        'B 1',
        'C 1',
        'D 1',
        'Flag 1',
        'Column divider',
        ...rowsOrder(' 2'),
      ],
    ),
    (
      'an arrangement stacked beside the column of an iPhone Duo',
      duoCover,
      GlassArrangement(
        layout: const GlassArrangementLayout.split(axes: {Axis.vertical}),
        primary: rows(' 1'),
        secondary: rows(' 2'),
      ),
      [...rowsOrder(' 1'), ...rowsOrder(' 2')],
    ),
  ]) {
    for (final direction in TextDirection.values) {
      testWidgets('$name goes by its rows, and then to the column, '
          '${direction.name}', (tester) async {
        final semantics = tester.ensureSemantics();
        pose.window.apply(tester);
        await tester.pumpWidget(duoApp(home, pose, direction: direction));
        await tester.settleMotion();
        expect(read(tester), order);
        final stops = [
          for (final label in order)
            if (!label.startsWith('Title')) label,
        ];
        final tabbed = <String>[];
        for (var i = 0; i < stops.length; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          tabbed.addAll([
            for (final node
                in tester.semantics.simulatedAccessibilityTraversal())
              if (node.getSemanticsData() case final data
                  when data.flagsCollection.isFocused == Tristate.isTrue)
                data.label,
          ]);
        }
        expect(tabbed, stops);
        semantics.dispose();
      });
    }
  }
}
