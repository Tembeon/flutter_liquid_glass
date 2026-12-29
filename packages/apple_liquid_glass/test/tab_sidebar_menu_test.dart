import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _Heard() {
  final selected = <int>[];
  final chosen = <String>[];
  final collapsed = <Set<String>>[];
}

List<GlassMenuEntry> _menu(String of, _Heard heard) => [
  GlassMenuItem(title: 'Pin $of', onPressed: () => heard.chosen.add('pin $of')),
  GlassMenuItem(
    title: 'Hide $of',
    onPressed: () => heard.chosen.add('hide $of'),
  ),
];

GlassTabDestination _tab(
  String title, {
  GlassTabGroup? group,
  bool enabled = true,
  List<GlassMenuEntry> menu = const [],
}) => GlassTabDestination(
  icon: const SizedBox.square(dimension: 24),
  label: Text(title),
  id: title,
  group: group,
  enabled: enabled,
  menuChildren: menu,
);

Future<_Heard> _pump(
  WidgetTester tester, {
  bool collapsible = true,
  bool menus = true,
  bool enabled = true,
  bool books = true,
  bool songs = false,
  bool settles = true,
  double width = 280,
  Set<String> collapsed = const {},
  GlassTabSidebarRowBuilder? rowBuilder,
  TextDirection direction = TextDirection.ltr,
}) async {
  final heard = _Heard();
  final group = GlassTabGroup(
    id: 'library',
    label: const Text('Library'),
    collapsible: collapsible,
    menuChildren: menus ? _menu('group', heard) : const [],
  );
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFFFFFFFF),
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        pageBuilder: (context, _, _) => builder(context),
      ),
      home: GlassTestScope(
        child: Directionality(
          textDirection: direction,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              height: 600,
              child: GlassTabSidebar(
                destinations: [
                  _tab('Home'),
                  _tab(
                    'Mail',
                    enabled: enabled,
                    menu: menus ? _menu('mail', heard) : const [],
                  ),
                  if (books)
                    _tab(
                      'Books',
                      group: group,
                      menu: menus ? _menu('books', heard) : const [],
                    ),
                  if (songs) _tab('Songs', group: group),
                ],
                selectedIndex: 0,
                onDestinationSelected: heard.selected.add,
                collapsedGroups: collapsed,
                onCollapsedGroupsChanged: heard.collapsed.add,
                rowBuilder: rowBuilder,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  if (settles) await tester.settleMotion();
  return heard;
}

Future<void> _hold(WidgetTester tester, Offset at) async {
  final finger = await tester.startGesture(at);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 900));
  await finger.up();
  await tester.settleMotion();
}

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pump();
}

Offset _at(WidgetTester tester, String title) =>
    tester.getCenter(find.text(title).first);

