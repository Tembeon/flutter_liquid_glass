import 'dart:ui' show Tristate;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart' show RawGlassListRow;
import 'package:apple_liquid_glass/src/motion/widgets/drag_session.dart'
    show DragPlaces;
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _names = ['Fern', 'Fig', 'Jade', 'Lily', 'Moss', 'Palm'];

class const _Plants({
  required final GlassListSelectionController<String> selection,
  final List<String> ids = _names,
  final List<String> log = const [],
  final bool multiple = true,
  final bool menus = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final list = GlassListSelection<String>(
      controller: selection,
      ids: ids,
      labelOf: (id) => id,
      multiple: multiple,
      onPrimaryAction: (chosen) => log.add('open ${chosen.join(',')}'),
      child: CustomScrollView(
        slivers: [
          SliverSafeArea(
            sliver: GlassSliverListSection(
              layout: GlassListLayout.plain,
              ids: ids,
              itemCount: ids.length,
              itemBuilder: (context, index) => GlassListRow(
                title: Text(ids[index]),
                onPressed: () => log.add('pressed'),
              ),
            ),
          ),
        ],
      ),
    );
    return GlassPageScaffold(
      navigationBar: const GlassNavigationBar(largeTitle: Text('Plants')),
      child: !menus
          ? list
          : GlassListContextMenu<String>(
              menuBuilder: (context, ids) => [
                GlassMenuItem(
                  title: 'Water ${ids.length}',
                  onPressed: () => log.add('water ${ids.join(',')}'),
                ),
              ],
              child: list,
            ),
    );
  }
}

GlassListSelectionController<String> _selection() {
  final selection = GlassListSelectionController<String>();
  addTearDown(selection.dispose);
  return selection;
}

Future<void> _click(
  WidgetTester tester,
  String name, {
  List<LogicalKeyboardKey> held = const [],
  int buttons = kPrimaryButton,
}) async {
  for (final key in held) {
    await tester.sendKeyDownEvent(key);
  }
  await tester.tap(
    find.text(name),
    kind: PointerDeviceKind.mouse,
    buttons: buttons,
  );
  for (final key in held) {
    await tester.sendKeyUpEvent(key);
  }
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _press(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  LogicalKeyboardKey? held,
}) async {
  if (held != null) await tester.sendKeyDownEvent(held);
  await tester.sendKeyEvent(key);
  if (held != null) await tester.sendKeyUpEvent(held);
  await tester.pump();
}

LogicalKeyboardKey get _command => switch (defaultTargetPlatform) {
  TargetPlatform.iOS || TargetPlatform.macOS => LogicalKeyboardKey.metaLeft,
  _ => LogicalKeyboardKey.controlLeft,
};

const _shift = LogicalKeyboardKey.shiftLeft;

final _desktops = TargetPlatformVariant.desktop();

