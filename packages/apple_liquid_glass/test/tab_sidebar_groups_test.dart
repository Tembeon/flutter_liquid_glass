import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/item_mask.dart';

const _library = GlassTabGroup(id: 'library', label: Text('Library'));
const _mail = GlassTabGroup(id: 'mail', label: Text('Mail'));

GlassTabDestination _tab(
  String title, {
  GlassTabGroup? group,
  bool atEnd = false,
  bool enabled = true,
}) => GlassTabDestination(
  icon: SizedBox.square(key: ValueKey('glyph $title'), dimension: 24),
  label: Text(title),
  id: title,
  group: group,
  atSidebarEnd: atEnd,
  enabled: enabled,
);

final _tabs = [
  _tab('Home'),
  _tab('Books', group: _library),
  _tab('Inbox', group: _mail),
  _tab('Songs', group: _library),
  _tab('Search'),
  _tab('Account', atEnd: true),
];

// A sidebar that keeps what it asks for, as an app does.
class const _Host({
  required final List<GlassTabDestination> tabs,
  final Set<String> collapsed = const {},
  final int selected = 0,
  final double width = 280,
  final double height = 600,
  final TextDirection direction = TextDirection.ltr,
  final TextScaler textScaler = TextScaler.noScaling,
  final GlassTabSidebarRowBuilder? rowBuilder,
  final GlassTabSidebarStyle? style,
  final GlassTabBarAction? action,
  final Widget? header,
  final Widget? footer,
  final bool collapses = true,
  super.key,
}) extends StatefulWidget {
  @override
  State<_Host> createState() => _HostState();
}

class _HostState() extends State<_Host> {
  late Set<String> collapsed = widget.collapsed;
  late int selected = widget.selected;
  final selections = <int>[];

  void collapse(Set<String> groups) => setState(() => collapsed = groups);

  @override
  Widget build(BuildContext context) => GlassTestScope(
    child: MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: widget.textScaler),
      child: Directionality(
        textDirection: widget.direction,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: widget.width,
            height: widget.height,
            child: GlassTabSidebar(
              destinations: widget.tabs,
              selectedIndex: selected,
              onDestinationSelected: (index) => setState(() {
                selections.add(index);
                selected = index;
              }),
              collapsedGroups: collapsed,
              onCollapsedGroupsChanged: widget.collapses ? collapse : null,
              header: widget.header,
              footer: widget.footer,
              action: widget.action,
              rowBuilder: widget.rowBuilder,
              style: widget.style,
            ),
          ),
        ),
      ),
    ),
  );
}

Future<_HostState> _pump(WidgetTester tester, _Host host) async {
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFFFFFFFF),
      builder: (_, _) => FocusScope(autofocus: true, child: host),
    ),
  );
  await tester.pump();
  return tester.state<_HostState>(find.byType(_Host));
}

Rect _row(WidgetTester tester, String title) => tester.getRect(
  find.ancestor(
    of: find.text(title),
    matching: find.byType(GlassTabSidebarRow),
  ),
);

double _top(WidgetTester tester, String title) => _row(tester, title).top;

List<String> _titles(WidgetTester tester) {
  final titles = [
    for (final text in tester.widgetList<Text>(
      find.descendant(
        of: find.byType(GlassTabSidebarRow),
        matching: find.byType(Text),
      ),
    ))
      text.data!,
  ];
  return titles..sort((a, b) => _top(tester, a).compareTo(_top(tester, b)));
}

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pump();
}

List<String> _read(WidgetTester tester) => [
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    node.label,
];

