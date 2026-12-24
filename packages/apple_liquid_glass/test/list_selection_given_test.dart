// A list that selects and is given something else: another controller, other
// ids, a focus node of the app; and the letters and keys past the first.

import 'dart:ui' show Tristate;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _names = ['Fern', 'Fig', 'Jade', 'Lily', 'Moss', 'Palm'];

GlassListSelectionController<String> _selection([Set<String>? chosen]) {
  final selection = GlassListSelectionController<String>();
  if (chosen != null) selection.value = chosen;
  addTearDown(selection.dispose);
  return selection;
}

/// The rows of [names]; [height] each.
Widget _rows(List<String> names, {double? height}) => CustomScrollView(
  slivers: [
    GlassSliverListSection(
      layout: GlassListLayout.plain,
      ids: names,
      itemCount: names.length,
      itemBuilder: (context, index) => GlassListRow(
        title: SizedBox(height: height, child: Text(names[index])),
      ),
    ),
  ],
);

bool _isSelected(WidgetTester tester, String name) =>
    tester
        .getSemantics(find.text(name))
        .getSemanticsData()
        .flagsCollection
        .isSelected ==
    Tristate.isTrue;

Set<String> _shown(WidgetTester tester) => {
  for (final name in _names)
    if (_isSelected(tester, name)) name,
};

Future<void> _type(WidgetTester tester, String letter) => tester.sendKeyEvent(
  LogicalKeyboardKey(letter.codeUnitAt(0)),
  character: letter,
);