void main() {
  testWidgets('a hold on a row opens its menu and selects nothing; a tap still '
      'selects', (tester) async {
    final heard = await _pump(tester);
    for (final (title, of) in [
      ('Mail', 'mail'),
      ('Books', 'books'),
      ('Library', 'group'),
    ]) {
      await _hold(tester, _at(tester, title));
      expect(find.text('Pin $of'), findsOneWidget);
      await tester.tap(find.text('Pin $of'));
      await tester.settleMotion();
      expect(heard.chosen.last, 'pin $of');
      expect(find.text('Pin $of'), findsNothing);
    }
    expect(heard.selected, isEmpty);
    expect(heard.collapsed, isEmpty);

    await tester.tap(find.text('Mail'));
    await tester.tap(find.text('Library'));
    await tester.settleMotion();
    expect(heard.selected, [1]);
    expect(heard.collapsed, [
      {'library'},
    ]);
    await _hold(tester, _at(tester, 'Home'));
    expect(find.textContaining('Pin'), findsNothing);
  });

  testWidgets('the secondary button opens the menu at the pointer', (
    tester,
  ) async {
    final heard = await _pump(tester);
    await tester.tapAt(
      _at(tester, 'Mail'),
      buttons: kSecondaryButton,
      kind: PointerDeviceKind.mouse,
    );
    await tester.settleMotion();
    expect(find.text('Hide mail'), findsOneWidget);
    await tester.tap(find.text('Hide mail'));
    await tester.settleMotion();
    expect(heard.chosen, ['hide mail']);
    expect(heard.selected, isEmpty);
  });

  testWidgets('the menu keys open the menu of the focused row, which has the '
      'focus back as it closes, and a menu is no Tab stop', (tester) async {
    final heard = await _pump(tester);
    await _press(tester, LogicalKeyboardKey.tab);
    final row = FocusManager.instance.primaryFocus;
    await _press(tester, LogicalKeyboardKey.contextMenu);
    await tester.settleMotion();
    expect(find.textContaining('Pin'), findsNothing);

    await _press(tester, LogicalKeyboardKey.arrowDown);
    final mail = FocusManager.instance.primaryFocus;
    expect(mail, isNot(row));
    expect(heard.selected, [1]);
    await _press(tester, LogicalKeyboardKey.contextMenu);
    await tester.settleMotion();
    expect(find.text('Pin mail'), findsOneWidget);
    await _press(tester, LogicalKeyboardKey.escape);
    await tester.settleMotion();
    expect(find.text('Pin mail'), findsNothing);
    expect(FocusManager.instance.primaryFocus, mail);

    await _press(tester, LogicalKeyboardKey.arrowDown);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.f10);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.settleMotion();
    expect(find.text('Pin group'), findsOneWidget);
    await _press(tester, LogicalKeyboardKey.arrowDown);
    await _press(tester, LogicalKeyboardKey.enter);
    await tester.settleMotion();
    expect(heard.chosen, hasLength(1));
    expect(heard.collapsed, isEmpty);

    final stops = <FocusNode?>{};
    for (var i = 0; i < 6; i++) {
      await _press(tester, LogicalKeyboardKey.tab);
      stops.add(FocusManager.instance.primaryFocus);
    }
    expect(
      [for (final stop in stops) '${stop?.debugLabel}'],
      everyElement(isNot(contains('menu'))),
    );
  });

  testWidgets('a screen reader finds the items as actions of the row, one node '
      'a row, and a long press opens the menu', (tester) async {
    final semantics = tester.ensureSemantics();
    final heard = await _pump(tester);
    expect(
      [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          node.label,
      ],
      ['Home', 'Mail', 'Library', 'Books'],
    );
    for (final (title, of) in [
      ('Mail', 'mail'),
      ('Library', 'group'),
      ('Books', 'books'),
    ]) {
      final node = tester.semantics.find(find.bySemanticsLabel(title));
      expect(
        node,
        isSemantics(
          isButton: true,
          hasTapAction: true,
          hasLongPressAction: true,
          customActions: [
            CustomSemanticsAction(label: 'Pin $of'),
            CustomSemanticsAction(label: 'Hide $of'),
          ],
        ),
      );
      tester.semantics.customAction(
        find.semantics.byLabel(title),
        CustomSemanticsAction(label: 'Hide $of'),
      );
      await tester.pump();
      expect(heard.chosen.last, 'hide $of');
    }
    tester.semantics.longPress(find.semantics.byLabel('Mail'));
    await tester.settleMotion();
    expect(find.text('Pin mail'), findsOneWidget);
    expect(heard.selected, isEmpty);
    semantics.dispose();
  });

  testWidgets('the heading of a group that does not collapse opens its menu, '
      'is a Tab stop for it and reads its items', (tester) async {
    final semantics = tester.ensureSemantics();
    final heard = await _pump(tester, collapsible: false);
    expect(
      [
        for (final node in tester.semantics.simulatedAccessibilityTraversal())
          node.label,
      ],
      ['Home', 'Mail', 'Library', 'Books'],
    );
    expect(
      tester.semantics.find(find.bySemanticsLabel('Library')),
      isSemantics(
        isHeader: true,
        hasTapAction: false,
        customActions: const [
          CustomSemanticsAction(label: 'Pin group'),
          CustomSemanticsAction(label: 'Hide group'),
        ],
      ),
    );
    await _hold(tester, _at(tester, 'Library'));
    await tester.tap(find.text('Pin group'));
    await tester.settleMotion();
    expect(heard.chosen, ['pin group']);
    await _press(tester, LogicalKeyboardKey.tab);
    await _press(tester, LogicalKeyboardKey.tab);
    await _press(tester, LogicalKeyboardKey.contextMenu);
    await tester.settleMotion();
    expect(find.text('Pin group'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets(
    'a row of a row builder opens the menu too, on the rail as well',
    (
      tester,
    ) async {
      for (final width in [280.0, GlassTabLayout.defaultRailWidth]) {
        final heard = await _pump(
          tester,
          width: width,
          rowBuilder: (context, details) => SizedBox(
            key: ValueKey('row ${details.index}'),
            height: 40,
            child: const ColoredBox(color: Color(0xFF00FF00)),
          ),
        );
        await _hold(
          tester,
          tester.getCenter(find.byKey(const ValueKey('row 1'))),
        );
        await tester.tap(find.text('Pin mail'));
        await tester.settleMotion();
        expect(heard.chosen, ['pin mail']);
        expect(heard.selected, isEmpty);
      }
    },
  );

  testWidgets('only the row answers a pointer over it', (tester) async {
    await _pump(tester);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: _at(tester, 'Mail'));
    addTearDown(mouse.removePointer);
    await tester.settleMotion();
    final hovered = [
      for (final paint in tester.widgetList<GlassHighlightPaint>(
        find.ancestor(
          of: find.text('Mail'),
          matching: find.byType(GlassHighlightPaint),
        ),
      ))
        paint.statesListenable!.value.contains(WidgetState.hovered),
    ];
    expect(hovered.where((hovered) => hovered), hasLength(1));
  });

  testWidgets('a hold on a row whose tab is disabled opens its menu', (
    tester,
  ) async {
    final heard = await _pump(tester, enabled: false);
    await tester.tap(find.text('Mail'));
    await _hold(tester, _at(tester, 'Mail'));
    await tester.tap(find.text('Pin mail'));
    await tester.settleMotion();
    expect(heard.selected, isEmpty);
    expect(heard.chosen, ['pin mail']);
  });

  testWidgets('an open menu stands on as its group collapses, and closes as '
      'its tab goes', (tester) async {
    final heard = await _pump(tester);
    await _hold(tester, _at(tester, 'Books'));
    expect(find.text('Pin books'), findsOneWidget);
    await _pump(tester, collapsed: {'library'});
    expect(tester.takeException(), isNull);
    await tester.tapAt(const Offset(700, 500));
    await tester.settleMotion();
    expect(find.text('Pin books'), findsNothing);
    expect(heard.chosen, isEmpty);

    await _pump(tester);
    await _hold(tester, _at(tester, 'Books'));
    expect(find.text('Pin books'), findsOneWidget);
    await _pump(tester, books: false);
    expect(find.text('Pin books'), findsNothing);
    await tester.tap(find.text('Mail'));
  });

  testWidgets('a row on its way out of its group answers a pointer over it', (
    tester,
  ) async {
    await _pump(tester, songs: true);
    final books = _at(tester, 'Books');
    withSpring(Spring.smooth, () {});
    await _pump(tester, books: false, songs: true, settles: false);
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('Books'), findsOneWidget);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: books);
    addTearDown(mouse.removePointer);
    await mouse.moveBy(const Offset(4, 0));
    await tester.settleMotion();
    expect(find.text('Books'), findsNothing);
  });

  testWidgets('a row without entries has no menu around it', (tester) async {
    await _pump(tester, menus: false);
    expect(find.byType(GlassContextMenu), findsNothing);
  });

  testWidgets('a row keeps its state as its menu goes and comes back', (
    tester,
  ) async {
    Widget row(BuildContext context, GlassTabSidebarRowDetails details) =>
        details.index == 1
        ? const SizedBox(height: 44, child: _Kept())
        : GlassTabSidebarRow(details: details);
    await _pump(tester, rowBuilder: row);
    final kept = tester.state(find.byType(_Kept));
    await _pump(tester, rowBuilder: row, menus: false);
    expect(tester.state(find.byType(_Kept)), kept);
    await _hold(tester, tester.getCenter(find.byType(_Kept)));
    expect(find.text('Pin mail'), findsNothing);
    await _pump(tester, rowBuilder: row);
    expect(tester.state(find.byType(_Kept)), kept);
  });
}

class const _Kept() extends StatefulWidget {
  @override
  State<_Kept> createState() => _KeptState();
}

class _KeptState() extends State<_Kept> {
  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
