import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'menu_stage.dart';

void main() {
  // An open menu whose entries the test changes under it.
  Future<ValueNotifier<List<GlassMenuEntry>>> open(
    WidgetTester tester,
    GlassMenuController controller,
    List<GlassMenuEntry> entries,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final rows = ValueNotifier(entries);
    addTearDown(rows.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: ValueListenableBuilder(
            valueListenable: rows,
            builder: (context, rows, _) => GlassMenuAnchor(
              controller: controller,
              menuChildren: rows,
              child: const SizedBox(width: 90, height: 44),
            ),
          ),
        ),
      ),
    );
    controller.open();
    await tester.settleMotion();
    return rows;
  }

  testWidgets('a submenu that leaves the menu while its card is open takes '
      'the card with it in that frame', (tester) async {
    final controller = GlassMenuController();
    final rows = await open(tester, controller, const [
      GlassMenuItem(title: 'Copy'),
      GlassSubmenu(
        title: 'More',
        children: [GlassMenuItem(title: 'Deep')],
      ),
    ]);
    await tester.tap(find.text('More'));
    await tester.settleMotion();
    expect(find.text('Deep'), findsOneWidget);

    rows.value = const [GlassMenuItem(title: 'Copy')];
    await tester.pump(glassPumpStep);
    expect(tester.takeException(), isNull);
    expect(find.text('Deep'), findsNothing);
    await tester.settleMotion();
    expect(menuLayerMotion(tester)!.cards, hasLength(1));
    await tester.tap(find.text('Copy'));
    await tester.settleMotion();
    expect(controller.isOpen, isFalse);
  });

  testWidgets('rows that come and go under an open menu are read as its rows '
      'in each frame', (tester) async {
    final controller = GlassMenuController();
    const copy = [GlassMenuItem(title: 'Copy')];
    final rows = await open(tester, controller, copy);
    for (final entries in [
      const <GlassMenuEntry>[],
      copy,
      const <GlassMenuEntry>[],
      copy,
    ]) {
      rows.value = List.of(entries);
      await tester.pump(glassPumpStep);
      expect(tester.takeException(), isNull);
      expect(
        find.semantics.byLabel('Copy').evaluate(),
        hasLength(entries.length),
      );
    }
    controller.close();
    await tester.pump(glassPumpStep);
    rows.value = const [];
    controller.open();
    await tester.pump(glassPumpStep);
    rows.value = copy;
    for (var i = 0; i < 5; i++) {
      await tester.pump(glassPumpStep);
      expect(tester.takeException(), isNull);
    }
    expect(find.semantics.byLabel('Copy').evaluate(), hasLength(1));
  });

  testWidgets('a row taken away while the highlight is on it says so once the '
      'build that took it is over', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final controller = GlassMenuController();
    var highlighted = false;
    var last = true;
    late StateSetter set;
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(highlighted ? 'lit' : 'dark'),
                  GlassMenuAnchor(
                    controller: controller,
                    menuChildren: [
                      const GlassMenuItem(title: 'Copy'),
                      if (last)
                        GlassMenuItem(
                          title: 'Paste',
                          onHighlightChanged: (value) =>
                              setState(() => highlighted = value),
                        ),
                    ],
                    child: const SizedBox(width: 90, height: 44),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    controller.open();
    await tester.settleMotion();
    final finger = await tester.startGesture(
      tester.getCenter(find.text('Paste')),
    );
    await tester.pumpMotionFrames(10);
    expect(find.text('lit'), findsOneWidget);
    set(() => last = false);
    await tester.pumpMotionFrames(2);
    expect(tester.takeException(), isNull);
    expect(find.text('dark'), findsOneWidget);
    await finger.up();
    await tester.settleMotion();
  });

  testWidgets('an arrow key right after Escape, in the frame that closes the '
      'menu, leaves the focus where it was', (tester) async {
    final control = FocusNode();
    addTearDown(control.dispose);
    final controller = GlassMenuController();
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        home: Column(
          children: [
            const SizedBox(height: 100),
            GlassButton(
              focusNode: control,
              onPressed: () {},
              child: const Text('Button'),
            ),
            GlassMenuAnchor(
              controller: controller,
              menuChildren: [
                for (var i = 0; i < 30; i++) GlassMenuItem(title: 'Row $i'),
              ],
              child: const SizedBox(width: 90, height: 44),
            ),
          ],
        ),
      ),
    );
    control.requestFocus();
    await tester.pump();
    controller.open();
    await tester.settleMotion();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    for (final key in [
      LogicalKeyboardKey.end,
      LogicalKeyboardKey.escape,
      LogicalKeyboardKey.arrowUp,
    ]) {
      await tester.sendKeyEvent(key);
    }
    await tester.settleMotion();
    expect(tester.takeException(), isNull);
    expect(menuLayerMotion(tester), isNull);
    expect(control.hasPrimaryFocus, isTrue);
  });

  testWidgets('a row pushed away from under the highlight loses it to the one '
      'that takes its place, and one given anew hears nothing', (tester) async {
    final heard = <String>[];
    GlassMenuItem item(String title) => GlassMenuItem(
      title: title,
      onHighlightChanged: (value) => heard.add('$title $value'),
    );
    final rows = await open(tester, GlassMenuController(), [
      item('Copy'),
      item('Paste'),
    ]);
    final finger = await tester.startGesture(
      tester.getCenter(find.text('Paste')),
    );
    await tester.pumpMotionFrames(10);
    expect(heard, ['Paste true']);
    rows.value = [item('Copy'), item('Paste')];
    await tester.pumpMotionFrames(3);
    expect(heard, ['Paste true']);
    rows.value = [item('Cut'), item('Copy'), item('Paste')];
    await tester.pumpMotionFrames(3);
    expect(heard, ['Paste true', 'Paste false', 'Copy true']);
    await finger.cancel();
    await tester.pumpMotionFrames(3);
    expect(heard.skip(3), ['Copy false']);
  });

  group('a free-form row keeps what it holds', () {
    for (final inSubmenu in [false, true]) {
      testWidgets('as rows come and go under it in '
          '${inSubmenu ? 'a submenu' : 'the menu'}', (tester) async {
        List<GlassMenuEntry> entries(int count) {
          final rows = [
            GlassMenuWidget(height: 60, builder: (_) => const _Counter()),
            for (var i = 0; i < count; i++) GlassMenuItem(title: 'Row $i'),
          ];
          return inSubmenu
              ? [GlassSubmenu(title: 'More', children: rows)]
              : rows;
        }

        final rows = await open(tester, GlassMenuController(), entries(3));
        if (inSubmenu) {
          await tester.tap(find.text('More'));
          await tester.settleMotion();
        }
        await tester.tap(find.text('0 taps'));
        await tester.pump(glassPumpStep);
        expect(find.text('1 taps'), findsOneWidget);
        for (final count in [6, 30, 2, 5]) {
          rows.value = entries(count);
          await tester.pump(glassPumpStep);
          expect(find.text('Row ${count - 1}'), findsOneWidget);
          for (var i = 0; i < 60; i++) {
            expect(find.text('1 taps'), findsOneWidget, reason: '$count, $i');
            await tester.pump(glassPumpStep);
          }
          await tester.settleMotion();
        }
      });
    }

    for (final (name, first, second) in [
      ('by its place among them', null, null),
      ('by its id', 'first', 'second'),
      ('beside another of its id', 'one', 'one'),
    ]) {
      testWidgets('$name, as rows come and go above it', (tester) async {
        List<GlassMenuEntry> entries(int count) => [
          for (var i = 0; i < count; i++) GlassMenuItem(title: 'Row $i'),
          GlassMenuWidget(
            id: first,
            height: 60,
            builder: (_) => const _Counter(),
          ),
          const GlassMenuItem(title: 'Last'),
          GlassMenuWidget(
            id: second,
            height: 60,
            builder: (_) => const _Counter(name: 'clicks'),
          ),
        ];
        final rows = await open(tester, GlassMenuController(), entries(0));
        await tester.tap(find.text('0 taps'));
        await tester.pump(glassPumpStep);
        for (final count in [1, 3, 0]) {
          rows.value = entries(count);
          for (var i = 0; i < 60; i++) {
            await tester.pump(glassPumpStep);
            expect(find.text('1 taps'), findsOneWidget, reason: '$count, $i');
            expect(find.text('0 clicks'), findsOneWidget);
          }
          await tester.settleMotion();
        }
      });
    }

    testWidgets('and its slider the finger, as the rows under it load', (
      tester,
    ) async {
      final loaded = Completer<List<GlassMenuEntry>>();
      final value = ValueNotifier<double>(0);
      addTearDown(value.dispose);
      await open(tester, GlassMenuController(), [
        GlassMenuWidget(
          height: 60,
          builder: (_) => ValueListenableBuilder(
            valueListenable: value,
            builder: (_, now, _) =>
                GlassSlider(value: now, onChanged: (now) => value.value = now),
          ),
        ),
        GlassMenuDeferred(() => loaded.future),
      ]);
      final slider = tester.getRect(find.byType(GlassSlider));
      final finger = await tester.startGesture(
        slider.centerLeft + const Offset(14, 0),
      );
      Future<double> drag() async {
        final from = value.value;
        for (var i = 0; i < 10; i++) {
          await finger.moveBy(const Offset(4, 0));
          await tester.pump(glassPumpStep);
        }
        return value.value - from;
      }

      await drag();
      final before = await drag();
      expect(before, greaterThan(0.05));
      loaded.complete([
        for (var i = 0; i < 4; i++) GlassMenuItem(title: 'Row $i'),
      ]);
      await tester.pump(glassPumpStep);
      await tester.pump(glassPumpStep);
      expect(find.text('Row 3'), findsOneWidget);
      expect(await drag(), moreOrLessEquals(before, epsilon: 0.01));
      await finger.up();
      await tester.settleMotion();
    });
  });

  testWidgets('a menu of a free-form row that says nothing opens for a screen '
      'reader', (tester) async {
    await open(tester, GlassMenuController(), [
      GlassMenuWidget(height: 44, builder: (_) => const SizedBox()),
    ]);
    expect(tester.takeException(), isNull);
  });

  // A disabled row is no target, whose zone stands where it ends up, but reads
  // where it is drawn: clear and cut to a small shape in the first frame.
  testWidgets('a disabled row alone in a menu is read from its first frame, '
      'also where a build turns the menu off', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final controller = GlassMenuController();
    final enabled = ValueNotifier(true);
    addTearDown(enabled.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: ValueListenableBuilder(
            valueListenable: enabled,
            builder: (context, enabled, _) => GlassContextMenu(
              controller: controller,
              enabled: enabled,
              menuChildren: const [
                GlassMenuItem(title: 'Copy', enabled: false),
              ],
              child: const SizedBox(width: 140, height: 70),
            ),
          ),
        ),
      ),
    );
    controller.open();
    await tester.pump();
    expect(menuLayerMotion(tester)!.progress, 0);
    expect(tester.takeException(), isNull);
    expect(find.semantics.byLabel('Copy').evaluate(), hasLength(1));
    await tester.settleMotion();

    enabled.value = false;
    for (var i = 0; i < 5; i++) {
      await tester.pump(glassPumpStep);
      expect(tester.takeException(), isNull);
    }
    expect(controller.isOpen, isFalse);
    await tester.settleMotion();
    expect(menuLayerMotion(tester), isNull);
  });

  group('a row that comes in above, in the frame after a touch or a key,', () {
    late List<String> ran;
    GlassMenuItem item(String title) =>
        GlassMenuItem(title: title, onPressed: () => ran.add(title));
    setUp(() => ran = []);

    testWidgets('leaves the choice with the row that was chosen', (
      tester,
    ) async {
      final rows = await open(tester, GlassMenuController(), [
        item('Copy'),
        item('Delete'),
        item('Share'),
      ]);
      await tester.tap(find.text('Share'));
      rows.value = [item('New'), item('Copy'), item('Delete'), item('Share')];
      await tester.settleMotion();
      expect(ran, ['Share']);
    });

    testWidgets('lets a chosen row that has gone act all the same', (
      tester,
    ) async {
      final rows = await open(tester, GlassMenuController(), [
        item('Copy'),
        item('Share'),
      ]);
      await tester.tap(find.text('Copy'));
      rows.value = [item('Share')];
      await tester.settleMotion();
      expect(ran, ['Copy']);
    });

    testWidgets('leaves the focus on its row', (tester) async {
      final rows = await open(tester, GlassMenuController(), [
        item('Copy'),
        item('Share'),
        item('Delete'),
      ]);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.settleMotion();
      rows.value = [item('New'), item('Copy'), item('Share'), item('Delete')];
      await tester.settleMotion();
      expect(menuLayerMotion(tester)!.highlighted, 2);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.settleMotion();
      expect(ran, ['Share']);
    });

    testWidgets('leaves an open card on its submenu, which goes back to where '
        'its row stands', (tester) async {
      final one = GlassSubmenu(title: 'One', children: [item('In one')]);
      final two = GlassSubmenu(title: 'Two', children: [item('In two')]);
      final rows = await open(tester, GlassMenuController(), [one, two]);
      await tester.tap(find.text('Two'));
      await tester.settleMotion();
      rows.value = [item('New'), one, two];
      await tester.settleMotion();
      expect(find.text('In two'), findsOneWidget);
      expect(find.text('In one'), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      final motion = menuLayerMotion(tester)!;
      final row = motion.layout.targets[2].rect;
      var last = motion.cards.last;
      while (motion.cards.length > 1) {
        last = motion.cards.last;
        await tester.pump(glassPumpStep);
      }
      expect(last.rect.center.dy, closeTo(row.center.dy, 2));

      rows.value = [
        item('New'),
        one,
        GlassSubmenu(title: 'Second', children: [item('In two')]),
      ];
      await tester.settleMotion();
      await tester.tap(find.text('Second'));
      await tester.settleMotion();
      rows.value = [item('New'), one, two];
      await tester.settleMotion();
      expect(
        find.text('In two'),
        findsOneWidget,
        reason: 'given another title in its place',
      );
    });
  });

  for (final (left, what) in [(20, 'scrolls less far'), (4, 'has room')]) {
    testWidgets('a menu scrolled to its end that loses rows and then $what '
        'takes a tap on the row it shows', (tester) async {
      final ran = <String>[];
      List<GlassMenuEntry> list(int count) => [
        for (var i = 0; i < count; i++)
          GlassMenuItem(title: 'Row $i', onPressed: () => ran.add('Row $i')),
      ];
      final rows = await open(tester, GlassMenuController(), list(30));
      final menu = menuLayerMotion(tester)!.menuRect;
      await tester.dragFrom(menu.center, const Offset(0, -2000));
      await tester.settleMotion();
      expect(find.text('Row 29').hitTestable(), findsOneWidget);
      rows.value = list(left);
      await tester.settleMotion();
      final shown = menuLayerMotion(tester)!.menuRect;
      final row = [
        for (var i = 0; i < left; i++)
          if (shown.contains(tester.getCenter(find.text('Row $i')))) 'Row $i',
      ][2];
      await tester.tapAt(tester.getCenter(find.text(row)));
      await tester.settleMotion();
      expect(ran, [row]);
    });
  }

  testWidgets('the "More" menu of a toolbar stays open with no row, as every '
      'item it holds turns into one without a row', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final custom = ValueNotifier(false);
    addTearDown(custom.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: ValueListenableBuilder(
          valueListenable: custom,
          builder: (context, custom, _) => GlassPageScaffold(
            toolbar: GlassToolbar(
              items: [
                for (var i = 0; i < 12; i++)
                  if (custom)
                    GlassBarItem.custom(
                      key: ValueKey(i),
                      child: const SizedBox(width: 60, height: 22),
                    )
                  else
                    GlassBarItem(
                      key: ValueKey(i),
                      icon: const SizedBox.square(dimension: 22),
                      semanticLabel: 'Item $i',
                      menuChildren: [GlassMenuItem(title: 'Row $i')],
                    ),
              ],
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    await tester.tap(find.bySemanticsLabel('More'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.settleMotion();
    await tester.tap(find.text('Item 11'));
    await tester.settleMotion();
    expect(find.text('Row 11'), findsOneWidget);

    custom.value = true;
    for (var i = 0; i < 60; i++) {
      await tester.pump(glassPumpStep);
      expect(tester.takeException(), isNull);
    }
    await tester.settleMotion();
    expect(find.text('Row 11'), findsNothing);
    expect(menuLayerMotion(tester)!.layout.elements, isEmpty);
    await tester.tapAt(const Offset(200, 300));
    await tester.settleMotion();
    expect(menuLayerMotion(tester), isNull);
  });

  testWidgets(
    'a bar item whose row in the "More" menu moves from under a finger '
    'is pressed no more',
    (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final states = [for (var i = 0; i < 12; i++) WidgetStatesController()];
      final order = ValueNotifier([for (var i = 0; i < 12; i++) i]);
      addTearDown(() {
        order.dispose();
        for (final controller in states) {
          controller.dispose();
        }
      });
      await tester.pumpWidget(
        GlassTestApp(
          home: ValueListenableBuilder(
            valueListenable: order,
            builder: (context, order, _) => GlassPageScaffold(
              toolbar: GlassToolbar(
                items: [
                  for (final i in order)
                    GlassBarItem(
                      key: ValueKey(i),
                      icon: const SizedBox.square(dimension: 22),
                      semanticLabel: 'Item $i',
                      statesController: states[i],
                      onPressed: () {},
                    ),
                ],
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      await tester.tap(find.bySemanticsLabel('More'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.settleMotion();
      final finger = await tester.startGesture(
        tester.getCenter(find.text('Item 10')),
      );
      await tester.pumpMotionFrames(10);
      expect(states[10].value, contains(WidgetState.pressed));
      order.value = [0, 1, 2, 3, 4, 5, 6, 7, 8, 11, 9, 10];
      await tester.pumpMotionFrames(10);
      expect(states[10].value, isNot(contains(WidgetState.pressed)));
      expect(states[9].value, contains(WidgetState.pressed));
      await finger.cancel();
      await tester.pumpMotionFrames(10);
      expect(states[9].value, isNot(contains(WidgetState.pressed)));
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('a menu whose row goes from under the finger that holds it '
      'takes the next touch, on a row or off the menu', (tester) async {
    for (final chooses in [true, false]) {
      final controller = GlassMenuController();
      final chosen = <String>[];
      List<GlassMenuEntry> entries(List<String> titles) => [
        for (final title in titles)
          GlassMenuItem(title: title, onPressed: () => chosen.add(title)),
      ];
      final rows = await open(
        tester,
        controller,
        entries(['Copy', 'Share', 'Rename']),
      );
      final finger = await tester.startGesture(
        tester.getCenter(find.text('Rename')),
      );
      await tester.pumpMotionFrames(4);
      rows.value = entries(['Copy', 'Share']);
      await tester.settleMotion();
      await finger.moveBy(const Offset(0, 200));
      await finger.up();
      await tester.settleMotion();
      expect(chosen, isEmpty);

      if (!controller.isOpen) controller.open();
      await tester.settleMotion();
      await tester.tapAt(
        chooses ? tester.getCenter(find.text('Copy')) : const Offset(200, 860),
        pointer: 50,
      );
      await tester.settleMotion();
      expect(chosen, [if (chooses) 'Copy']);
      expect(controller.isOpen, isFalse);
      await tester.pumpWidget(const SizedBox());
    }
  });
}

class const _Counter({final String name = 'taps'}) extends StatefulWidget {
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState() extends State<_Counter> {
  int _taps = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => setState(() => _taps++),
    child: Center(child: Text('$_taps ${widget.name}')),
  );
}