void main() {
  testWidgets('groups stand under the tabs without one, each as a header over '
      'its rows, and the end tab at the end', (tester) async {
    await _pump(tester, _Host(tabs: _tabs));
    expect(_titles(tester), [
      'Home',
      'Search',
      'Library',
      'Books',
      'Songs',
      'Mail',
      'Inbox',
      'Account',
    ]);
    final search = _row(tester, 'Search');
    final library = _row(tester, 'Library');
    expect(library, search.translate(0, 44 + 10));
    expect(_row(tester, 'Books'), library.translate(0, 44));
    expect(_row(tester, 'Songs'), library.translate(0, 88));
    expect(_row(tester, 'Mail'), library.translate(0, 132 + 10));
    expect(tester.getRect(find.text('Library')).left, library.left + 16);
    final title = tester.widget<RichText>(
      find.descendant(
        of: find.text('Library'),
        matching: find.byType(RichText),
      ),
    );
    expect(title.text.style?.fontWeight, FontWeight.w500);
    expect(title.text.style?.fontSize, 17);
  });

  testWidgets('a group at the end follows its first tab there, and is first '
      'on its side without a gap', (tester) async {
    await _pump(
      tester,
      _Host(
        tabs: [
          _tab('Home'),
          _tab('Trash', group: _mail, atEnd: true),
          _tab('Spam', group: _mail),
        ],
        footer: const SizedBox(height: 30, child: Text('Footer')),
      ),
    );
    expect(_titles(tester), ['Home', 'Mail', 'Trash', 'Spam']);
    final footer = tester.getRect(find.text('Footer'));
    expect(_row(tester, 'Spam').bottom, footer.top);
    expect(_row(tester, 'Home').bottom, lessThan(_top(tester, 'Mail') - 100));
  });

  testWidgets("the first group of a sidebar without other tabs stands where "
      'their first row would', (tester) async {
    await _pump(tester, _Host(tabs: [_tab('Home')]));
    final first = _row(tester, 'Home');
    await _pump(tester, _Host(tabs: [_tab('Books', group: _library)]));
    expect(_row(tester, 'Library'), first);
  });

  testWidgets('the action stands after the tabs without a group, above the '
      'groups', (tester) async {
    await _pump(
      tester,
      _Host(
        tabs: _tabs,
        action: GlassTabBarAction(
          icon: const SizedBox.square(dimension: 24),
          semanticLabel: 'Compose',
          onPressed: () {},
        ),
      ),
    );
    expect(_titles(tester).take(4), ['Home', 'Search', 'Compose', 'Library']);
  });

  testWidgets('a tap on a header slides its rows under it on a spring, the '
      'rows below follow, and another brings them back', (tester) async {
    final host = await _pump(tester, _Host(tabs: _tabs));
    final mail = _top(tester, 'Mail');
    final header = _row(tester, 'Library');
    await tester.tap(find.text('Library'));
    await tester.pump();
    expect(host.collapsed, {'library'});
    expect(host.selections, isEmpty);
    var last = mail;
    var moved = 0;
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      final now = _top(tester, 'Mail');
      expect(now, lessThanOrEqualTo(last + 0.01), reason: 'frame $i');
      expect(last - now, lessThan(20), reason: 'frame $i');
      if (now != last) moved++;
      last = now;
      expect(_row(tester, 'Library'), header);
    }
    expect(moved, greaterThan(8));
    await tester.settleMotion();
    expect(_top(tester, 'Mail'), mail - 88);
    expect(find.text('Books'), findsNothing);
    expect(tester.binding.hasScheduledFrame, isFalse);

    await tester.tap(find.text('Library'));
    await tester.pump();
    expect(host.collapsed, isEmpty);
    await tester.pump(const Duration(milliseconds: 32));
    expect(_top(tester, 'Mail'), inExclusiveRange(mail - 88, mail));
    await tester.settleMotion();
    expect(_top(tester, 'Mail'), mail);
    expect(_top(tester, 'Songs'), header.top + 88);
  });

  testWidgets('a header tapped again on the way turns the rows around where '
      'they are', (tester) async {
    await _pump(tester, _Host(tabs: _tabs));
    final mail = _top(tester, 'Mail');
    await tester.tap(find.text('Library'));
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final before = _top(tester, 'Mail');
    expect(before, inExclusiveRange(mail - 88, mail));
    await tester.tap(find.text('Library'));
    await tester.pump();
    expect(_top(tester, 'Mail'), moreOrLessEquals(before, epsilon: 8));
    await tester.settleMotion();
    expect(_top(tester, 'Mail'), mail);
    expect(find.text('Books'), findsOneWidget);
  });

  testWidgets('the rows of groups that collapse or open together stay under '
      'their own headers on the way', (tester) async {
    final host = await _pump(tester, _Host(tabs: _tabs));
    final seen = <String>{};
    for (final (collapsed, step) in [
      ({'library', 'mail'}, 'both hide'),
      (<String>{}, 'both show'),
      ({'library'}, 'one hides'),
      ({'mail'}, 'they change places'),
    ]) {
      host.collapse(collapsed);
      await tester.pump();
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        if (find.text('Inbox').evaluate().isEmpty) continue;
        final header = _row(tester, 'Mail');
        final mask = itemMaskOf(tester, find.text('Inbox'));
        if (mask == null) continue;
        seen.add(step);
        expect(
          mask.top,
          moreOrLessEquals(header.bottom, epsilon: 0.01),
          reason: '$step, frame $i',
        );
      }
      await tester.settleMotion();
    }
    expect(seen, {'both hide', 'both show', 'they change places'});
  });

  testWidgets('a tab that goes or comes among the others fades in its place, '
      'over no other', (tester) async {
    double there(String title) =>
        itemOpacityOf(tester.renderObject(find.text(title)));

    final less = [
      for (final tab in _tabs)
        if (tab.id != 'Songs') tab,
    ];
    await _pump(tester, _Host(tabs: _tabs));
    final songs = _top(tester, 'Songs');
    for (final (tabs, goes) in [(less, true), (_tabs, false)]) {
      withSpring(Spring.smooth, () {});
      await _pump(tester, _Host(tabs: tabs));
      var last = goes ? 1.0 : 0.0;
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(_top(tester, 'Songs'), moreOrLessEquals(songs));
        final now = there('Songs');
        expect(now, goes ? lessThan(last) : greaterThan(last));
        expect(there('Inbox'), 1);
        last = now;
      }
      await tester.settleMotion();
      expect(find.text('Songs'), goes ? findsNothing : findsOneWidget);
    }
  });

  testWidgets('rows take a tap where they come to stand while they slide', (
    tester,
  ) async {
    final host = await _pump(tester, _Host(tabs: _tabs));
    final inbox = _row(tester, 'Inbox').center;
    await tester.tap(find.text('Library'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    await tester.tapAt(inbox.translate(0, -88));
    await tester.pump();
    expect(host.selections, [2]);
    await tester.settleMotion();
  });

  testWidgets('scrolled to its end, the sidebar goes along with it as the rows '
      'of its last group hide', (tester) async {
    final host = await _pump(tester, _Host(tabs: _tabs, height: 240));
    await tester.drag(find.text('Home'), const Offset(0, -600));
    await tester.settleMotion();
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    expect(position.pixels, position.maxScrollExtent);
    final start = position.pixels;
    host.collapse({'library'});
    await tester.pump();
    var (last, moved) = (start, 0);
    while (tester.binding.hasScheduledFrame) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(last - position.pixels, inInclusiveRange(0, 20));
      if (position.pixels != last) moved++;
      last = position.pixels;
    }
    expect(moved, greaterThan(8));
    expect(last, moreOrLessEquals(start - 88));
    expect(last, position.maxScrollExtent);
  });

  testWidgets('a set an app gives moves the rows as a tap does, and at once '
      'without animation', (tester) async {
    final host = await _pump(tester, _Host(tabs: _tabs));
    final mail = _top(tester, 'Mail');
    host.collapse({'library'});
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));
    expect(_top(tester, 'Mail'), inExclusiveRange(mail - 88, mail));
    await tester.settleMotion();
    expect(_top(tester, 'Mail'), mail - 88);
    withoutAnimation(() => host.collapse({}));
    await tester.pump();
    expect(_top(tester, 'Mail'), mail);
  });

  testWidgets('a group that does not collapse has a heading alone, and shows '
      'its rows whatever the set says', (tester) async {
    final semantics = tester.ensureSemantics();
    const fixed = GlassTabGroup(
      id: 'fixed',
      label: Text('Fixed'),
      collapsible: false,
    );
    final host = await _pump(
      tester,
      _Host(
        tabs: [
          _tab('Home'),
          _tab('Books', group: fixed),
        ],
        collapsed: const {'fixed'},
      ),
    );
    expect(_titles(tester), ['Home', 'Fixed', 'Books']);
    expect(_row(tester, 'Fixed').height, 44);
    await tester.tap(find.text('Fixed'), warnIfMissed: false);
    await tester.pump();
    expect(host.collapsed, {'fixed'});
    expect(host.selections, isEmpty);
    expect(
      tester.getSemantics(find.text('Fixed')),
      isSemantics(label: 'Fixed', isHeader: true, isButton: false),
    );
    expect(_read(tester), ['Home', 'Fixed', 'Books']);
    semantics.dispose();
  });

  testWidgets('without a callback a header is disabled', (tester) async {
    final semantics = tester.ensureSemantics();
    final host = await _pump(tester, _Host(tabs: _tabs, collapses: false));
    await tester.tap(find.text('Library'), warnIfMissed: false);
    await tester.settleMotion();
    expect(host.collapsed, isEmpty);
    expect(find.text('Books'), findsOneWidget);
    expect(
      tester.semantics.find(find.bySemanticsLabel('Library')),
      isSemantics(hasEnabledState: true, isEnabled: false),
    );
    semantics.dispose();
  });

  testWidgets('a screen reader reads a header as a heading that expands, over '
      'its rows, and hides and shows them', (tester) async {
    final semantics = tester.ensureSemantics();
    for (final direction in TextDirection.values) {
      final host = await _pump(
        tester,
        _Host(
          key: ValueKey(direction),
          tabs: _tabs,
          direction: direction,
        ),
      );
      expect(_read(tester), [
        'Home',
        'Search',
        'Library',
        'Books',
        'Songs',
        'Mail',
        'Inbox',
        'Account',
      ]);
      Matcher header({required bool expanded}) => isSemantics(
        label: 'Library',
        isHeader: true,
        isButton: true,
        hasExpandedState: true,
        isExpanded: expanded,
        hasTapAction: true,
      );
      final node = tester.semantics.find(find.bySemanticsLabel('Library'));
      expect(node, header(expanded: true));
      tester.semantics.performAction(
        find.semantics.byLabel('Library'),
        SemanticsAction.tap,
      );
      await tester.settleMotion();
      expect(host.collapsed, {'library'});
      expect(
        tester.semantics.find(find.bySemanticsLabel('Library')),
        header(expanded: false),
      );
      expect(_read(tester), [
        'Home',
        'Search',
        'Library',
        'Mail',
        'Inbox',
        'Account',
      ]);
    }
    semantics.dispose();
  });

  testWidgets('the arrows go over a header without a choice, and Space, Enter '
      'and the arrows across hide and show its rows', (tester) async {
    for (final (direction, opens, closes) in [
      (
        TextDirection.ltr,
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowLeft,
      ),
      (
        TextDirection.rtl,
        LogicalKeyboardKey.arrowLeft,
        LogicalKeyboardKey.arrowRight,
      ),
    ]) {
      final host = await _pump(
        tester,
        _Host(key: ValueKey(direction), tabs: _tabs, direction: direction),
      );
      await _press(tester, LogicalKeyboardKey.tab);
      await _press(tester, LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(host.selections, [4]);
      await _press(tester, LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(host.selections, [4]);
      expect(host.collapsed, isEmpty);

      await _press(tester, LogicalKeyboardKey.space);
      await tester.settleMotion();
      expect(host.collapsed, {'library'});
      await _press(tester, LogicalKeyboardKey.enter);
      await tester.settleMotion();
      expect(host.collapsed, isEmpty);
      await _press(tester, opens);
      await tester.settleMotion();
      expect(host.collapsed, isEmpty);
      await _press(tester, closes);
      await tester.settleMotion();
      expect(host.collapsed, {'library'});
      await _press(tester, closes);
      await tester.settleMotion();
      expect(host.collapsed, {'library'});
      expect(host.selections, [4]);

      await _press(tester, LogicalKeyboardKey.arrowDown);
      await _press(tester, LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(host.selections, [4, 2]);
      await _press(tester, LogicalKeyboardKey.arrowUp);
      await _press(tester, LogicalKeyboardKey.arrowUp);
      await _press(tester, opens);
      await tester.settleMotion();
      expect(host.collapsed, isEmpty);
      await _press(tester, LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(host.selections, [4, 2, 1]);
    }
  });

  testWidgets('the focus of a row that hides goes to its header', (
    tester,
  ) async {
    final host = await _pump(tester, _Host(tabs: _tabs));
    await _press(tester, LogicalKeyboardKey.tab);
    for (var i = 0; i < 4; i++) {
      await _press(tester, LogicalKeyboardKey.arrowDown);
      await tester.pump();
    }
    expect(host.selections.last, 3);
    host.collapse({'library'});
    await tester.settleMotion();
    await _press(tester, LogicalKeyboardKey.space);
    await tester.settleMotion();
    expect(host.collapsed, isEmpty);
  });

  testWidgets('a selected tab whose row is hidden stays selected, and Tab '
      'enters the rows all the same', (tester) async {
    final host = await _pump(
      tester,
      _Host(tabs: _tabs, selected: 1, collapsed: const {'library'}),
    );
    expect(host.selected, 1);
    await _press(tester, LogicalKeyboardKey.tab);
    await _press(tester, LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(host.selections, hasLength(1));
  });

  testWidgets('on the rail a header is its chevron in the column of the '
      'circles, and one without a chevron is gone', (tester) async {
    const fixed = GlassTabGroup(
      id: 'fixed',
      label: Text('Fixed'),
      collapsible: false,
    );
    final host = await _pump(
      tester,
      _Host(
        tabs: [
          ..._tabs,
          _tab('Pinned', group: fixed),
        ],
        width: GlassTabLayout.defaultRailWidth,
      ),
    );
    expect(find.text('Library'), findsNothing);
    final rows = [
      for (final element in find.byType(GlassTabSidebarRow).evaluate())
        tester.getRect(find.byWidget(element.widget)),
    ];
    final glyph = tester.getRect(find.byKey(const ValueKey('glyph Home')));
    final library = rows[2];
    expect(library.size, const Size.square(44));
    expect(library.center.dx, glyph.center.dx);
    final fixedRow = rows.singleWhere((row) => row.height == 0);
    expect(
      tester.getRect(find.byKey(const ValueKey('glyph Pinned'))).center.dy,
      fixedRow.bottom + 22,
    );
    await tester.tapAt(library.center);
    await tester.settleMotion();
    expect(host.collapsed, {'library'});
    expect(find.byKey(const ValueKey('glyph Books')), findsNothing);
  });

  testWidgets("a style sets a group's text and the space above it", (
    tester,
  ) async {
    await _pump(
      tester,
      _Host(
        tabs: _tabs,
        style: GlassTabSidebar.styleFrom(
          groupTextStyle: const TextStyle(
            color: Color(0xFF123456),
            fontSize: 13,
          ),
          groupSpacing: 24,
          rowHeight: 36,
        ),
      ),
    );
    final style = tester
        .widget<RichText>(
          find.descendant(
            of: find.text('Library'),
            matching: find.byType(RichText),
          ),
        )
        .text
        .style!;
    expect((style.color, style.fontSize), (const Color(0xFF123456), 13));
    expect(style.fontWeight, FontWeight.w500);
    expect(_top(tester, 'Library'), _row(tester, 'Search').bottom + 24);
    expect(_row(tester, 'Library').height, 36);
  });

  testWidgets('at large text a header grows with its title', (tester) async {
    await _pump(
      tester,
      _Host(
        tabs: _tabs,
        textScaler: const TextScaler.linear(3),
        height: 1400,
      ),
    );
    expect(tester.takeException(), isNull);
    final header = _row(tester, 'Library');
    final title = tester.getRect(find.text('Library'));
    expect(header.height, greaterThan(44));
    expect(title.top, greaterThanOrEqualTo(header.top));
    expect(title.bottom, lessThanOrEqualTo(header.bottom));
  });

  testWidgets('a row builder draws a header its own way', (tester) async {
    final host = await _pump(
      tester,
      _Host(
        tabs: _tabs,
        collapsed: const {'mail'},
        rowBuilder: (context, details) => switch (details.group) {
          null => GlassTabSidebarRow(details: details),
          final group => SizedBox(
            height: 30,
            child: Text('${group.id} ${details.isCollapsed}'),
          ),
        },
      ),
    );
    expect(find.text('library false'), findsOneWidget);
    expect(find.text('mail true'), findsOneWidget);
    await tester.tap(find.text('mail true'));
    await tester.settleMotion();
    expect(host.collapsed, isEmpty);
    expect(find.text('mail false'), findsOneWidget);
  });

  testWidgets('what stands in the sidebar keeps its state as the first group '
      'comes and the last one goes', (tester) async {
    Widget field(String name) => _Counter(key: ValueKey(name), name: name);
    _Host host(List<GlassTabDestination> tabs) => _Host(
      tabs: tabs,
      header: field('header'),
      footer: field('footer'),
      rowBuilder: (context, details) => details.group == null
          ? _Counter(name: 'row ${details.index}')
          : GlassTabSidebarRow(details: details),
    );
    await _pump(tester, host([_tab('Home')]));
    for (final name in ['header', 'footer', 'row 0']) {
      tester
          .state<_CounterState>(
            find.byWidgetPredicate((w) => w is _Counter && w.name == name),
          )
          .bump();
    }
    await tester.pump();
    void holds(String when) {
      for (final name in ['header', 'footer', 'row 0']) {
        expect(find.text('$name 1'), findsOneWidget, reason: '$when $name');
      }
    }

    holds('before');
    await _pump(
      tester,
      host([_tab('Home'), _tab('Books', group: _library)]),
    );
    await tester.settleMotion();
    holds('with a group');
    await _pump(tester, host([_tab('Home')]));
    await tester.settleMotion();
    holds('after');
  });

  testWidgets('a pointer over a header washes it as a row', (tester) async {
    await _pump(tester, _Host(tabs: _tabs));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: _row(tester, 'Library').center);
    addTearDown(mouse.removePointer);
    await tester.pump();
    final states = tester
        .widget<GlassTabSidebarRow>(
          find.ancestor(
            of: find.text('Library'),
            matching: find.byType(GlassTabSidebarRow),
          ),
        )
        .details
        .statesListenable;
    expect(states.value, contains(WidgetState.hovered));
  });
}

class const _Counter({required final String name, super.key})
    extends StatefulWidget {
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState() extends State<_Counter> {
  int count = 0;

  void bump() => setState(() => count++);

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 30,
    child: Text('${widget.name} $count'),
  );
}
