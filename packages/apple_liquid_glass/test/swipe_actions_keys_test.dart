// The keyboard opens a closed row on its actions, in the lists and rows an app
// builds.

import 'dart:ui' show Tristate;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

SemanticsData _focusedNode(WidgetTester tester) {
  final node = FocusManager.instance.primaryFocus!;
  return tester
      .getSemantics(find.byElementPredicate((e) => identical(e, node.context)))
      .getSemanticsData();
}

String _focused(WidgetTester tester) => _focusedNode(tester).label;

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.settleMotion();
}

Future<void> _menuKey(WidgetTester tester) =>
    _press(tester, LogicalKeyboardKey.contextMenu);

GlassSwipeAction _action(String name, List<String> log) => GlassSwipeAction(
  title: name,
  onPressed: () => log.add(name),
);

Widget _list(List<Widget> rows) => GlassPageScaffold(
  child: ListView(children: [GlassListSection(children: rows)]),
);

GlassListRow _row(String name, {VoidCallback? onPressed}) =>
    GlassListRow(key: ValueKey(name), title: Text(name), onPressed: onPressed);

void main() {
  final log = <String>[];
  setUp(log.clear);

  Widget swiped(
    String name, {
    required Widget child,
    bool leading = false,
    bool trailing = true,
  }) => GlassSwipeActions(
    key: ValueKey('swiped $name'),
    leading: [if (leading) _action('Pin $name', log)],
    trailing: [if (trailing) _action('Delete $name', log)],
    child: child,
  );

  Future<void> pump(
    WidgetTester tester,
    Widget home, {
    TextDirection direction = TextDirection.ltr,
  }) async {
    await tester.pumpWidget(
      GlassTestApp(
        home: Directionality(textDirection: direction, child: home),
      ),
    );
    await tester.settleMotion();
  }

  for (final (keys, press) in [
    ('the context menu key', _menuKey),
    (
      'Shift+F10',
      (WidgetTester tester) async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
        await _press(tester, LogicalKeyboardKey.f10);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
      },
    ),
  ]) {
    testWidgets('$keys opens a pressed row, Escape closes it', (tester) async {
      await pump(
        tester,
        _list([
          swiped('a', child: _row('a', onPressed: () => log.add('a'))),
          swiped('b', child: _row('b', onPressed: () => log.add('b'))),
        ]),
      );
      await _press(tester, LogicalKeyboardKey.tab);
      await _press(tester, LogicalKeyboardKey.tab);
      expect(_focused(tester), 'b');
      final rest = tester.getRect(find.text('b'));

      await press(tester);
      expect(_focused(tester), 'Delete b');
      expect(tester.getRect(find.text('b')).left, lessThan(rest.left));

      await _press(tester, LogicalKeyboardKey.escape);
      expect(_focused(tester), 'b');
      expect(tester.getRect(find.text('b')), rest);

      await press(tester);
      await _press(tester, LogicalKeyboardKey.enter);
      expect(log, ['Delete b']);
    });
  }

  for (final direction in TextDirection.values) {
    testWidgets('the key opens the trailing actions, then the leading ones '
        '(${direction.name})', (tester) async {
      await pump(
        tester,
        _list([
          swiped('a', leading: true, child: _row('a', onPressed: () {})),
          swiped(
            'b',
            leading: true,
            trailing: false,
            child: _row('b', onPressed: () {}),
          ),
        ]),
        direction: direction,
      );
      final toLeading = direction == TextDirection.ltr ? 1 : -1;
      double moved(String name, Rect from) =>
          (tester.getRect(find.text(name)).left - from.left) * toLeading;
      final a = tester.getRect(find.text('a'));
      final b = tester.getRect(find.text('b'));
      await _press(tester, LogicalKeyboardKey.tab);

      await _menuKey(tester);
      expect(_focused(tester), 'Delete a');
      expect(moved('a', a), lessThan(-40));

      await _menuKey(tester);
      expect(_focused(tester), 'Pin a');
      expect(moved('a', a), greaterThan(40));

      await _menuKey(tester);
      expect(_focused(tester), 'Delete a');

      await _press(tester, LogicalKeyboardKey.escape);
      expect(_focused(tester), 'a');
      await _press(tester, LogicalKeyboardKey.tab);
      await _menuKey(tester);
      expect(_focused(tester), 'Pin b');
      expect(moved('b', b), greaterThan(40));
      await _menuKey(tester);
      expect(_focused(tester), 'Pin b');
    });
  }

  for (final (name, child) in [
    ('a row that takes no press', _row('a')),
    (
      'content of an app',
      const SizedBox(key: ValueKey('a'), height: 60, child: Text('a')),
    ),
  ]) {
    testWidgets('$name is one stop of its own, with a ring and the actions', (
      tester,
    ) async {
      await pump(
        tester,
        _list([swiped('a', child: child), _row('b', onPressed: () {})]),
      );
      await _press(tester, LogicalKeyboardKey.tab);
      final data = _focusedNode(tester);
      expect(data.label, 'a');
      expect(data.flagsCollection.isButton, isFalse);
      expect(data.customSemanticsActionIds, hasLength(1));
      expect(
        find.semantics.byPredicate(
          (node) =>
              node.getSemanticsData().flagsCollection.isFocused !=
                  Tristate.none &&
              node.label != 'b',
        ),
        findsOne,
      );

      await _menuKey(tester);
      expect(_focused(tester), 'Delete a');
      await _press(tester, LogicalKeyboardKey.escape);
      expect(_focused(tester), 'a');
      await _press(tester, LogicalKeyboardKey.tab);
      expect(_focused(tester), 'b');
    });
  }

  testWidgets('a row that takes no press and has no actions is no stop', (
    tester,
  ) async {
    await pump(
      tester,
      _list([
        _row('a'),
        swiped('b', trailing: false, child: _row('b')),
        _row('c', onPressed: () {}),
      ]),
    );
    await _press(tester, LogicalKeyboardKey.tab);
    expect(_focused(tester), 'c');
  });

  testWidgets('a control in a row that takes no press is its one stop, and '
      'opens the row', (tester) async {
    final control = FocusNode();
    addTearDown(control.dispose);
    await pump(
      tester,
      _list([
        swiped(
          'a',
          child: GlassListRow(
            title: const Text('a'),
            accessories: [
              GlassListAccessory.custom(
                GlassSwitch(focusNode: control, value: true, onChanged: (_) {}),
              ),
            ],
          ),
        ),
        _row('b', onPressed: () {}),
      ]),
    );
    await _press(tester, LogicalKeyboardKey.tab);
    expect(control.hasPrimaryFocus, isTrue);
    await _menuKey(tester);
    expect(_focused(tester), 'Delete a');
    await _press(tester, LogicalKeyboardKey.escape);
    expect(control.hasPrimaryFocus, isTrue);
    await _press(tester, LogicalKeyboardKey.tab);
    expect(_focused(tester), 'b');
  });

  testWidgets('a row says that it takes the focus while it holds no control', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    Future<Tristate> says({required bool holds}) async {
      await pump(
        tester,
        _list([
          swiped(
            'a',
            child: GlassListRow(
              title: const Text('a'),
              accessories: [
                if (holds)
                  GlassListAccessory.custom(
                    GlassSwitch(value: true, onChanged: (_) {}),
                  ),
              ],
            ),
          ),
        ]),
      );
      return tester
          .getSemantics(find.text('a'))
          .getSemanticsData()
          .flagsCollection
          .isFocused;
    }

    expect(await says(holds: false), Tristate.isFalse);
    expect(await says(holds: true), Tristate.none);
    expect(await says(holds: false), Tristate.isFalse);
    semantics.dispose();
  });

  for (final (place, wrap) in [
    (
      'around',
      (Widget row, Widget Function(Widget) menu) => menu(
        GlassSwipeActions(trailing: [_action('Delete', [])], child: row),
      ),
    ),
    (
      'in',
      (Widget row, Widget Function(Widget) menu) => GlassSwipeActions(
        trailing: [_action('Delete', [])],
        child: menu(row),
      ),
    ),
  ]) {
    testWidgets('a context menu $place the row has the key for itself', (
      tester,
    ) async {
      await pump(
        tester,
        _list([
          wrap(
            _row('a', onPressed: () {}),
            (child) => GlassContextMenu(
              menuChildren: [GlassMenuItem(title: 'Copy', onPressed: () {})],
              child: child,
            ),
          ),
        ]),
      );
      final rest = tester.getRect(find.text('a'));
      await _press(tester, LogicalKeyboardKey.tab);
      await _menuKey(tester);
      expect(find.text('Copy'), findsOneWidget);
      await _press(tester, LogicalKeyboardKey.escape);
      expect(tester.getRect(find.text('a')), rest);
      expect(find.text('Delete'), findsNothing);
    });
  }

  for (final menus in [false, true]) {
    testWidgets('in a list with keys of its own the key opens the '
        '${menus ? 'menu of the picked row' : 'picked row'}', (tester) async {
      const ids = ['a', 'b', 'c'];
      final selection = GlassListSelectionController<String>();
      addTearDown(selection.dispose);
      final list = CustomScrollView(
        slivers: [
          GlassSliverListSection(
            ids: ids,
            itemCount: ids.length,
            itemBuilder: (context, i) => swiped(ids[i], child: _row(ids[i])),
          ),
        ],
      );
      await pump(
        tester,
        GlassPageScaffold(
          child: GlassListSelection<String>(
            controller: selection,
            ids: ids,
            labelOf: (id) => id,
            autofocus: true,
            child: menus
                ? GlassListContextMenu<String>(
                    menuBuilder: (context, ids) => [
                      GlassMenuItem(title: 'Copy', onPressed: () {}),
                    ],
                    child: list,
                  )
                : list,
          ),
        ),
      );
      final keys = FocusManager.instance.primaryFocus;
      await _press(tester, LogicalKeyboardKey.arrowDown);
      await _press(tester, LogicalKeyboardKey.arrowDown);
      expect(selection.value, {'b'});
      await _menuKey(tester);
      if (menus) {
        expect(find.text('Copy'), findsOneWidget);
        expect(find.text('Delete b'), findsNothing);
        return;
      }
      expect(_focused(tester), 'Delete b');
      await _press(tester, LogicalKeyboardKey.escape);
      expect(FocusManager.instance.primaryFocus, keys);
      await _menuKey(tester);
      await _press(tester, LogicalKeyboardKey.enter);
      expect(log, ['Delete b']);
    });
  }

  testWidgets('Space still picks up a row that takes no press', (tester) async {
    final items = ValueNotifier(['a', 'b', 'c']);
    addTearDown(items.dispose);
    await pump(
      tester,
      GlassPageScaffold(
        child: ValueListenableBuilder(
          valueListenable: items,
          builder: (context, names, _) => CustomScrollView(
            slivers: [
              SliverMotionDragList<String>(
                items: names,
                itemBuilder: (context, name) => swiped(name, child: _row(name)),
                onDrop: (drop) => items.value = drop.into(items.value),
              ),
            ],
          ),
        ),
      ),
    );
    await _press(tester, LogicalKeyboardKey.tab);
    await _press(tester, LogicalKeyboardKey.space);
    await _press(tester, LogicalKeyboardKey.arrowDown);
    await _press(tester, LogicalKeyboardKey.enter);
    expect(items.value, ['b', 'a', 'c']);

    await _menuKey(tester);
    expect(_focused(tester), 'Delete a');
  });
}
