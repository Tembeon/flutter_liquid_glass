// A thing whose hold opens a menu, and one whose row swipes: what the finger
// means is right from its first points.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_session.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'menu/menu_stage.dart';

/// Where the thing that can be lifted stands to the menu its hold opens.
enum _Nested() {
  /// An item of a list, with the menu in it.
  menuInItem,

  /// The menu around a source.
  sourceInMenu,

  /// An item whose menu lies in its swipe actions.
  menuInSwipe,

  /// An item with its swipe actions in the menu.
  swipeInMenu,

  /// An item with swipe actions and no menu.
  swipe,
}

class const _Rows(final _Nested nested) extends StatefulWidget {
  @override
  State<_Rows> createState() => _RowsState();
}

class _RowsState() extends State<_Rows> {
  List<String> items = [for (var i = 0; i < 30; i++) 'row $i'];
  final List<String> chosen = [];
  int opened = 0;

  Widget _menu(String item, Widget child) => GlassContextMenu(
    onOpen: () => opened++,
    menuChildren: [
      for (final name in ['Copy', 'Share'])
        GlassMenuItem(title: name, onPressed: () => chosen.add('$name $item')),
    ],
    child: child,
  );

  Widget _swipe(Widget child) => GlassSwipeActions(
    trailing: [GlassSwipeAction(title: 'Delete', onPressed: () {})],
    child: child,
  );

  Widget _row(String item) => SizedBox(
    height: 60,
    child: ColoredBox(color: const Color(0xFFDDDDDD), child: Text(item)),
  );

  Widget _item(BuildContext context, String item) => switch (widget.nested) {
    _Nested.menuInItem => _menu(item, _row(item)),
    _Nested.menuInSwipe => _swipe(_menu(item, _row(item))),
    _Nested.swipeInMenu => _menu(item, _swipe(_row(item))),
    _Nested.swipe => _swipe(_row(item)),
    _Nested.sourceInMenu => _menu(
      item,
      MotionDragSource<String>(item: item, child: _row(item)),
    ),
  };

  @override
  Widget build(BuildContext context) => CustomScrollView(
    slivers: [
      if (widget.nested == _Nested.sourceInMenu)
        SliverList.list(
          children: [for (final item in items) _item(context, item)],
        )
      else
        SliverMotionDragList<String>(
          margin: const EdgeInsets.all(4),
          items: items,
          itemBuilder: _item,
          onDrop: (drop) => setState(() => items = drop.into(items)),
        ),
    ],
  );
}