void main() {
  testWidgets('a click selects one row, with the command key it adds and takes '
      'out, with Shift it selects to the row', (tester) async {
    final selection = _selection();
    final log = <String>[];
    await tester.pumpWidget(
      GlassTestApp(
        home: _Plants(selection: selection, log: log),
      ),
    );
    await _click(tester, 'Fig');
    expect(selection.value, {'Fig'});
    await _click(tester, 'Lily', held: [_shift]);
    expect(selection.value, {'Fig', 'Jade', 'Lily'});
    await _click(tester, 'Fern', held: [_shift]);
    expect(selection.value, {'Fern', 'Fig'}, reason: 'from the same row');
    await _click(tester, 'Palm', held: [_command]);
    expect(selection.value, {'Fern', 'Fig', 'Palm'});
    await _click(tester, 'Lily', held: [_command, _shift]);
    expect(selection.value, {'Fern', 'Fig', 'Lily', 'Moss', 'Palm'});
    await _click(tester, 'Fern', held: [_command]);
    expect(selection.value, {'Fig', 'Lily', 'Moss', 'Palm'});
    await _click(tester, 'Jade');
    expect(selection.value, {'Jade'});
    expect(log, isEmpty, reason: 'a row that selects runs no press');
  }, variant: _desktops);

  testWidgets('the keys move the selection, Shift stretches it, Escape goes '
      'back to one row', (tester) async {
    final selection = _selection();
    await tester.pumpWidget(GlassTestApp(home: _Plants(selection: selection)));
    await _click(tester, 'Fig');
    await _press(tester, LogicalKeyboardKey.arrowDown);
    expect(selection.value, {'Jade'});
    await _press(tester, LogicalKeyboardKey.arrowDown, held: _shift);
    await _press(tester, LogicalKeyboardKey.arrowDown, held: _shift);
    expect(selection.value, {'Jade', 'Lily', 'Moss'});
    await _press(tester, LogicalKeyboardKey.home, held: _shift);
    expect(selection.value, {'Fern', 'Fig', 'Jade'});
    await _press(tester, LogicalKeyboardKey.escape);
    expect(selection.value, {'Fern'});
    await _press(tester, LogicalKeyboardKey.arrowUp);
    expect(selection.value, {'Fern'}, reason: 'the first row is the end');
    await _press(tester, LogicalKeyboardKey.end);
    expect(selection.value, {'Palm'});
    await _press(tester, LogicalKeyboardKey.keyA, held: _command);
    expect(selection.value, _names.toSet());
  }, variant: _desktops);

  testWidgets('Control moves the ring alone and Control-Space selects outside '
      'of Apple', (tester) async {
    final selection = _selection();
    await tester.pumpWidget(GlassTestApp(home: _Plants(selection: selection)));
    await _click(tester, 'Fig');
    const control = LogicalKeyboardKey.controlLeft;
    await _press(tester, LogicalKeyboardKey.arrowDown, held: control);
    await _press(tester, LogicalKeyboardKey.arrowDown, held: control);
    expect(selection.value, {'Fig'});
    await _press(tester, LogicalKeyboardKey.space, held: control);
    expect(selection.value, {'Fig', 'Lily'});
  }, variant: const TargetPlatformVariant({.windows, .linux}));

  testWidgets('Escape goes back to one row after all were selected with no row '
      'the keys were at', (tester) async {
    final selection = _selection();
    await tester.pumpWidget(GlassTestApp(home: _Plants(selection: selection)));
    await _press(tester, LogicalKeyboardKey.tab);
    await _press(tester, LogicalKeyboardKey.keyA, held: _command);
    expect(selection.value, _names.toSet());
    await _press(tester, LogicalKeyboardKey.escape);
    expect(selection.value, {'Fern'});
    await _press(tester, LogicalKeyboardKey.arrowDown);
    expect(selection.value, {'Fig'});
  }, variant: _desktops);

  testWidgets(
    'a row the keys leave is unlit at once, one a click leaves fades',
    (
      tester,
    ) async {
      final selection = _selection();
      await tester.pumpWidget(
        GlassTestApp(home: _Plants(selection: selection)),
      );
      double lit(String name) => tester
          .widget<GlassListRowBody>(
            find.ancestor(
              of: find.text(name),
              matching: find.byType(GlassListRowBody),
            ),
          )
          .details
          .highlight
          .value;
      await _click(tester, 'Fig');
      expect(lit('Fig'), 1);
      await _press(tester, LogicalKeyboardKey.arrowDown);
      await tester.pump(const Duration(milliseconds: 16));
      expect(lit('Fig'), 0, reason: 'a held key would leave a trail');
      expect(lit('Jade'), 1);
      await tester.tap(find.text('Palm'), kind: PointerDeviceKind.mouse);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(lit('Jade'), inExclusiveRange(0, 1));
      await tester.settleMotion();
      expect(lit('Jade'), 0);
    },
  );

  testWidgets('letters go to the next row that starts with them', (
    tester,
  ) async {
    final selection = _selection();
    await tester.pumpWidget(GlassTestApp(home: _Plants(selection: selection)));
    await _click(tester, 'Palm');
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF, character: 'f');
    expect(selection.value, {'Fern'});
    await tester.sendKeyEvent(LogicalKeyboardKey.keyI, character: 'i');
    expect(selection.value, {'Fig'}, reason: 'more letters narrow the match');
    await tester.pump(const Duration(seconds: 2));
    await tester.sendKeyEvent(LogicalKeyboardKey.keyM, character: 'm');
    expect(selection.value, {'Moss'});
  });

  testWidgets('a space in a name that is typed belongs to it, and picks up no '
      'row', (tester) async {
    final selection = _selection();
    const names = ['New Leaf', 'New York', 'Oslo'];
    bool carries() => DragPlaces.of(tester.view).held != null;
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassListSelection<String>(
          controller: selection,
          ids: names,
          labelOf: (name) => name,
          autofocus: true,
          child: CustomScrollView(
            slivers: [
              GlassSliverListSection(
                ids: names,
                itemCount: names.length,
                itemBuilder: (context, i) =>
                    GlassListRow(title: Text(names[i])),
                drag: GlassListDrag<String>(onDrop: (_) {}),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    for (final (key, character) in [
      (LogicalKeyboardKey.keyN, 'n'),
      (LogicalKeyboardKey.keyE, 'e'),
      (LogicalKeyboardKey.keyW, 'w'),
      (LogicalKeyboardKey.space, ' '),
      (LogicalKeyboardKey.keyY, 'y'),
    ]) {
      await tester.sendKeyEvent(key, character: character);
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(carries(), isFalse);
    expect(selection.value, {'New York'});

    // No name goes on with one here.
    await tester.pump(const Duration(seconds: 2));
    await tester.sendKeyEvent(LogicalKeyboardKey.keyO, character: 'o');
    await tester.sendKeyEvent(LogicalKeyboardKey.space, character: ' ');
    await tester.settleMotion();
    expect(selection.value, {'Oslo'});
    expect(carries(), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.settleMotion();
  });

  testWidgets(
    'a letter typed with AltGr goes to the row it starts, and one with Alt '
    'alone does not',
    (tester) async {
      final selection = _selection();
      const names = ['Lublin', 'Łódź', 'Opole'];
      await tester.pumpWidget(
        GlassTestApp(
          home: GlassListSelection<String>(
            controller: selection,
            ids: names,
            labelOf: (name) => name,
            autofocus: true,
            child: ListView(
              children: [
                for (final name in names)
                  GlassListRow(key: ValueKey(name), title: Text(name)),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      const altGr = [
        LogicalKeyboardKey.controlLeft,
        LogicalKeyboardKey.altRight,
      ];
      Future<void> type(
        LogicalKeyboardKey key,
        String character,
        List<LogicalKeyboardKey> held,
      ) async {
        for (final key in held) {
          await tester.sendKeyDownEvent(key);
        }
        await tester.sendKeyEvent(key, character: character);
        for (final key in held.reversed) {
          await tester.sendKeyUpEvent(key);
        }
        await tester.pump(const Duration(seconds: 2));
      }

      await type(LogicalKeyboardKey.keyL, 'ł', altGr);
      expect(selection.value, {'Łódź'});
      await type(LogicalKeyboardKey.keyO, 'o', [LogicalKeyboardKey.altLeft]);
      expect(selection.value, {'Łódź'});
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets('Return and a double click act on the selection', (tester) async {
    final selection = _selection();
    final log = <String>[];
    await tester.pumpWidget(
      GlassTestApp(
        home: _Plants(selection: selection, log: log),
      ),
    );
    await _click(tester, 'Fig');
    await _click(tester, 'Fig');
    expect(log, isEmpty, reason: 'two clicks apart are no double click');
    await tester.tap(find.text('Fig'), kind: PointerDeviceKind.mouse);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Fig'), kind: PointerDeviceKind.mouse);
    expect(log, ['open Fig']);
    await _press(tester, LogicalKeyboardKey.arrowDown, held: _shift);
    await _press(tester, LogicalKeyboardKey.enter);
    expect(log, ['open Fig', 'open Fig,Jade']);
    await tester.pump(const Duration(seconds: 1));
  }, variant: _desktops);

  testWidgets('a list of one selects one', (tester) async {
    final selection = _selection();
    await tester.pumpWidget(
      GlassTestApp(
        home: _Plants(selection: selection, multiple: false),
      ),
    );
    await _click(tester, 'Fig');
    await _click(tester, 'Lily', held: [_shift]);
    expect(selection.value, {'Lily'});
    await _click(tester, 'Fern', held: [_command]);
    expect(selection.value, {'Fern'});
    await _press(tester, LogicalKeyboardKey.arrowDown, held: _shift);
    expect(selection.value, {'Fig'});
    await _press(tester, LogicalKeyboardKey.keyA, held: _command);
    expect(selection.value, {'Fig'});
  });

  testWidgets('the list is one Tab stop, with the ring on the row the keys '
      'move from', (tester) async {
    final selection = _selection()..value = {'Jade'};
    final after = FocusNode();
    addTearDown(after.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: Column(
          children: [
            Expanded(
              child: _Plants(selection: selection, menus: true),
            ),
            GlassButton(
              focusNode: after,
              onPressed: () {},
              child: const Text('After'),
            ),
          ],
        ),
      ),
    );
    await _press(tester, LogicalKeyboardKey.tab);
    bool ringed(String name) => tester
        .widget<RawGlassListRow>(
          find.ancestor(
            of: find.text(name),
            matching: find.byType(RawGlassListRow),
          ),
        )
        .isFocused!;
    expect(_names.where(ringed), ['Jade']);
    await _press(tester, LogicalKeyboardKey.arrowDown);
    expect(_names.where(ringed), ['Lily']);
    await _press(tester, LogicalKeyboardKey.tab);
    expect(after.hasPrimaryFocus, isTrue);
    expect(_names.where(ringed), isEmpty);
  });

  testWidgets('a screen reader hears the row the keys reach, as selected', (
    tester,
  ) async {
    final selection = _selection();
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(GlassTestApp(home: _Plants(selection: selection)));
    await _click(tester, 'Fig');
    await _press(tester, LogicalKeyboardKey.arrowDown);
    bool lives(String name) =>
        tester.getSemantics(find.text(name)).flagsCollection.isLiveRegion;
    expect(_names.where(lives), ['Jade']);
    expect(
      tester.getSemantics(find.text('Jade')).flagsCollection.isSelected,
      Tristate.isTrue,
    );
    handle.dispose();
  });

  testWidgets('a screen reader opens a row by an action, with the rest of the '
      'selection it is in', (tester) async {
    final selection = _selection();
    final log = <String>[];
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      GlassTestApp(
        home: _Plants(selection: selection, log: log, menus: true),
      ),
    );
    void open(String name) => tester.semantics.customAction(
      find.semantics.byLabel(name),
      const CustomSemanticsAction(label: 'Open'),
    );
    open('Jade');
    expect(log, ['open Jade']);
    expect(selection.value, {'Jade'});
    selection.value = {'Fern', 'Fig'};
    await tester.pump();
    open('Fig');
    expect(log.last, 'open Fern,Fig');

    await tester.pumpWidget(
      GlassTestApp(
        home: GlassListSelection<String>(
          controller: selection,
          ids: _names,
          child: ListView(
            children: [
              for (final name in _names)
                GlassListRow(id: name, title: Text(name)),
            ],
          ),
        ),
      ),
    );
    expect(
      tester
          .getSemantics(find.text('Jade'))
          .getSemanticsData()
          .customSemanticsActionIds,
      isEmpty,
      reason: 'nothing to open it by',
    );
    handle.dispose();
  });

  testWidgets('rows to drag are no Tab stops, and Space carries the selection '
      'to another place by keys', (tester) async {
    final selection = _selection();
    final after = FocusNode();
    addTearDown(after.dispose);
    final dropped = <String>[];
    await tester.pumpWidget(
      GlassTestApp(
        home: Column(
          children: [
            Expanded(
              child: GlassListSelection<String>(
                controller: selection,
                ids: _names,
                child: ListView(
                  children: [
                    for (final name in _names)
                      MotionDragSource<String>(
                        item: name,
                        carries: () => selection.value.toList(),
                        child: GlassListRow(id: name, title: Text(name)),
                      ),
                  ],
                ),
              ),
            ),
            MotionDropTarget<String>(
              semanticLabel: 'Compost',
              onDrop: (drop) => dropped.addAll(drop.items),
              child: const SizedBox(height: 60, width: 200),
            ),
            GlassButton(
              focusNode: after,
              onPressed: () {},
              child: const Text('After'),
            ),
          ],
        ),
      ),
    );
    await _click(tester, 'Fig');
    await _press(tester, LogicalKeyboardKey.tab);
    expect(after.hasPrimaryFocus, isTrue);

    await _click(tester, 'Fig');
    await _press(tester, LogicalKeyboardKey.arrowDown, held: _shift);
    await _press(tester, LogicalKeyboardKey.space);
    await tester.settleMotion();
    await _press(tester, LogicalKeyboardKey.tab);
    await _press(tester, LogicalKeyboardKey.enter);
    await tester.settleMotion();
    expect(dropped, unorderedEquals(['Fig', 'Jade']));
    await _press(tester, LogicalKeyboardKey.arrowDown);
    expect(selection.value, {'Lily'}, reason: 'the list has the keys again');
  });

  testWidgets('a row the keys carry into another list to select in gives that '
      'list the keys', (tester) async {
    final (left, right) = (_selection(), _selection());
    var lists = [
      ['Fern', 'Fig'],
      ['Moss'],
    ];
    await tester.pumpWidget(
      GlassTestApp(
        home: StatefulBuilder(
          builder: (context, setState) => Row(
            children: [
              for (final (at, ids) in lists.indexed)
                Expanded(
                  child: GlassListSelection<String>(
                    controller: at == 0 ? left : right,
                    ids: ids,
                    child: CustomScrollView(
                      slivers: [
                        GlassSliverListSection(
                          ids: ids,
                          itemCount: ids.length,
                          itemBuilder: (context, i) =>
                              GlassListRow(title: Text(ids[i])),
                          drag: GlassListDrag<String>(
                            onDrop: (drop) => setState(() {
                              lists = [
                                for (final (i, ids) in lists.indexed)
                                  if (i == at)
                                    drop.into(ids)
                                  else
                                    drop.outOf(ids),
                              ];
                            }),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    await _click(tester, 'Fern');
    await _press(tester, LogicalKeyboardKey.space);
    await tester.settleMotion();
    await _press(tester, LogicalKeyboardKey.tab);
    await _press(tester, LogicalKeyboardKey.enter);
    await tester.settleMotion();
    expect(lists.first, ['Fig']);
    expect(lists.last, unorderedEquals(['Fern', 'Moss']));
    await _press(tester, LogicalKeyboardKey.arrowDown);
    expect(left.value, {'Fern'});
    expect(right.value, {lists.last.first});
  });

  testWidgets('the keys go on from the selected row of a list that loads '
      'later', (tester) async {
    final selection = _selection()..value = {'Fig'};
    Widget list(List<String> ids) => GlassTestApp(
      home: _Plants(selection: selection, ids: ids),
    );
    // Built twice while it loads.
    await tester.pumpWidget(list(const []));
    await tester.pumpWidget(list([]));
    await tester.pumpWidget(list(_names));
    await _press(tester, LogicalKeyboardKey.tab);
    await _press(tester, LogicalKeyboardKey.arrowDown);
    expect(selection.value, {'Jade'});
  });

  testWidgets('the keys go on where a row was once it has left', (
    tester,
  ) async {
    final selection = _selection();
    await tester.pumpWidget(GlassTestApp(home: _Plants(selection: selection)));
    await _click(tester, 'Jade');
    selection.clear();
    await tester.pumpWidget(
      GlassTestApp(
        home: _Plants(
          selection: selection,
          ids: const ['Fern', 'Fig', 'Lily', 'Moss', 'Palm'],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await _press(tester, LogicalKeyboardKey.arrowDown);
    expect(selection.value, {'Lily'});
  });

  testWidgets('a menu acts on the selection it opens on; on another row it '
      'takes that row, which it selects outside of Apple', (tester) async {
    final selection = _selection();
    final log = <String>[];
    await tester.pumpWidget(
      GlassTestApp(
        home: _Plants(selection: selection, log: log, menus: true),
      ),
    );
    await _click(tester, 'Fern');
    await _click(tester, 'Jade', held: [_shift]);
    await _click(tester, 'Fig', buttons: kSecondaryButton);
    await tester.settleMotion();
    await tester.tap(find.text('Water 3'));
    await tester.settleMotion();
    expect(log, ['water Fern,Fig,Jade']);

    await _click(tester, 'Moss', buttons: kSecondaryButton);
    await tester.settleMotion();
    expect(find.text('Water 1'), findsOneWidget);
    expect(selection.value, switch (defaultTargetPlatform) {
      TargetPlatform.macOS => {'Fern', 'Fig', 'Jade'},
      _ => {'Moss'},
    });
    await tester.tap(find.text('Water 1'));
    await tester.settleMotion();
    expect(log.last, 'water Moss');
  }, variant: _desktops);

  testWidgets(
    'the keys are those of the menu while it is open, and of the list '
    'again once it has closed',
    (tester) async {
      final selection = _selection();
      await tester.pumpWidget(
        GlassTestApp(
          home: _Plants(selection: selection, menus: true),
        ),
      );
      await _click(tester, 'Fern');
      await _press(tester, LogicalKeyboardKey.arrowDown, held: _shift);
      await _click(tester, 'Fig', buttons: kSecondaryButton);
      await tester.settleMotion();
      await _press(tester, LogicalKeyboardKey.arrowDown);
      await _press(tester, LogicalKeyboardKey.arrowDown);
      expect(selection.value, {'Fern', 'Fig'});
      await _press(tester, LogicalKeyboardKey.escape);
      await tester.settleMotion();
      expect(find.text('Water 2'), findsNothing);
      expect(selection.value, {'Fern', 'Fig'});
      await _press(tester, LogicalKeyboardKey.arrowDown);
      expect(selection.value, {'Jade'});
    },
    variant: _desktops,
  );

  testWidgets('a list has the keys once a menu opened with a secondary click '
      'has closed, outside of Apple', (tester) async {
    final selection = _selection();
    await tester.pumpWidget(
      GlassTestApp(
        home: _Plants(selection: selection, menus: true),
      ),
    );
    await _click(tester, 'Fig', buttons: kSecondaryButton);
    await tester.settleMotion();
    expect(find.text('Water 1'), findsOneWidget);
    await _press(tester, LogicalKeyboardKey.escape);
    await tester.settleMotion();
    expect(find.text('Water 1'), findsNothing);
    await _press(tester, LogicalKeyboardKey.arrowDown);
    expect(selection.value, {'Jade'});
  }, variant: const TargetPlatformVariant({.windows, .linux}));

  testWidgets('a selected row taken out of the list fades with it', (
    tester,
  ) async {
    final selection = _selection();
    final ids = ValueNotifier(const ['Fern', 'Fig', 'Jade']);
    addTearDown(ids.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: ValueListenableBuilder(
          valueListenable: ids,
          builder: (context, ids, _) => GlassListSelection<String>(
            controller: selection,
            ids: ids,
            labelOf: (id) => id,
            child: CustomScrollView(
              slivers: [
                GlassSliverListSection(
                  layout: GlassListLayout.plain,
                  ids: ids,
                  itemCount: ids.length,
                  itemBuilder: (context, index) =>
                      GlassListRow(title: Text(ids[index])),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    selection.value = const {'Fig'};
    await tester.settleMotion();
    double filled() {
      final fill = find.ancestor(
        of: find.text('Fig'),
        matching: find.byType(GlassHighlightPaint),
      );
      return fill.evaluate().isEmpty
          ? 0
          : tester.widget<GlassHighlightPaint>(fill).pressed!.value;
    }

    expect(filled(), 1);
    withSpring(Spring.smooth, () => ids.value = const ['Fern', 'Jade']);
    selection.clear();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(filled(), inExclusiveRange(0.9, 1));
    await tester.pump(const Duration(milliseconds: 100));
    expect(filled(), inExclusiveRange(0.5, 0.99));
    await tester.settleMotion();
  });

  testWidgets('the context menu key opens the menu of the selection', (
    tester,
  ) async {
    final selection = _selection();
    await tester.pumpWidget(
      GlassTestApp(
        home: _Plants(selection: selection, menus: true),
      ),
    );
    await _click(tester, 'Fern');
    await _press(tester, LogicalKeyboardKey.arrowDown, held: _shift);
    await _press(tester, LogicalKeyboardKey.contextMenu);
    await tester.settleMotion();
    expect(find.text('Water 2'), findsOneWidget);
  });

  group('of 5,000 rows', () {
    final many = [for (var i = 0; i < 5000; i++) 'Row $i'];

    testWidgets('the keys bring the row they select clear of the bar', (
      tester,
    ) async {
      final selection = _selection();
      await tester.pumpWidget(
        GlassTestApp(
          home: _Plants(selection: selection, ids: many),
        ),
      );
      // The bar with its large title folded away.
      const bar = 54.0;
      Future<void> shows(LogicalKeyboardKey key, String row) async {
        await tester.sendKeyEvent(key);
        await tester.settleMotion();
        expect(selection.value, {row});
        final rect = tester.getRect(
          find.ancestor(
            of: find.text(row),
            matching: find.byType(GlassListRow),
          ),
        );
        expect(rect.top, greaterThanOrEqualTo(bar - 0.01), reason: row);
        expect(rect.bottom, lessThanOrEqualTo(600.01), reason: row);
      }

      await _click(tester, 'Row 0');
      await shows(LogicalKeyboardKey.end, 'Row 4999');
      await shows(LogicalKeyboardKey.arrowUp, 'Row 4998');
      await shows(LogicalKeyboardKey.home, 'Row 0');
      final position = Scrollable.of(
        tester.element(find.text('Row 0')),
      ).position;
      expect(position.pixels, position.minScrollExtent, reason: 'its title');
      final before = tester.getTopLeft(find.text('Row 0')).dy;
      await shows(LogicalKeyboardKey.pageDown, 'Row 9');
      await shows(LogicalKeyboardKey.pageUp, 'Row 0');
      expect(tester.getTopLeft(find.text('Row 0')).dy, before);
      selection.value = {'Row 2500'};
      await shows(LogicalKeyboardKey.arrowDown, 'Row 2501');
    });

    testWidgets('the keys bring a row clear of the bar in a list that grows '
        'from the bottom', (tester) async {
      final selection = _selection();
      await tester.pumpWidget(
        GlassTestApp(
          home: GlassPageScaffold(
            navigationBar: const GlassNavigationBar(title: Text('Rows')),
            child: GlassListSelection<String>(
              controller: selection,
              ids: many,
              autofocus: true,
              child: CustomScrollView(
                reverse: true,
                slivers: [
                  GlassSliverListSection(
                    layout: GlassListLayout.plain,
                    ids: many,
                    itemCount: many.length,
                    itemBuilder: (context, i) =>
                        GlassListRow(title: Text(many[i])),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      final bar = tester.getRect(find.byType(GlassNavigationBar)).bottom;
      for (final (key, count) in [
        (LogicalKeyboardKey.arrowDown, 30),
        (LogicalKeyboardKey.arrowUp, 25),
        (LogicalKeyboardKey.pageDown, 3),
      ]) {
        for (var i = 0; i < count; i++) {
          await tester.sendKeyEvent(key);
          await tester.settleMotion();
          final rect = tester.getRect(
            find.ancestor(
              of: find.text(selection.value.single),
              matching: find.byType(GlassListRow),
            ),
          );
          final row = '${selection.value} at $rect';
          expect(rect.top, greaterThanOrEqualTo(bar - 0.01), reason: row);
          expect(rect.bottom, lessThanOrEqualTo(600.01), reason: row);
        }
      }
    });

    testWidgets('a step of the keys builds the two rows it changes', (
      tester,
    ) async {
      final selection = _selection();
      await tester.pumpWidget(
        GlassTestApp(
          home: _Plants(selection: selection, ids: many, menus: true),
        ),
      );
      await _click(tester, 'Row 0');
      await _press(tester, LogicalKeyboardKey.arrowDown);
      await tester.settleMotion();
      final built = <String>[];
      debugOnRebuildDirtyWidget = (element, _) {
        if (element.widget case GlassListRow(:final Text title)) {
          built.add(title.data!);
        }
      };
      addTearDown(() => debugOnRebuildDirtyWidget = null);
      await _press(tester, LogicalKeyboardKey.arrowDown);
      expect(built, unorderedEquals(['Row 1', 'Row 2']));
      debugOnRebuildDirtyWidget = null;
    });
  });

  testWidgets('an app moves the selection from code as the arrows do, and the '
      'list scrolls to it', (tester) async {
    final names = [for (var i = 0; i < 200; i++) 'Plant $i'];
    final selection = _selection()..selectNext();
    expect(selection.value, isEmpty, reason: 'no list has it');

    await tester.pumpWidget(
      GlassTestApp(
        home: _Plants(selection: selection, ids: names),
      ),
    );
    selection.selectNext();
    expect(selection.value, {'Plant 0'});
    for (var i = 0; i < 60; i++) {
      selection.selectNext();
      await tester.pump();
    }
    await tester.settleMotion();
    expect(selection.value, {'Plant 60'});
    expect(find.text('Plant 60').hitTestable(), findsOneWidget);

    selection.selectPrevious(extend: true);
    expect(selection.value, {'Plant 59', 'Plant 60'});
    selection.selectPrevious();
    expect(selection.value, {'Plant 58'});

    // The keys go on from there.
    await _click(tester, 'Plant 58');
    selection.selectNext();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    expect(selection.value, {'Plant 60'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('a selected row the app takes away hands the selection on', (
    tester,
  ) async {
    final selection = _selection()..value = {'Fig'};
    Future<void> show(List<String> ids) => tester.pumpWidget(
      GlassTestApp(
        home: _Plants(selection: selection, ids: ids),
      ),
    );
    await show(_names);
    selection.selectNext();
    await show([..._names]..remove('Fig'));
    expect(selection.value, {'Jade'});

    // Taken away first: the one in its place.
    await show([..._names]..remove('Jade'));
    selection.selectNext();
    expect(selection.value, {'Lily'});

    await show(const []);
    selection
      ..selectNext()
      ..selectPrevious();
    expect(selection.value, {'Lily'});
  });
}