void main() {
  testWidgets('rows that the app does not build again show the selection of '
      'another controller', (tester) async {
    final semantics = tester.ensureSemantics();
    final rows = _rows(_names);
    final one = _selection({'Fig'});
    final two = _selection({'Lily'});
    Future<void> give(GlassListSelectionController<String> selection) async {
      await tester.pumpWidget(
        GlassTestApp(
          home: GlassListSelection<String>(
            controller: selection,
            ids: _names,
            child: rows,
          ),
        ),
      );
      await tester.settleMotion();
    }

    await give(one);
    expect(_shown(tester), {'Fig'});
    await give(two);
    expect(_shown(tester), {'Lily'});
    two.value = {'Moss'};
    await tester.settleMotion();
    expect(_shown(tester), {'Moss'});
    one.value = {'Fern'};
    await tester.settleMotion();
    expect(_shown(tester), {'Moss'}, reason: 'the first is heard no more');
    // The keys go on from the row the new one has.
    await tester.tap(find.text('Jade'), kind: PointerDeviceKind.mouse);
    await tester.pump(const Duration(milliseconds: 500));
    one.value = {'Moss'};
    await give(one);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    expect(one.value, {'Palm'});
    semantics.dispose();
  });

  testWidgets('rows that the app does not build again select once they are '
      'among the ids, and no more once they are not', (tester) async {
    final rows = _rows(_names);
    final selection = _selection();
    Future<void> give(List<String> ids) async {
      await tester.pumpWidget(
        GlassTestApp(
          home: GlassListSelection<String>(
            controller: selection,
            ids: ids,
            child: rows,
          ),
        ),
      );
      await tester.settleMotion();
    }

    Future<void> click(String name) async {
      await tester.tap(find.text(name), kind: PointerDeviceKind.mouse);
      await tester.pump(const Duration(milliseconds: 500));
    }

    await give(const ['Fern', 'Fig']);
    await click('Fig');
    expect(selection.value, {'Fig'});
    await click('Jade');
    expect(selection.value, {'Fig'});
    await give(_names);
    await click('Jade');
    expect(selection.value, {'Jade'});
    await give(const ['Fern', 'Fig']);
    await click('Lily');
    expect(selection.value, {'Jade'});
  });

  testWidgets('a list takes the focus of the app, and at once where it asks '
      'for it', (tester) async {
    final node = FocusNode();
    final other = FocusNode();
    addTearDown(node.dispose);
    addTearDown(other.dispose);
    final selection = _selection();
    Widget list({required bool autofocus}) => GlassTestApp(
      key: ValueKey(autofocus),
      home: Column(
        children: [
          Focus(focusNode: other, child: const SizedBox(height: 10)),
          Expanded(
            child: GlassListSelection<String>(
              controller: selection,
              ids: _names,
              focusNode: node,
              autofocus: autofocus,
              child: _rows(_names),
            ),
          ),
        ],
      ),
    );
    await tester.pumpWidget(list(autofocus: false));
    await tester.pump();
    expect(node.hasPrimaryFocus, isFalse);
    node.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    expect(selection.value, {'Fern'});

    await tester.pumpWidget(list(autofocus: true));
    await tester.pump();
    expect(node.hasPrimaryFocus, isTrue);
    // It asks once: what has the focus later keeps it.
    other.requestFocus();
    await tester.pumpWidget(list(autofocus: true));
    await tester.pump();
    expect(other.hasPrimaryFocus, isTrue);
  });

  testWidgets('the same letter again steps on, round the end, and a word that '
      'starts with it twice is not taken for that', (tester) async {
    const names = ['Fern', 'Aaron', 'Fig', 'Anna', 'Flax', 'Moss'];
    final selection = _selection();
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassListSelection<String>(
          controller: selection,
          ids: names,
          labelOf: (id) => id,
          child: _rows(names),
        ),
      ),
    );
    await tester.tap(find.text('Fern'), kind: PointerDeviceKind.mouse);
    await tester.pump(const Duration(milliseconds: 500));
    Future<void> check(List<(String, String)> steps) async {
      for (final (letter, row) in steps) {
        await _type(tester, letter);
        expect(selection.value, {row}, reason: '$letter of $steps');
        await tester.pump(const Duration(milliseconds: 300));
      }
      await tester.pump(const Duration(seconds: 2));
    }

    await check([('f', 'Fig'), ('f', 'Flax'), ('f', 'Fern'), ('f', 'Fig')]);
    // Narrowed from where the keys stand, itself among them.
    await check([('f', 'Flax'), ('l', 'Flax'), ('a', 'Flax'), ('x', 'Flax')]);
    await check([('f', 'Fern'), ('i', 'Fig'), ('g', 'Fig')]);
    // Nothing starts so: the row stays.
    await check([('m', 'Moss'), ('z', 'Moss')]);
    await check([('z', 'Moss')]);
  });

  testWidgets('the first key of a list that none is chosen in goes to the end '
      'it comes from', (tester) async {
    for (final (key, row) in [
      (LogicalKeyboardKey.arrowDown, 'Fern'),
      (LogicalKeyboardKey.arrowUp, 'Palm'),
      (LogicalKeyboardKey.pageUp, 'Fern'),
    ]) {
      final selection = _selection();
      await tester.pumpWidget(
        GlassTestApp(
          key: UniqueKey(),
          home: GlassListSelection<String>(
            controller: selection,
            ids: _names,
            autofocus: true,
            child: _rows(_names),
          ),
        ),
      );
      await tester.pump();
      await tester.sendKeyEvent(key);
      expect(selection.value, {row});
    }
  });

  testWidgets('a page is what shows less a row, down and up, and the keys '
      'stop at the ends', (tester) async {
    final names = [for (var i = 0; i < 100; i++) 'Row $i'];
    final selection = _selection();
    // Rows of 100 in 600: six show.
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassListSelection<String>(
          controller: selection,
          ids: names,
          autofocus: true,
          child: _Tall(names),
        ),
      ),
    );
    await tester.pump();
    Future<void> check(LogicalKeyboardKey key, int row) async {
      await tester.sendKeyEvent(key);
      await tester.settleMotion();
      expect(selection.value, {'Row $row'});
      final rect = tester.getRect(find.text('Row $row'));
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(600));
    }

    await check(LogicalKeyboardKey.home, 0);
    await check(LogicalKeyboardKey.pageDown, 5);
    await check(LogicalKeyboardKey.pageDown, 10);
    await check(LogicalKeyboardKey.pageUp, 5);
    await check(LogicalKeyboardKey.pageUp, 0);
    await check(LogicalKeyboardKey.pageUp, 0);
    await check(LogicalKeyboardKey.end, 99);
    await check(LogicalKeyboardKey.pageDown, 99);
    await check(LogicalKeyboardKey.pageUp, 94);
  });

  testWidgets('Shift goes on from the row the app has put in the place of the '
      'one the range began at', (tester) async {
    final selection = _selection();
    Future<void> give(List<String> ids) => tester.pumpWidget(
      GlassTestApp(
        home: GlassListSelection<String>(
          controller: selection,
          ids: ids,
          child: _rows(ids),
        ),
      ),
    );
    await give(_names);
    await tester.tap(find.text('Jade'), kind: PointerDeviceKind.mouse);
    await tester.pump(const Duration(milliseconds: 500));
    selection.value = {};
    await give(const ['Fern', 'Fig', 'Lily', 'Moss', 'Palm']);
    await tester.settleMotion();
    // The range has nothing to begin at: the row alone.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    expect(selection.value, {'Lily'});
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    expect(selection.value, {'Lily', 'Moss'});
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  });

  testWidgets('two clicks far apart in time, or of two rows, are no double '
      'click', (tester) async {
    final log = <Set<String>>[];
    final selection = _selection();
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassListSelection<String>(
          controller: selection,
          ids: _names,
          onPrimaryAction: log.add,
          child: _rows(_names),
        ),
      ),
    );
    Future<void> click(String name, {required int after}) async {
      await tester.pump(Duration(milliseconds: after));
      await tester.tap(find.text(name), kind: PointerDeviceKind.mouse);
    }

    await click('Fig', after: 0);
    await click('Fig', after: 400);
    expect(log, isEmpty);
    await click('Jade', after: 100);
    await click('Fig', after: 100);
    expect(log, isEmpty);
    await click('Fig', after: 100);
    expect(log, [
      {'Fig'},
    ]);
    // The third is the first of another two.
    await click('Fig', after: 100);
    expect(log, hasLength(1));
    await click('Fig', after: 100);
    expect(log, hasLength(2));
    await tester.settleMotion();
  });
}

/// Rows of 100 each.
class const _Tall(final List<String> names) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => CustomScrollView(
    slivers: [
      GlassSliverListSection(
        layout: GlassListLayout.plain,
        ids: names,
        itemCount: names.length,
        itemBuilder: (context, index) => SizedBox(
          height: 100,
          child: GlassListRow(title: Text(names[index])),
        ),
      ),
    ],
  );
}