void main() {
  DragSession? held(WidgetTester tester) => DragPlaces.of(tester.view).held;
  double scrolled(WidgetTester tester) => tester
      .state<ScrollableState>(find.byType(Scrollable).first)
      .position
      .pixels;

  for (final nested in [_Nested.menuInItem, _Nested.sourceInMenu]) {
    // The hold takes the touch at 0.42 s and opens the menu at 0.78 s.
    // A finger that goes to the open menu is the menu's.
    for (final (frames, opens, way) in [
      (28, false, 1.0),
      (40, false, 1.0),
      (80, true, -1.0),
    ]) {
      testWidgets('a finger that goes on after ${frames * 16} ms takes the '
          'thing out of its menu, ${nested.name}', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        await tester.pumpWidget(GlassTestApp(home: _Rows(nested)));
        final state = tester.state<_RowsState>(find.byType(_Rows));
        final probe = GlassContinuityProbe(tester);
        await probe.pump(3);
        final row = tester.getSize(
          find.ancestor(
            of: find.text('row 6'),
            matching: find.byType(SizedBox),
          ),
        );
        final at = tester.getCenter(find.text('row 6'));
        final finger = await tester.startGesture(at);
        await probe.pump(frames);
        expect(held(tester), isNull);
        expect(find.text('Copy'), opens ? findsOneWidget : findsNothing);
        for (var i = 0; i < 20; i++) {
          await finger.moveBy(Offset(0, way * 10));
          await tester.pump(glassPumpStep);
          probe.sample(driven: 10);
        }
        expect(held(tester)?.lead.value, 'row 6');
        expect(scrolled(tester), 0);
        await probe.pump(40);
        expect(find.text('Copy'), findsNothing);
        final session = held(tester)!;
        final now = session.lead.motion.frame.valueAt(session.clock.now);
        expect(now.contains(at + Offset(0, way * 200)), isTrue);
        expect(now.width, moreOrLessEquals(row.width, epsilon: 0.5));
        await finger.up();
        await probe.pump(60);
        await tester.settleMotion();
        expect(probe.takeJumps(), isEmpty);
        if (nested == _Nested.menuInItem) {
          expect((state.items.indexOf('row 6') - 6) * way, greaterThan(1));
        }
        expect(state.chosen, isEmpty);
        expect(state.opened, opens ? 1 : 0);

        // Held still, it opens as ever.
        final still = await tester.startGesture(
          tester.getCenter(find.text('row 6')),
        );
        await tester.pumpMotionFrames(80);
        await still.up();
        await tester.settleMotion();
        await tester.tap(find.text('Copy'));
        await tester.settleMotion();
        expect(state.chosen, ['Copy row 6']);
      });
    }

    for (final (name, by) in [
      ('on', const Offset(0, 6)),
      ('back', const Offset(0, -6)),
      ('aside', const Offset(6, 0)),
    ]) {
      testWidgets('a finger that goes $name before the menu opens takes the '
          'thing along after 20 points, and until then the menu opens, '
          '${nested.name}', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        for (final (steps, drags) in [(3, false), (4, true)]) {
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(GlassTestApp(home: _Rows(nested)));
          final finger = await tester.startGesture(
            tester.getCenter(find.text('row 6')),
          );
          await tester.pumpMotionFrames(28);
          for (var i = 0; i < steps; i++) {
            await finger.moveBy(by);
            await tester.pump(glassPumpStep);
          }
          expect(held(tester) != null, drags);
          await tester.pumpMotionFrames(40);
          expect(find.text('Copy'), drags ? findsNothing : findsOneWidget);
          await finger.up();
          await tester.settleMotion();
        }
      });
    }

    for (final row in ['row 1', 'row 11']) {
      testWidgets('a finger that goes on to the open menu chooses there and '
          'takes nothing along, $row, ${nested.name}', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        for (final name in ['Copy', 'Share']) {
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(GlassTestApp(home: _Rows(nested)));
          final state = tester.state<_RowsState>(find.byType(_Rows));
          final from = tester.getCenter(find.text(row)) + const Offset(40, 0);
          final finger = await tester.startGesture(from);
          await tester.pumpMotionFrames(80);
          final to = tester.getCenter(find.text(name));
          expect(to.dy < from.dy, row == 'row 11', reason: 'the menu side');
          for (var i = 1; i <= 30; i++) {
            await finger.moveTo(Offset.lerp(from, to, i / 30)!);
            await tester.pump(glassPumpStep);
            expect(held(tester), isNull, reason: 'step $i');
          }
          // Over the menu it goes as it likes, and a little way out of it.
          final menu = menuPanels(tester).firstOrNull!.rect!;
          for (final at in [menu.centerLeft, menu.centerRight]) {
            final out = (at - menu.center) * (1 + 10 / (menu.width / 2));
            await finger.moveTo(Offset(menu.center.dx, to.dy) + out);
            await tester.pumpMotionFrames(10);
            expect(held(tester), isNull);
          }
          await finger.moveTo(to);
          await tester.pumpMotionFrames(2);
          await finger.up();
          await tester.settleMotion();
          expect(state.chosen, ['$name $row']);
          expect(state.items.indexOf(row), int.parse(row.substring(4)));
          expect(find.text('Copy'), findsNothing);
        }
      });
    }

    testWidgets('a finger that was on the menu stretches it past its side, and '
        'farther out takes the thing along with no jump, ${nested.name}', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(GlassTestApp(home: _Rows(nested)));
      final state = tester.state<_RowsState>(find.byType(_Rows));
      final probe = GlassContinuityProbe(tester);
      await probe.pump(3);
      final from = tester.getCenter(find.text('row 6'));
      final finger = await tester.startGesture(from);
      await probe.pump(120);
      final menu = menuPanels(tester).firstOrNull!.rect!;
      Future<void> go(Offset from, Offset to) async {
        for (var i = 1; i <= 20; i++) {
          await finger.moveTo(Offset.lerp(from, to, i / 20)!);
          await tester.pump(glassPumpStep);
          probe.sample(driven: 10);
        }
      }

      await go(from, menu.center);
      final beside = menu.centerRight + const Offset(12, 0);
      await go(menu.center, beside);
      await probe.pump(40);
      expect(held(tester), isNull);
      expect(
        menuPanels(tester).firstOrNull!.rect!.right,
        greaterThan(menu.right + 0.5),
      );
      await go(beside, beside + const Offset(45, 0));
      expect(held(tester)?.lead.value, 'row 6');
      await probe.pump(60);
      expect(find.text('Copy'), findsNothing);
      await finger.up();
      await probe.pump(60);
      await tester.settleMotion();
      expect(probe.takeJumps(), isEmpty);
      expect(state.chosen, isEmpty);
    });

    testWidgets('a mouse drags by its button and opens the menu by the other, '
        '${nested.name}', (tester) async {
      await tester.pumpWidget(GlassTestApp(home: _Rows(nested)));
      final at = tester.getCenter(find.text('row 3'));
      final mouse = await tester.startGesture(
        at,
        kind: PointerDeviceKind.mouse,
      );
      await mouse.moveBy(const Offset(0, 6));
      await tester.pump(glassPumpStep);
      expect(held(tester)?.lead.value, 'row 3');
      await mouse.cancel();
      await tester.settleMotion();
      final other = await tester.startGesture(
        at,
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryButton,
      );
      for (var i = 0; i < 10; i++) {
        await other.moveBy(const Offset(0, 6));
        await tester.pump(glassPumpStep);
      }
      expect(held(tester), isNull);
      expect(find.text('Copy'), findsOneWidget);
      await other.up();
      await tester.settleMotion();
    });
  }

  testWidgets('the keys of a context menu open none while a mouse carries, and '
      'the drop is one', (tester) async {
    final selection = GlassListSelectionController<String>();
    addTearDown(selection.dispose);
    var items = ['a', 'b', 'c', 'd'];
    await tester.pumpWidget(
      GlassTestApp(
        home: StatefulBuilder(
          builder: (context, setState) => GlassListContextMenu<String>(
            menuBuilder: (context, ids) => [
              GlassMenuItem(title: 'Copy', onPressed: () {}),
            ],
            child: GlassListSelection<String>(
              controller: selection,
              ids: items,
              child: CustomScrollView(
                slivers: [
                  GlassSliverListSection(
                    ids: items,
                    itemCount: items.length,
                    itemBuilder: (context, i) =>
                        GlassListRow(title: Text(items[i])),
                    drag: GlassListDrag<String>(
                      onDrop: (drop) =>
                          setState(() => items = drop.into(items)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('b'), kind: PointerDeviceKind.mouse);
    await tester.settleMotion();
    Future<void> press(LogicalKeyboardKey key, {bool shift = false}) async {
      if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(key);
      if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.settleMotion();
    }

    await press(LogicalKeyboardKey.contextMenu);
    expect(find.text('Copy'), findsOneWidget, reason: 'the key is bound');
    await press(LogicalKeyboardKey.escape);
    expect(find.text('Copy'), findsNothing);

    final to = tester.getCenter(find.text('d'));
    final mouse = await tester.startGesture(
      tester.getCenter(find.text('b')),
      kind: PointerDeviceKind.mouse,
    );
    await mouse.moveBy(const Offset(0, 10));
    await tester.pump(glassPumpStep);
    await mouse.moveTo(to);
    await tester.pumpMotionFrames(20);
    await press(LogicalKeyboardKey.contextMenu);
    await press(LogicalKeyboardKey.f10, shift: true);
    expect(find.text('Copy'), findsNothing);
    await mouse.up();
    await tester.settleMotion();
    expect(items, ['a', 'c', 'd', 'b']);

    await press(LogicalKeyboardKey.contextMenu);
    expect(find.text('Copy'), findsOneWidget, reason: 'and is again');
  });

  testWidgets('a menu around nothing that can be lifted keeps its finger, '
      'which slides onto a row', (tester) async {
    final chosen = <String>[];
    await tester.pumpWidget(
      GlassTestApp(
        home: Align(
          alignment: const Alignment(0, -0.6),
          child: MotionDragSource<String>(
            item: 'thing',
            enabled: false,
            child: GlassContextMenu(
              menuChildren: [
                GlassMenuItem(title: 'Copy', onPressed: () => chosen.add('c')),
              ],
              child: const SizedBox(width: 200, height: 60, child: Text('it')),
            ),
          ),
        ),
      ),
    );
    final from = tester.getCenter(find.text('it'));
    final finger = await tester.startGesture(from);
    await tester.pumpMotionFrames(90);
    final to = tester.getCenter(find.text('Copy'));
    for (var i = 1; i <= 20; i++) {
      await finger.moveTo(Offset.lerp(from, to, i / 20)!);
      await tester.pump(glassPumpStep);
    }
    expect(held(tester), isNull);
    await finger.up();
    await tester.settleMotion();
    expect(chosen, ['c']);
  });

  // Where row 3 stands in its swipe actions.
  double swiped(WidgetTester tester) {
    final row = find.text('row 3').first;
    final actions = find.ancestor(
      of: row,
      matching: find.byType(GlassSwipeActions),
    );
    return tester.getTopLeft(row).dx - tester.getTopLeft(actions.first).dx;
  }

  // How a finger goes, how many frames it rests first, and what it means.
  final ways = <String, (int, List<Offset>, String)>{
    'quick across': (0, List.filled(12, const Offset(-8, 0)), 'swipe'),
    'quick along': (0, List.filled(12, const Offset(0, -8)), 'scroll'),
    'slow across': (0, List.filled(60, const Offset(-1.5, 0)), 'swipe'),
    'a rest, then across': (12, List.filled(12, const Offset(-8, 0)), 'swipe'),
    'a rest, then along': (12, List.filled(12, const Offset(0, -8)), 'scroll'),
    'aslant across': (0, List.filled(12, const Offset(-7, 4)), 'swipe'),
    'a hold that trembles, then across': (
      0,
      [
        for (var i = 0; i < 33; i++) Offset(i.isEven ? 1.5 : -1.5, 0),
        ...List.filled(12, const Offset(-8, 1)),
      ],
      'lift',
    ),
    'a hold, then across': (34, List.filled(12, const Offset(-8, 0)), 'lift'),
    'a hold, then along': (34, List.filled(12, const Offset(0, -8)), 'lift'),
    // Long enough for the menu to have closed.
    'a long hold, then across': (
      80,
      List.filled(60, const Offset(-3, 0)),
      'lift',
    ),
  };
  for (final nested in [
    _Nested.swipe,
    _Nested.menuInSwipe,
    _Nested.swipeInMenu,
  ]) {
    testWidgets('a row that swipes and lifts does the one the finger means, '
        '${nested.name}', (tester) async {
      for (final MapEntry(key: name, value: (rest, moves, means))
          in ways.entries) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(GlassTestApp(home: _Rows(nested)));
        await tester.settleMotion();
        final at = swiped(tester);
        final finger = await tester.startGesture(
          tester.getCenter(find.text('row 3')) + const Offset(100, 0),
        );
        await tester.pumpMotionFrames(rest);
        for (final by in moves) {
          await finger.moveBy(by);
          await tester.pump(glassPumpStep);
        }
        expect(
          [
            if (held(tester) != null) 'lift',
            if (swiped(tester) != at) 'swipe',
            if (scrolled(tester) != 0) 'scroll',
            if (find.text('Copy').evaluate().isNotEmpty) 'menu',
          ],
          [means],
          reason: name,
        );
        await finger.up();
        await tester.settleMotion();
      }
    });
  }
}
