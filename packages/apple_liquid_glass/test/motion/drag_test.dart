import 'dart:async' show unawaited;
import 'dart:ui' show Scene, SemanticsUpdate;

import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_home.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_session.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/drags.dart';

/// A card that counts its builds and the states made for it.
class const _Card(final String name, {super.key}) extends StatefulWidget {
  static final builds = <String, int>{};
  static final states = <String, int>{};

  static void reset() {
    builds.clear();
    states.clear();
  }

  @override
  State<_Card> createState() => _CardState();
}

class _CardState() extends State<_Card> {
  @override
  void initState() {
    super.initState();
    _Card.states.update(widget.name, (n) => n + 1, ifAbsent: () => 1);
  }

  @override
  Widget build(BuildContext context) {
    _Card.builds.update(widget.name, (n) => n + 1, ifAbsent: () => 1);
    return SizedBox(
      height: 60,
      child: Center(child: Text(widget.name)),
    );
  }
}

/// Columns of cards, each its own scroll view, side by side.
class const _Board(
  final Map<String, List<String>> columns, {
  final bool takes = true,
  final Set<MotionDragOperation> operations = const {.move},
  final List<String> Function(String item)? carries,
  final Widget Function(Widget board)? around,
}) extends StatefulWidget {
  @override
  State<_Board> createState() => _BoardState();
}

class _BoardState() extends State<_Board> {
  late final Map<String, List<String>> columns = {
    for (final MapEntry(:key, :value) in widget.columns.entries)
      key: List.of(value),
  };
  final drops = <(String, MotionDrop<String>)>[];
  final gone = <String>{};

  void change(VoidCallback change) => setState(change);

  Widget _column(String name) => Expanded(
    key: ValueKey(name),
    child: CustomScrollView(
      key: ValueKey('scroll $name'),
      slivers: [
        SliverMotionDragList<String>(
          items: columns[name]!,
          semanticLabel: name,
          operations: widget.operations,
          carries: widget.carries,
          itemBuilder: (context, item) => _Card(item, key: ValueKey(item)),
          onDrop: (drop) {
            drops.add((name, drop));
            if (!widget.takes) return;
            setState(() {
              for (final other in columns.keys) {
                columns[other] = drop.outOf(columns[other]!);
              }
              columns[name] = drop.into(columns[name]!);
            });
          },
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final board = Row(
      children: [
        for (final name in columns.keys)
          if (!gone.contains(name)) _column(name),
      ],
    );
    return widget.around?.call(board) ?? board;
  }
}

/// Where [name] is drawn on the screen.
Rect _drawn(WidgetTester tester, String name) =>
    tester.getRect(find.text(name));

Future<TestGesture> liftThing(
  WidgetTester tester,
  Finder finder, {
  PointerDeviceKind kind = PointerDeviceKind.touch,
}) async {
  final gesture = await tester.startGesture(
    tester.getCenter(finder),
    kind: kind,
  );
  for (var i = 0; i < 34; i++) {
    await tester.pump(dragFrame);
  }
  return gesture;
}

Future<void> carryThing(
  WidgetTester tester,
  TestGesture gesture,
  Offset to, {
  int steps = 20,
}) async {
  final from = await _at(gesture);
  for (var i = 1; i <= steps; i++) {
    await gesture.moveTo(Offset.lerp(from, to, i / steps)!);
    await tester.pump(dragFrame);
  }
  _last[gesture] = to;
}

final _last = Expando<Offset>();
Future<Offset> _at(TestGesture gesture) async =>
    _last[gesture] ??
    DragPlaces.of(
      TestWidgetsFlutterBinding.instance.platformDispatcher.views.first,
    ).held!.finger;

void main() {
  setUp(_Card.reset);

  testWidgets('a card goes from one column into another: it is the card itself '
      'that is carried, the others make room, and the data changes once', (
    tester,
  ) async {
    await tester.pumpWidget(
      dragApp(
        const _Board({
          'To do': ['a', 'b', 'c'],
          'Done': ['x', 'y'],
        }),
      ),
    );
    final board = tester.state<_BoardState>(find.byType(_Board));
    final gesture = await liftThing(tester, find.text('b'));
    expect(dragPlaces(tester).held, isNotNull);
    expect(_drawn(tester, 'b').center.dy, moreOrLessEquals(90, epsilon: 1));

    // Over the other column, between its two cards.
    await carryThing(tester, gesture, const Offset(600, 92));
    expect(_drawn(tester, 'c').center.dy, lessThan(100));
    await tester.pump(const Duration(milliseconds: 700));
    expect(_drawn(tester, 'c').center.dy, moreOrLessEquals(90, epsilon: 1));
    expect(_drawn(tester, 'x').center.dy, moreOrLessEquals(30, epsilon: 1));
    expect(_drawn(tester, 'y').center.dy, moreOrLessEquals(150, epsilon: 1));
    expect(board.drops, isEmpty);

    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
    expect(board.drops, hasLength(1));
    expect(board.columns, {
      'To do': ['a', 'c'],
      'Done': ['x', 'b', 'y'],
    });
    expect(find.text('b'), findsOneWidget);
    expect(_drawn(tester, 'b').center, const Offset(600, 90));
    expect(dragPlaces(tester).running, isEmpty);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  Future<_BoardState> board(
    WidgetTester tester, {
    bool takes = true,
    Map<String, List<String>> columns = const {
      'To do': ['a', 'b', 'c'],
      'Done': ['x', 'y'],
    },
    Set<MotionDragOperation> operations = const {.move},
    List<String> Function(String item)? carries,
    Widget Function(Widget board)? around,
  }) async {
    await tester.pumpWidget(
      dragApp(
        _Board(
          columns,
          takes: takes,
          operations: operations,
          carries: carries,
          around: around,
        ),
      ),
    );
    return tester.state<_BoardState>(find.byType(_Board));
  }

  void expectRest(WidgetTester tester) {
    expect(dragPlaces(tester).running, isEmpty);
    expect(tester.binding.hasScheduledFrame, isFalse);
    expect(tester.takeException(), isNull);
  }

  testWidgets('the carried card is not built again, and home again it has its '
      'state', (tester) async {
    await board(tester);
    final state = tester.state(find.widgetWithText(_Card, 'b'));
    final builds = Map.of(_Card.builds);
    final gesture = await liftThing(tester, find.text('b'));
    await carryThing(tester, gesture, const Offset(200, 400));
    await carryThing(tester, gesture, const Offset(200, 95));
    expect(_Card.builds, builds);
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
    expect(_Card.builds, builds);
    expect(tester.state(find.widgetWithText(_Card, 'b')), same(state));
    expectRest(tester);
  });

  testWidgets('let go over nothing it flies home at the speed of the finger', (
    tester,
  ) async {
    final state = await board(
      tester,
      around: (board) => Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: 600, height: 300, child: board),
      ),
    );
    final gesture = await liftThing(tester, find.text('b'));
    await carryThing(tester, gesture, const Offset(300, 420));
    // A flick on down.
    for (var i = 1; i <= 4; i++) {
      await gesture.moveTo(Offset(300, 420 + i * 16));
      await tester.pump(dragFrame);
    }
    final let = _drawn(tester, 'b').center;
    await gesture.up();
    await tester.pump(dragFrame);
    await tester.pump(dragFrame);
    expect(_drawn(tester, 'b').center.dy, greaterThan(let.dy));
    await tester.pumpAndSettle(dragFrame);
    expect(_drawn(tester, 'b').center, const Offset(150, 90));
    expect(state.drops, isEmpty);
    expectRest(tester);
  });

  testWidgets('a cancel of the system and Escape take it home', (tester) async {
    final state = await board(tester);
    for (final way in ['cancel', 'escape']) {
      final gesture = await liftThing(tester, find.text('a'));
      await carryThing(tester, gesture, const Offset(600, 92));
      if (way == 'cancel') {
        await gesture.cancel();
      } else {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      }
      await tester.pumpAndSettle(dragFrame);
      expect(state.drops, isEmpty, reason: way);
      expect(_drawn(tester, 'a').center, const Offset(200, 30), reason: way);
      if (way == 'escape') await gesture.up();
      await tester.pump(dragFrame);
      expectRest(tester);
      _last[gesture] = null;
    }
  });

  testWidgets('a quick finger scrolls, and a mouse lifts as it drags', (
    tester,
  ) async {
    await board(
      tester,
      columns: {
        'long': [for (var i = 0; i < 30; i++) 'row $i'],
      },
    );
    final finger = await tester.startGesture(const Offset(200, 300));
    await tester.pump(dragFrame);
    await finger.moveBy(const Offset(0, -60));
    await finger.moveBy(const Offset(0, -60));
    await tester.pump(dragFrame);
    expect(dragPlaces(tester).held, isNull);
    expect(_drawn(tester, 'row 5').center.dy, lessThan(330));
    await finger.up();
    await tester.pumpAndSettle(dragFrame);

    final mouse = await tester.startGesture(
      const Offset(200, 300),
      kind: PointerDeviceKind.mouse,
    );
    final row = tester
        .widgetList<_Card>(find.byType(_Card))
        .firstWhere(
          (card) => tester
              .getRect(find.byWidget(card))
              .contains(const Offset(200, 300)),
        )
        .name;
    final before = _drawn(tester, row).center;
    await mouse.moveBy(const Offset(0, 6));
    await tester.pump(dragFrame);
    expect(dragPlaces(tester).held, isNotNull);
    // It has come as far as the mouse.
    expect(_drawn(tester, row).center, before + const Offset(0, 6));
    await mouse.up();
    await tester.pumpAndSettle(dragFrame);
    expectRest(tester);
  });

  testWidgets(
    'it goes on as the list it came from leaves the tree, and drops',
    (
      tester,
    ) async {
      final state = await board(tester);
      final gesture = await liftThing(tester, find.text('b'));
      await carryThing(tester, gesture, const Offset(600, 92));
      state.change(() => state.gone.add('To do'));
      await tester.pump(dragFrame);
      await tester.pump(dragFrame);
      expect(dragPlaces(tester).held, isNotNull);
      await carryThing(tester, gesture, const Offset(600, 400));
      await gesture.up();
      await tester.pumpAndSettle(dragFrame);
      expect(state.columns['Done'], ['x', 'y', 'b']);
      expect(find.text('b'), findsOneWidget);
      expectRest(tester);
    },
  );

  testWidgets('it goes home as the list it is over leaves the tree', (
    tester,
  ) async {
    final state = await board(tester);
    final gesture = await liftThing(tester, find.text('b'));
    await carryThing(tester, gesture, const Offset(600, 92));
    state.change(() => state.gone.add('Done'));
    await tester.pumpAndSettle(dragFrame);
    // The other column is as wide as the screen now, and under the finger.
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
    expect(state.columns['To do'], ['a', 'b', 'c']);
    expect(_drawn(tester, 'b').center, const Offset(400, 90));
    expectRest(tester);
  });

  testWidgets('a card the app deletes under the finger is not brought back', (
    tester,
  ) async {
    final state = await board(tester);
    final gesture = await liftThing(tester, find.text('b'));
    await carryThing(tester, gesture, const Offset(600, 92));
    state.change(() => state.columns['To do'] = ['a', 'c']);
    await tester.pump(dragFrame);
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
    expect(state.drops, isEmpty);
    expect(find.text('b'), findsNothing);
    expectRest(tester);
  });

  testWidgets('a card the app does not take flies home once it has landed', (
    tester,
  ) async {
    final state = await board(tester, takes: false);
    final gesture = await liftThing(tester, find.text('b'));
    await carryThing(tester, gesture, const Offset(600, 92));
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
    expect(state.drops, hasLength(1));
    expect(find.text('b'), findsOneWidget);
    expect(_drawn(tester, 'b').center, const Offset(200, 90));
    expect(_drawn(tester, 'y').center.dy, 90);
    expectRest(tester);
  });

  testWidgets('a copy stays where it was, and goes only where there is none', (
    tester,
  ) async {
    final state = await board(tester, operations: const {.copy});
    var gesture = await liftThing(tester, find.text('b'));
    await carryThing(tester, gesture, const Offset(600, 92));
    expect(find.text('b'), findsWidgets);
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
    expect(state.columns, {
      'To do': ['a', 'b', 'c'],
      'Done': ['x', 'b', 'y'],
    });
    expect(state.drops.single.$2.operation, MotionDragOperation.copy);
    gesture = await liftThing(tester, find.text('b').first);
    await carryThing(tester, gesture, const Offset(600, 30));
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
    expect(state.drops, hasLength(1));
    expectRest(tester);
  });

  testWidgets('several go together and land one after the other', (
    tester,
  ) async {
    final state = await board(
      tester,
      carries: (item) => item == 'x' ? [item] : ['c', 'a'],
    );
    final gesture = await liftThing(tester, find.text('a'));
    expect(dragPlaces(tester).held!.items, ['a', 'c']);
    await carryThing(tester, gesture, const Offset(600, 92));
    await tester.pump(const Duration(milliseconds: 700));
    // One gap while they are held.
    expect(_drawn(tester, 'y').center.dy, moreOrLessEquals(150, epsilon: 1));
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
    expect(state.columns, {
      'To do': ['b'],
      'Done': ['x', 'a', 'c', 'y'],
    });
    expect(_drawn(tester, 'c').center, const Offset(600, 150));
    expectRest(tester);
  });

  testWidgets('those of the list keep its order whichever was picked up, and '
      'dropped where they lay they are no drop', (tester) async {
    // As a set of what was clicked has them.
    var chosen = ['4', '2'];
    final state = await board(
      tester,
      columns: const {
        'one': ['0', '1', '2', '3', '4', '5'],
        'two': ['x', 'y'],
      },
      carries: (_) => chosen,
    );
    var gesture = await liftThing(tester, find.text('3'));
    expect(dragPlaces(tester).held!.items, ['2', '3', '4']);
    expect(dragPlaces(tester).held!.lead.value, '3');
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
    expect(state.drops, isEmpty);

    // Things of another list stay where the app put them among the others.
    chosen = ['4', 'y', '2', 'x', '3'];
    gesture = await liftThing(tester, find.text('3'));
    await carryThing(tester, gesture, const Offset(200, 31));
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
    expect(state.columns, {
      'one': ['2', 'y', '3', 'x', '4', '0', '1', '5'],
      'two': <String>[],
    });
    expectRest(tester);
  });

  testWidgets('held at the end of a long column it scrolls it', (tester) async {
    final state = await board(
      tester,
      columns: {
        'one': ['a'],
        'long': [for (var i = 0; i < 40; i++) 'row $i'],
      },
    );
    final gesture = await liftThing(tester, find.text('a'));
    await carryThing(tester, gesture, const Offset(600, 590));
    await tester.pump(const Duration(seconds: 2));
    for (var i = 0; i < 200; i++) {
      await tester.pump(dragFrame);
    }
    expect(find.text('row 0'), findsNothing);
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
    expect(state.columns['one'], isEmpty);
    expect(state.columns['long']!.indexOf('a'), greaterThan(12));
    expectRest(tester);
  });

  testWidgets('a hold over a target opens a page, and the finger carries on '
      'there', (tester) async {
    final drops = <String>[];
    await tester.pumpWidget(
      dragApp(
        Builder(
          builder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const MotionDragSource<String>(
                item: 'photo',
                child: _Card('photo'),
              ),
              MotionDropTarget<String>(
                onSpringLoad: () => Navigator.of(context).push(
                  PageRouteBuilder<void>(
                    pageBuilder: (_, _, _) => MotionDropTarget<String>(
                      onDrop: (drop) => drops.addAll(drop.items),
                      child: const Center(child: Text('album')),
                    ),
                  ),
                ),
                child: const _Card('albums'),
              ),
            ],
          ),
        ),
      ),
    );
    final gesture = await liftThing(tester, find.text('photo'));
    await carryThing(tester, gesture, const Offset(400, 92));
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pumpAndSettle(dragFrame);
    expect(find.text('album'), findsOneWidget);
    expect(dragPlaces(tester).held, isNotNull);
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
    expect(drops, ['photo']);
    expectRest(tester);
  });

  testWidgets('a row in a list takes what is over its middle, and past it the '
      'rows part', (tester) async {
    final into = <String>[];
    final at = <int>[];
    await tester.pumpWidget(
      dragApp(
        CustomScrollView(
          slivers: [
            SliverMotionDragList<String>(
              items: const ['folder', 'b', 'c'],
              itemBuilder: (context, item) => item == 'folder'
                  ? MotionDropTarget<String>(
                      onDrop: (drop) => into.addAll(drop.items),
                      child: _Card(item),
                    )
                  : _Card(item),
              onDrop: (drop) => at.add(drop.index),
            ),
          ],
        ),
      ),
    );
    var gesture = await liftThing(tester, find.text('c'));
    await carryThing(tester, gesture, const Offset(400, 30));
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
    expect(into, ['c']);
    expect(at, isEmpty);
    gesture = await liftThing(tester, find.text('c'));
    await carryThing(tester, gesture, const Offset(400, 5));
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
    expect(into, ['c']);
    expect(at, [0]);
    expectRest(tester);
  });

  testWidgets('in a grid a folder takes what is over its middle, and at its '
      'sides the thing goes beside it', (tester) async {
    final into = <String>[];
    final at = <int>[];
    await tester.pumpWidget(
      dragApp(
        Align(
          alignment: Alignment.topLeft,
          child: MotionDragLayout<String>(
            items: const ['a', 'folder', 'c'],
            layoutBuilder: (context, children) => Row(children: children),
            itemBuilder: (context, item) {
              final tile = SizedBox.square(
                dimension: 100,
                child: Center(child: Text(item)),
              );
              return item == 'folder'
                  ? MotionDropTarget<String>(
                      onDrop: (drop) => into.addAll(drop.items),
                      child: tile,
                    )
                  : tile;
            },
            onDrop: (drop) => at.add(drop.index),
          ),
        ),
      ),
    );
    for (final (dx, index) in [(190.0, null), (150.0, null), (108.0, 1)]) {
      at.clear();
      into.clear();
      final gesture = await liftThing(tester, find.text('c'));
      await carryThing(tester, gesture, Offset(dx, 50));
      await gesture.up();
      await tester.pumpAndSettle(dragFrame);
      expect(into, [if (dx == 150) 'c'], reason: '$dx');
      expect(at, [?index], reason: '$dx');
    }
    expectRest(tester);
  });

  for (final direction in TextDirection.values) {
    testWidgets('a grid makes room at the cell it is over, ${direction.name}', (
      tester,
    ) async {
      var items = [for (var i = 0; i < 6; i++) '$i'];
      await tester.pumpWidget(
        dragApp(
          direction: direction,
          StatefulBuilder(
            builder: (context, setState) => Align(
              alignment: AlignmentDirectional.topStart,
              child: SizedBox(
                width: 300,
                child: MotionDragLayout<String>(
                  items: items,
                  itemBuilder: (context, item) => SizedBox.square(
                    dimension: 100,
                    child: Center(child: Text(item)),
                  ),
                  layoutBuilder: (context, children) =>
                      Wrap(children: children),
                  onDrop: (drop) => setState(() => items = drop.into(items)),
                ),
              ),
            ),
          ),
        ),
      );
      final to = _drawn(tester, '4').center;
      final gesture = await liftThing(tester, find.text('0'));
      await carryThing(tester, gesture, to);
      await gesture.up();
      await tester.pumpAndSettle(dragFrame);
      expect(items, ['1', '2', '3', '4', '0', '5']);
      expect(_drawn(tester, '0').center, to);
      expectRest(tester);
    });
  }

  testWidgets('moving over a list of 300 rows builds none of them', (
    tester,
  ) async {
    final state = await board(
      tester,
      columns: {
        'one': ['a'],
        'long': [for (var i = 0; i < 300; i++) 'row $i'],
      },
    );
    final gesture = await liftThing(tester, find.text('a'));
    await carryThing(tester, gesture, const Offset(500, 30));
    final builds = Map.of(_Card.builds);
    await carryThing(tester, gesture, const Offset(600, 520), steps: 60);
    await tester.pump(const Duration(milliseconds: 500));
    expect(_Card.builds, builds);
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
    expect(state.columns['long']!.indexOf('a'), greaterThan(6));
    expectRest(tester);
  });

  testWidgets('the keyboard picks up, moves, carries across, drops and gives '
      'up', (tester) async {
    final state = await board(tester);
    Future<void> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle(dragFrame);
    }

    await press(LogicalKeyboardKey.tab);
    await press(LogicalKeyboardKey.space);
    expect(dragPlaces(tester).held?.items, ['a']);
    await press(LogicalKeyboardKey.arrowDown);
    expect(_drawn(tester, 'b').center.dy, 30);
    expect(_drawn(tester, 'a').center.dy, moreOrLessEquals(90, epsilon: 1));
    await press(LogicalKeyboardKey.escape);
    expect(state.drops, isEmpty);
    expect(_drawn(tester, 'a').center.dy, 30);
    expectRest(tester);

    await press(LogicalKeyboardKey.space);
    await press(LogicalKeyboardKey.arrowDown);
    await press(LogicalKeyboardKey.arrowRight);
    await press(LogicalKeyboardKey.enter);
    expect(state.columns, {
      'To do': ['b', 'c'],
      'Done': ['x', 'a', 'y'],
    });
    expect(_drawn(tester, 'a').center, const Offset(600, 90));
    expectRest(tester);
    // The focus came along.
    await press(LogicalKeyboardKey.space);
    expect(dragPlaces(tester).held?.items, ['a']);
    await press(LogicalKeyboardKey.escape);
  });

  testWidgets('a screen reader is offered each place by its name', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final state = await board(tester);
    await tester.pump(dragFrame);
    Set<String?> offered(String card) => {
      for (final id
          in tester
                  .getSemantics(find.text(card))
                  .getSemanticsData()
                  .customSemanticsActionIds ??
              const <int>[])
        CustomSemanticsAction.getAction(id)!.label,
    };
    expect(offered('a'), {'Move down', 'Move to Done'});
    expect(offered('b'), {'Move up', 'Move down', 'Move to Done'});
    expect(offered('y'), {'Move up', 'Move to To do'});
    void perform(String card, String label) {
      final node = tester.getSemantics(find.text(card));
      node.owner!.performAction(
        node.id,
        SemanticsAction.customAction,
        CustomSemanticsAction.getIdentifier(
          CustomSemanticsAction(label: label),
        ),
      );
    }

    perform('b', 'Move to Done');
    await tester.pumpAndSettle(dragFrame);
    expect(state.columns, {
      'To do': ['a', 'c'],
      'Done': ['x', 'y', 'b'],
    });
    expect(offered('b'), {'Move up', 'Move to To do'});
    perform('b', 'Move up');
    await tester.pumpAndSettle(dragFrame);
    expect(state.columns['Done'], ['x', 'b', 'y']);
    expectRest(tester);
    semantics.dispose();
  });

  testWidgets('under Reduce Motion it fades to its place', (tester) async {
    final state = await board(
      tester,
      around: (board) => MotionTraitsOverride(reduceMotion: true, child: board),
    );
    final gesture = await liftThing(tester, find.text('b'));
    await carryThing(tester, gesture, const Offset(600, 92));
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
    expect(state.columns['Done'], ['x', 'b', 'y']);
    expect(_drawn(tester, 'b').center, const Offset(600, 90));
    expectRest(tester);
  });

  testWidgets('one on its way as Reduce Motion goes on lands where its place '
      'has moved to', (tester) async {
    final down = ValueNotifier<double>(0);
    addTearDown(down.dispose);
    addTearDown(
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
    await board(
      tester,
      around: (board) => ValueListenableBuilder(
        valueListenable: down,
        child: board,
        builder: (context, down, child) => Padding(
          padding: EdgeInsets.only(top: down),
          child: child,
        ),
      ),
    );
    final gesture = await liftThing(tester, find.text('b'));
    await carryThing(tester, gesture, const Offset(600, 92));
    await gesture.up();
    for (var i = 0; i < 12; i++) {
      await tester.pump(dragFrame);
    }
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    await tester.pump(dragFrame);
    down.value = 40;
    await tester.pump(dragFrame);
    // Built in both columns until it lands, and drawn as one.
    double height() => tester.getCenter(find.text('b').last).dy;
    var (at, frames) = (height(), 0);
    for (; dragPlaces(tester).running.isNotEmpty; frames++) {
      await tester.pump(dragFrame);
      final now = height();
      expect((now - at).abs(), lessThan(8), reason: 'frame $frames');
      at = now;
    }
    expect(frames, greaterThan(3));
    await tester.pumpAndSettle(dragFrame);
    expect(_drawn(tester, 'b').center, const Offset(600, 130));
    expectRest(tester);
  });

  for (final reduceMotion in [false, true]) {
    testWidgets('its row slides with those around it while the thing itself '
        '${reduceMotion ? 'fades in the hand' : 'goes into a tab'}', (
      tester,
    ) async {
      late _BoardState state;
      state = await board(
        tester,
        around: (board) => MotionTraitsOverride(
          reduceMotion: reduceMotion,
          child: Column(
            children: [
              Expanded(child: board),
              MotionDropTarget<String>(
                onDrop: (drop) => state.change(() {
                  state.columns['To do'] = ['a', 'c'];
                  state.columns['Done'] = ['x', 'b', 'y'];
                }),
                child: const SizedBox(
                  height: 80,
                  width: double.infinity,
                  child: Text('Done'),
                ),
              ),
            ],
          ),
        ),
      );
      final gesture = await liftThing(tester, find.text('b'));
      await carryThing(
        tester,
        gesture,
        reduceMotion
            ? const Offset(600, 92)
            : tester.getCenter(find.text('Done')),
      );
      await tester.pumpAndSettle(dragFrame);
      await gesture.up();
      for (var i = 0; i < 6; i++) {
        await tester.pump(dragFrame);
      }
      expect(state.columns['Done'], ['x', 'b', 'y']);
      // The column it came from keeps it until it has gone from the hand.
      double topOf(String name) => tester
          .getRect(
            find.descendant(
              of: find.byKey(const ValueKey('Done')),
              matching: find.text(name),
            ),
          )
          .top;
      expect(dragPlaces(tester).running, isNotEmpty);
      withSpring(
        Spring.smooth,
        () => state.change(() => state.columns['Done'] = ['b', 'y']),
      );
      var last = topOf('b');
      for (var i = 0; i < 40; i++) {
        await tester.pump(dragFrame);
        final top = topOf('b');
        expect(last - top, lessThan(20), reason: '$i');
        last = top;
      }
      await tester.pumpAndSettle(dragFrame);
      expect(_drawn(tester, 'b').center.dy, 30);
      expectRest(tester);
    });
  }

  for (final reduceMotion in [false, true]) {
    testWidgets('a thing that goes into a tab its list is in, and stays in the '
        'list, has its place there again and fades in from nothing'
        '${reduceMotion ? ', under Reduce Motion' : ''}', (tester) async {
      final state = await board(
        tester,
        around: (board) => MotionTraitsOverride(
          reduceMotion: reduceMotion,
          child: Column(
            children: [
              Expanded(child: board),
              MotionDropTarget<String>(
                onDrop: (_) {},
                child: const SizedBox(
                  height: 80,
                  width: double.infinity,
                  child: Text('tab'),
                ),
              ),
            ],
          ),
        ),
      );
      final gesture = await liftThing(tester, find.text('b'));
      await carryThing(tester, gesture, tester.getCenter(find.text('tab')));
      await tester.pumpAndSettle(dragFrame);
      final home = dragPlaces(tester).homes
          .firstWhere((home) => home.item == 'b')
          .box!;
      expect(home.size.height, 0);

      await gesture.up();
      final seen = <double>[];
      do {
        await tester.pump(dragFrame);
        if (home.size.height == 0 || home.away != null) continue;
        seen.add(home.fadesIn?.value ?? 1);
      } while (tester.binding.hasScheduledFrame);
      expect(seen.first, lessThan(0.05));
      for (var i = 1; i < seen.length; i++) {
        expect(seen[i] - seen[i - 1], inInclusiveRange(0, 0.3), reason: '$i');
      }
      expect(seen.last, 1);
      expect(state.columns['To do'], ['a', 'b', 'c']);
      expect(_drawn(tester, 'b').center.dy, 90);
      expectRest(tester);
    });
  }

  testWidgets('a finger plays the lift, each new place and the drop; a key '
      'plays nothing', (tester) async {
    final recorder = MotionHapticRecorder();
    await board(
      tester,
      around: (board) => MotionHapticScope(player: recorder, child: board),
    );
    final gesture = await liftThing(tester, find.text('b'));
    // The place it lay in is no new one.
    expect(recorder.played, [MotionHaptic.mediumImpact]);
    await carryThing(tester, gesture, const Offset(600, 100));
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
    final played = recorder.played;
    expect(played.first, MotionHaptic.mediumImpact);
    expect(played.where((haptic) => haptic == .mediumImpact), hasLength(1));
    expect(played.last, MotionHaptic.lightImpact);
    expect(played.where((haptic) => haptic == .selection), isNotEmpty);
    final before = played.length;
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle(dragFrame);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle(dragFrame);
    expect(recorder.played, hasLength(before));
  });

  testWidgets('at a hold it is lifted from where it is, and in the hand it is '
      'as far from the finger as it was', (tester) async {
    await board(tester);
    final before = _drawn(tester, 'b');
    final gesture = await tester.startGesture(
      before.center + const Offset(90, 20),
    );
    for (var i = 0; i < 40; i++) {
      await tester.pump(dragFrame);
      expect(_drawn(tester, 'b').center, before.center, reason: '$i');
      // Nor do the others close up behind it.
      expect(_drawn(tester, 'c').center.dy, 150, reason: '$i');
    }
    expect(dragPlaces(tester).held, isNotNull);
    await gesture.moveBy(const Offset(30, 7));
    await tester.pump(dragFrame);
    expect(_drawn(tester, 'b').center, before.center + const Offset(30, 7));
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
    expectRest(tester);
  });

  testWidgets('a thing in a list that is scrolled away goes on being carried, '
      'and a row out of view lands', (tester) async {
    final state = await board(
      tester,
      columns: {
        'long': [for (var i = 0; i < 60; i++) 'row $i'],
        'one': ['x'],
      },
    );
    final gesture = await liftThing(tester, find.text('row 2'));
    await carryThing(tester, gesture, const Offset(600, 300));
    tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position
        .jumpTo(2400);
    await tester.pumpAndSettle(dragFrame);
    expect(dragPlaces(tester).held, isNotNull);
    expect(find.text('row 3'), findsNothing);
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
    expect(state.columns['one'], ['x', 'row 2']);
    expect(state.columns['long'], hasLength(59));
    expectRest(tester);
  });

  testWidgets('what lands can be caught, and goes on from where it is', (
    tester,
  ) async {
    await board(tester);
    var gesture = await liftThing(tester, find.text('c'));
    await carryThing(tester, gesture, const Offset(330, 520));
    await gesture.up();
    // Down on its place while it is still on its way there.
    final from = _drawn(tester, 'c').center;
    gesture = await tester.startGesture(
      const Offset(200, 150),
      kind: PointerDeviceKind.mouse,
    );
    await gesture.moveBy(const Offset(0, 5));
    await tester.pump(dragFrame);
    expect(dragPlaces(tester).held, isNotNull);
    expect((_drawn(tester, 'c').center - from).distance, lessThan(40));
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
    expect(_drawn(tester, 'c').center, const Offset(200, 150));
    expectRest(tester);
  });

  testWidgets('a preview takes the place of the thing in the hand', (
    tester,
  ) async {
    await tester.pumpWidget(
      dragApp(
        Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 200,
            child: MotionDragSource<String>(
              item: 'a',
              previewBuilder: (context) => const Text('preview'),
              child: const _Card('a'),
            ),
          ),
        ),
      ),
    );
    final gesture = await liftThing(tester, find.text('a'));
    await carryThing(tester, gesture, const Offset(400, 300));
    expect(tester.getCenter(find.text('preview')), const Offset(400, 300));
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
    expect(find.text('preview'), findsNothing);
    expectRest(tester);
  });

  testWidgets('a target says that it would take a thing, and that it is over '
      'it; one that refuses says nothing', (tester) async {
    final phases = <String, MotionDropPhase>{};
    Widget target<T extends Object>(String name, {bool accepts = true}) =>
        MotionDropTarget<T>(
          onDrop: (_) {},
          accepts: (_) => accepts,
          builder: (context, phase, child) {
            phases[name] = phase;
            return child;
          },
          child: _Card(name),
        );
    await tester.pumpWidget(
      dragApp(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const MotionDragSource<String>(item: 'a', child: _Card('a')),
            target<String>('takes'),
            target<String>('refuses', accepts: false),
            target<int>('numbers'),
          ],
        ),
      ),
    );
    final gesture = await liftThing(tester, find.text('a'));
    await tester.pump(dragFrame);
    expect(phases, {
      'takes': MotionDropPhase.offered,
      'refuses': MotionDropPhase.idle,
      'numbers': MotionDropPhase.idle,
    });
    await carryThing(tester, gesture, const Offset(400, 90));
    expect(phases['takes'], MotionDropPhase.over);
    await carryThing(tester, gesture, const Offset(400, 150));
    expect(phases.values.toSet(), {
      MotionDropPhase.offered,
      MotionDropPhase.idle,
    });
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
    expect(phases.values.toSet(), {MotionDropPhase.idle});
    expectRest(tester);
  });

  testWidgets('a barrier over a place keeps a drop from it', (tester) async {
    final state = await board(tester);
    final context = tester.element(find.byType(_Board));
    final gesture = await liftThing(tester, find.text('b'));
    await carryThing(tester, gesture, const Offset(600, 92));
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        pageBuilder: (_, _, _) => const Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(height: 100, child: Text('sheet')),
        ),
        barrierColor: const Color(0x55000000),
      ),
    );
    await tester.pumpAndSettle(dragFrame);
    expect(dragPlaces(tester).held, isNotNull);
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
    expect(state.drops, isEmpty);
    expect(state.columns['To do'], ['a', 'b', 'c']);
    expectRest(tester);
  });

  testWidgets('a drop into a column that scrolls sideways lands in a row that '
      'scrolls', (tester) async {
    // A board wider than the view scrolls sideways at its end.
    final columns = {
      for (var i = 0; i < 6; i++) 'c$i': ['$i a', '$i b'],
    };
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final state = await board(
      tester,
      columns: columns,
      around: (board) => SingleChildScrollView(
        controller: scroll,
        scrollDirection: Axis.horizontal,
        child: SizedBox(width: 1800, height: 600, child: board),
      ),
    );
    final gesture = await liftThing(tester, find.text('0 a'));
    await carryThing(tester, gesture, const Offset(790, 200));
    for (var i = 0; i < 160; i++) {
      await tester.pump(dragFrame);
    }
    expect(scroll.offset, scroll.position.maxScrollExtent);
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
    expect(state.columns['c5'], ['5 a', '5 b', '0 a']);
    expectRest(tester);
  });

  testWidgets('a frame of a drag over nothing new builds and paints nothing', (
    tester,
  ) async {
    await board(tester);
    final gesture = await liftThing(tester, find.text('b'));
    await carryThing(tester, gesture, const Offset(200, 300));
    for (var i = 0; i < 60; i++) {
      await tester.pump(dragFrame);
    }
    final built = <Element>[];
    final painted = <RenderObject>[];
    debugOnRebuildDirtyWidget = (element, _) => built.add(element);
    debugOnProfilePaint = painted.add;
    addTearDown(() {
      debugOnRebuildDirtyWidget = null;
      debugOnProfilePaint = null;
    });
    for (var i = 1; i <= 10; i++) {
      await gesture.moveTo(Offset(200, 300 + i.toDouble()));
      await tester.pump(dragFrame);
    }
    debugOnRebuildDirtyWidget = null;
    debugOnProfilePaint = null;
    expect(built, isEmpty);
    expect(painted, isEmpty);
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
  });

  testWidgets('each view has drags of its own', (tester) async {
    final other = _OtherView(tester.view);
    addTearDown(other.dispose);
    final heard = <String>[];
    Widget page(String name) => dragApp(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MotionDragSource<String>(item: name, child: _Card(name)),
          MotionDropTarget<String>(
            onDrop: (drop) => heard.add('$name took ${drop.items.single}'),
            child: _Card('$name target'),
          ),
        ],
      ),
    );
    await tester.pumpWidget(
      wrapWithView: false,
      ViewCollection(
        views: [
          View(view: tester.view, child: page('one')),
          View(view: other, child: page('two')),
        ],
      ),
    );
    expect(DragPlaces.of(tester.view).sites, hasLength(1));
    expect(DragPlaces.of(other).sites, hasLength(1));
    final gesture = await liftThing(tester, find.text('one'));
    expect(DragPlaces.of(tester.view).held, isNotNull);
    expect(DragPlaces.of(other).held, isNull);
    await carryThing(tester, gesture, const Offset(400, 90));
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
    expect(heard, ['one took one']);
    expectRest(tester);
  });

  testWidgets('a drag of the keyboard ends as the focus goes elsewhere', (
    tester,
  ) async {
    final other = FocusNode();
    addTearDown(other.dispose);
    await tester.pumpWidget(
      dragApp(
        Column(
          children: [
            const Expanded(
              child: _Board({
                'one': ['a', 'b'],
                'two': ['c'],
              }),
            ),
            Focus(focusNode: other, child: const SizedBox(height: 20)),
          ],
        ),
      ),
    );
    dragPlaces(tester).homes.first.takeFocus();
    await tester.pump(dragFrame);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump(dragFrame);
    expect(dragPlaces(tester).held, isNotNull);
    other.requestFocus();
    await tester.pumpAndSettle();
    expect(dragPlaces(tester).running, isEmpty);
    expect(other.hasFocus, isTrue);
  });

  testWidgets('the Escape that ends a drag closes nothing around it', (
    tester,
  ) async {
    var closed = 0;
    await tester.pumpWidget(
      dragApp(
        CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () => closed++,
          },
          child: const Focus(
            autofocus: true,
            child: _Board({
              'one': ['a', 'b'],
            }),
          ),
        ),
      ),
    );
    await tester.pump(dragFrame);
    final gesture = await liftThing(tester, find.text('a'));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(dragPlaces(tester).held, isNull);
    expect(closed, 0);
    await gesture.up();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(closed, 1);
  });

  for (final ofList in [true, false]) {
    testWidgets('a thing the app replaces by an equal one under the finger is '
        'dropped as it is now, from a ${ofList ? 'list' : 'source'}', (
      tester,
    ) async {
      var one = const [_Task(1, 'old'), _Task(2, 'other')];
      var two = const [_Task(3, 'third')];
      late StateSetter change;
      Widget row(BuildContext context, _Task task) =>
          SizedBox(height: 60, child: Text(task.name));
      await tester.pumpWidget(
        dragApp(
          StatefulBuilder(
            builder: (context, setState) {
              change = setState;
              return Row(
                children: [
                  Expanded(
                    child: ofList
                        ? CustomScrollView(
                            slivers: [
                              SliverMotionDragList<_Task>(
                                items: one,
                                itemBuilder: row,
                                onDrop: (_) {},
                              ),
                            ],
                          )
                        : Column(
                            children: [
                              for (final task in one)
                                MotionDragSource<_Task>(
                                  item: task,
                                  child: row(context, task),
                                ),
                            ],
                          ),
                  ),
                  Expanded(
                    child: CustomScrollView(
                      slivers: [
                        SliverMotionDragList<_Task>(
                          items: two,
                          itemBuilder: row,
                          onDrop: (drop) => setState(() {
                            one = drop.outOf(one);
                            two = drop.into(two);
                          }),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      );
      final gesture = await liftThing(tester, find.text('old'));
      change(() => one = const [_Task(1, 'new'), _Task(2, 'other')]);
      await tester.pump(dragFrame);
      expect(find.text('new'), findsOneWidget);
      await carryThing(tester, gesture, const Offset(600, 100));
      await gesture.up();
      await tester.pumpAndSettle(dragFrame);
      expect([for (final task in two) task.name], contains('new'));
      expect(find.text('old'), findsNothing);
      expectRest(tester);
    });
  }

  testWidgets('what is selected in two lists gathers in the hand, and stays '
      'there as the lists are built', (tester) async {
    await tester.pumpWidget(
      dragApp(
        _Board(const {
          'one': ['a', 'b'],
          'two': ['c', 'd'],
          'three': [],
        }, carries: (_) => ['a', 'c']),
      ),
    );
    final state = tester.state<_BoardState>(find.byType(_Board));
    final gesture = await liftThing(tester, find.text('a'));
    expect(dragPlaces(tester).held!.carried, hasLength(2));
    await tester.pump(const Duration(seconds: 1));
    expect(
      _drawn(tester, 'd').top,
      lessThan(60),
      reason: 'the second list closes up too',
    );
    state.change(() {});
    await tester.pump(dragFrame);
    await carryThing(tester, gesture, const Offset(700, 100));
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
    expect(state.columns, {
      'one': ['b'],
      'two': ['d'],
      'three': ['a', 'c'],
    });
    expectRest(tester);
  });

  testWidgets('what is selected in two lists goes home to each', (
    tester,
  ) async {
    await tester.pumpWidget(
      dragApp(
        _Board(const {
          'one': ['a', 'b'],
          'two': ['c', 'd'],
        }, carries: (_) => ['a', 'c']),
      ),
    );
    final before = [_drawn(tester, 'a'), _drawn(tester, 'c')];
    final gesture = await liftThing(tester, find.text('a'));
    await carryThing(tester, gesture, const Offset(300, 500));
    await gesture.cancel();
    await tester.pumpAndSettle(dragFrame);
    expect([_drawn(tester, 'a'), _drawn(tester, 'c')], before);
    expectRest(tester);
  });

  testWidgets('a mouse drops with the button that lifted, whatever other is '
      'down', (tester) async {
    await tester.pumpWidget(
      dragApp(
        const _Board({
          'one': ['a', 'b'],
          'two': ['c'],
        }),
      ),
    );
    final state = tester.state<_BoardState>(find.byType(_Board));
    final mouse = await tester.createGesture(
      pointer: 77,
      kind: PointerDeviceKind.mouse,
    );
    await mouse.down(tester.getCenter(find.text('a')));
    await mouse.moveBy(const Offset(30, 0));
    await carryThing(tester, mouse, const Offset(600, 20));
    await tester.sendEventToBinding(
      const PointerMoveEvent(
        pointer: 77,
        kind: PointerDeviceKind.mouse,
        position: Offset(600, 20),
        buttons: kSecondaryButton,
      ),
    );
    expect(dragPlaces(tester).held, isNull);
    expect(state.columns['two'], ['a', 'c']);
    await mouse.up();
    await tester.pumpAndSettle(dragFrame);
    expectRest(tester);
  });

  for (final nested in [false, true]) {
    testWidgets('a thing let go over a page that covers its place fades there'
        '${nested ? ', from a navigator in the page' : ''}', (tester) async {
      const board = _Board({
        'one': ['a', 'b'],
      });
      await tester.pumpWidget(
        dragApp(
          nested
              ? Navigator(
                  onGenerateRoute: (_) => PageRouteBuilder<void>(
                    transitionDuration: Duration.zero,
                    pageBuilder: (_, _, _) => board,
                  ),
                )
              : board,
        ),
      );
      final gesture = await liftThing(tester, find.text('a'));
      unawaited(
        Navigator.of(
          tester.element(find.byType(_Board)),
          rootNavigator: true,
        ).push(
          PageRouteBuilder<void>(
            transitionDuration: Duration.zero,
            // As an alert, under which all goes on.
            opaque: !nested,
            pageBuilder: (_, _, _) => const SizedBox.expand(),
          ),
        ),
      );
      await tester.pump(dragFrame);
      await carryThing(tester, gesture, const Offset(500, 500));
      await gesture.up();
      final motion = dragPlaces(tester).running.single.lead.motion;
      await tester.pump(dragFrame);
      expect(
        motion.frame.target.center.dx,
        moreOrLessEquals(500, epsilon: 120),
      );
      while (dragPlaces(tester).running.isNotEmpty) {
        await tester.pump(dragFrame);
      }
      expect(motion.presence.value, lessThan(0.01));
    });
  }

  testWidgets('dropped into a place that shows no row of it, the focus goes to '
      'the row next to where it was', (tester) async {
    var items = ['a', 'b', 'c'];
    await tester.pumpWidget(
      dragApp(
        StatefulBuilder(
          builder: (context, setState) => Column(
            children: [
              Expanded(
                child: CustomScrollView(
                  slivers: [
                    SliverMotionDragList<String>(
                      items: items,
                      itemBuilder: (context, item) => _Card(item),
                      onDrop: (drop) =>
                          setState(() => items = drop.into(items)),
                    ),
                  ],
                ),
              ),
              MotionDropTarget<String>(
                onDrop: (drop) => setState(() => items = drop.outOf(items)),
                child: const SizedBox(height: 50, width: 400),
              ),
            ],
          ),
        ),
      ),
    );
    dragPlaces(tester).homes.firstWhere((home) => home.item == 'b').takeFocus();
    await tester.pump(dragFrame);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump(dragFrame);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump(dragFrame);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle(dragFrame);
    expect(items, ['a', 'c']);
    final focused = FocusManager.instance.primaryFocus!.context!;
    expect(focused.findAncestorStateOfType<DragHomeState>()?.item, 'c');
  });

  for (final announces in [true, false]) {
    testWidgets('a screen reader hears what a drag does, '
        '${announces ? 'announced' : 'from a live region'}', (tester) async {
      final semantics = tester.ensureSemantics();
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(supportsAnnounce: announces);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await board(tester);
      String? live;
      // What was said since the last time.
      List<String> said() {
        if (announces) {
          return [for (final a in tester.takeAnnouncements()) a.message];
        }
        final now = find
            .byWidgetPredicate(
              (w) => w is Semantics && (w.properties.liveRegion ?? false),
            )
            .evaluate()
            .map((e) => (e.widget as Semantics).properties.label)
            .firstOrNull;
        if (now == live) return const [];
        live = now;
        return [?now];
      }

      dragPlaces(tester).homes
          .firstWhere((home) => home.item == 'a')
          .takeFocus();
      await tester.pump(dragFrame);
      Future<List<String>> press(LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await tester.pump(dragFrame);
        await tester.pump(dragFrame);
        return said();
      }

      expect(await press(LogicalKeyboardKey.space), ['Picked up']);
      expect(await press(LogicalKeyboardKey.arrowDown), [
        'To do, position 2 of 3',
      ]);
      final across = await press(LogicalKeyboardKey.arrowRight);
      expect(across.last, startsWith('Done, position '));
      expect(await press(LogicalKeyboardKey.escape), ['Put back']);
      await tester.pumpAndSettle(dragFrame);
      said();
      await press(LogicalKeyboardKey.space);
      await press(LogicalKeyboardKey.arrowDown);
      expect(await press(LogicalKeyboardKey.space), [
        'Moved to To do, position 2 of 3',
      ]);
      await tester.pumpAndSettle(dragFrame);
      semantics.dispose();
    });
  }

  testWidgets('where the system takes no announcement a live region says where '
      'an action moved the thing, and goes', (tester) async {
    final semantics = tester.ensureSemantics();
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures();
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await board(tester);
    await tester.pump(dragFrame);
    Iterable<String?> live() => find
        .byWidgetPredicate(
          (w) => w is Semantics && (w.properties.liveRegion ?? false),
        )
        .evaluate()
        .map((e) => (e.widget as Semantics).properties.label);
    for (final (label, told) in [
      ('Move down', 'Moved, position 2 of 3'),
      ('Move to Done', startsWith('Moved to Done')),
    ]) {
      final node = tester.getSemantics(find.text('a'));
      node.owner!.performAction(
        node.id,
        SemanticsAction.customAction,
        CustomSemanticsAction.getIdentifier(
          CustomSemanticsAction(label: label),
        ),
      );
      await tester.pump(dragFrame);
      await tester.pump(dragFrame);
      expect(live(), [told]);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle(dragFrame);
      expect(live(), isEmpty);
    }
    semantics.dispose();
  });

  testWidgets('an action of a screen reader says where the thing went, and the '
      'reader goes on from there', (tester) async {
    final semantics = tester.ensureSemantics();
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(supportsAnnounce: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final focused = <int>[];
    final said = <String>[];
    tester.binding.defaultBinaryMessenger.setMockDecodedMessageHandler<Object?>(
      SystemChannels.accessibility,
      (message) async {
        switch (message) {
          case {'type': 'focus', 'nodeId': final int node}:
            focused.add(node);
          case {'type': 'announce', 'data': {'message': final String text}}:
            said.add(text);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
            SystemChannels.accessibility,
            null,
          ),
    );
    await board(tester);
    await tester.pump(dragFrame);
    void perform(String card, String label) {
      final node = tester.getSemantics(find.text(card));
      node.owner!.performAction(
        node.id,
        SemanticsAction.customAction,
        CustomSemanticsAction.getIdentifier(
          CustomSemanticsAction(label: label),
        ),
      );
    }

    perform('b', 'Move to Done');
    await tester.pumpAndSettle(dragFrame);
    expect(focused, [tester.getSemantics(find.text('b')).id]);
    expect(said, ['Moved to Done, position 3 of 3']);
    perform('b', 'Move up');
    await tester.pumpAndSettle(dragFrame);
    expect(said.last, 'Moved, position 2 of 3');
    semantics.dispose();
  });

  testWidgets('where the system takes no announcement an action that moves a '
      'thing in its list says so from a live region, and takes it back', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures();
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await board(tester);
    await tester.pump(dragFrame);
    final node = tester.getSemantics(find.text('b'));
    node.owner!.performAction(
      node.id,
      SemanticsAction.customAction,
      CustomSemanticsAction.getIdentifier(
        const CustomSemanticsAction(label: 'Move up'),
      ),
    );
    await tester.pump(dragFrame);
    final said = find.semantics.byLabel('Moved, position 1 of 3');
    expect(said, findsOne);
    expect(said.evaluate().single.flagsCollection.isLiveRegion, isTrue);
    expect(tester.takeAnnouncements(), isEmpty);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle(dragFrame);
    expect(said, findsNothing);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('where the system takes no announcement the same words about '
      'another thing are said again', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures();
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await board(tester);
    await tester.pump(dragFrame);
    // A reader says a live region as it comes or its label changes, by its
    // node.
    Future<int> saidOfDown(String card) async {
      final node = tester.getSemantics(find.text(card));
      node.owner!.performAction(
        node.id,
        SemanticsAction.customAction,
        CustomSemanticsAction.getIdentifier(
          const CustomSemanticsAction(label: 'Move down'),
        ),
      );
      await tester.pump(dragFrame);
      await tester.pump(const Duration(milliseconds: 500));
      return find.semantics
          .byLabel('Moved, position 3 of 3')
          .evaluate()
          .single
          .id;
    }

    final first = await saidOfDown('b');
    expect(await saidOfDown('c'), isNot(first));
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pumpAndSettle(dragFrame);
    expect(find.semantics.byLabel('Moved, position 3 of 3'), findsNothing);
  });

  testWidgets('a place that comes under the finger in the frame of its last '
      'move is found', (tester) async {
    late StateSetter change;
    var above = 0.0;
    final phases = <MotionDropPhase>[];
    await tester.pumpWidget(
      dragApp(
        StatefulBuilder(
          builder: (context, setState) {
            change = setState;
            return Column(
              children: [
                const MotionDragSource<String>(item: 'a', child: _Card('a')),
                SizedBox(height: above),
                MotionDropTarget<String>(
                  onDrop: (_) {},
                  builder: (context, phase, child) {
                    phases.add(phase);
                    return child;
                  },
                  child: const SizedBox(height: 60, width: 400),
                ),
              ],
            );
          },
        ),
      ),
    );
    final gesture = await liftThing(tester, find.text('a'));
    await carryThing(tester, gesture, const Offset(400, 300));
    await tester.pumpAndSettle(dragFrame);
    expect(phases.last, MotionDropPhase.offered);
    await gesture.moveTo(const Offset(400, 301));
    change(() => above = 220);
    await tester.pumpAndSettle(dragFrame);
    expect(phases.last, MotionDropPhase.over);
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
  });

  testWidgets('a thing at rest is no layer and no semantics node more than '
      'without a drag, and a list has one set of keys', (tester) async {
    final semantics = tester.ensureSemantics();
    Future<(int layers, int nodes, int shortcuts)> count(Widget list) async {
      await tester.pumpWidget(
        dragApp(CustomScrollView(slivers: [list])),
      );
      await tester.pump(dragFrame);
      var layers = 0;
      void layer(Layer? at) {
        if (at == null) return;
        layers++;
        if (at is! ContainerLayer) return;
        for (var c = at.firstChild; c != null; c = c.nextSibling) {
          layer(c);
        }
      }

      var nodes = 0;
      bool node(SemanticsNode at) {
        nodes++;
        at.visitChildren(node);
        return true;
      }

      final view = tester.binding.renderViews.single;
      layer(view.debugLayer);
      node(view.owner!.semanticsOwner!.rootSemanticsNode!);
      return (layers, nodes, find.byType(Shortcuts).evaluate().length);
    }

    final items = [for (var i = 0; i < 8; i++) '$i'];
    final (layers, nodes, _) = await count(
      SliverMotionList(
        ids: items,
        itemBuilder: (context, id) => _Card(id),
      ),
    );
    Future<(int, int, int)> drags(int length) => count(
      SliverMotionDragList<String>(
        items: items.sublist(0, length),
        itemBuilder: (context, item) => _Card(item),
      ),
    );
    final (dragLayers, dragNodes, keys) = await drags(8);
    expect((dragLayers, dragNodes), (layers, nodes));
    final (_, _, fewer) = await drags(4);
    // The keys that pick up are the list's, and a row binds none.
    expect(keys, fewer);
    semantics.dispose();
  });

  testWidgets('a thing the app itself puts into the list it is held over shows '
      'there', (tester) async {
    await tester.pumpWidget(
      dragApp(
        const _Board({
          'one': ['a', 'b'],
          'two': ['x', 'y'],
        }),
      ),
    );
    final board = tester.state<_BoardState>(find.byType(_Board));
    final gesture = await liftThing(tester, find.text('a'));
    await carryThing(tester, gesture, const Offset(600, 60));
    board.change(() {
      board.columns['one'] = ['b'];
      board.columns['two'] = ['x', 'a', 'y'];
    });
    await tester.pumpAndSettle(dragFrame);
    expect(find.text('a').hitTestable(), findsOneWidget);
    expect(_drawn(tester, 'a').top - _drawn(tester, 'x').top, 60);
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
    expect(find.text('a').hitTestable(), findsOneWidget);
    expect(board.drops, isEmpty);
    expectRest(tester);
  });

  testWidgets(
    'a list that grows by a screen before the gap in the frame of the '
    'drop has the thing out of view',
    (tester) async {
      late List<String> two;
      var one = ['a', 'b'];
      two = ['x', 'y'];
      await tester.pumpWidget(
        dragApp(
          StatefulBuilder(
            builder: (context, setState) => Row(
              children: [
                for (final (items, onDrop) in [
                  (one, (MotionDrop<String> drop) {}),
                  (
                    two,
                    (MotionDrop<String> drop) => setState(() {
                      one = drop.outOf(one);
                      two = [
                        for (var i = 0; i < 30; i++) 'new $i',
                        ...drop.into(two),
                      ];
                    }),
                  ),
                ])
                  Expanded(
                    child: CustomScrollView(
                      slivers: [
                        SliverMotionDragList<String>(
                          items: items,
                          itemBuilder: (context, item) =>
                              _Card(item, key: ValueKey(item)),
                          onDrop: onDrop,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      final gesture = await liftThing(tester, find.text('a'));
      await carryThing(tester, gesture, const Offset(600, 60));
      await gesture.up();
      await tester.pumpAndSettle(dragFrame);
      expect(two.indexOf('a'), 31);
      expect(find.text('a').hitTestable(), findsNothing);
      expect(_drawn(tester, 'new 0').top, lessThan(60));
      expectRest(tester);
    },
  );

  group('a list that its key moves in the tree', () {
    // Where the second list is: beside the first, further down, or in another
    // view.
    late String at;
    late bool takes;
    late StateSetter change;
    late List<String> one;
    late List<String> two;
    late _OtherView other;
    final key = GlobalKey();

    Future<TestGesture> holdOver(WidgetTester tester) async {
      other = _OtherView(tester.view);
      addTearDown(other.dispose);
      (at, takes, one, two) = ('beside', true, ['a', 'b'], ['x', 'y']);
      Widget list(List<String> items, ValueChanged<MotionDrop<String>> onDrop) {
        return CustomScrollView(
          slivers: [
            SliverMotionDragList<String>(
              items: items,
              itemBuilder: (context, item) => _Card(item, key: ValueKey(item)),
              onDrop: onDrop,
            ),
          ],
        );
      }

      await tester.pumpWidget(
        wrapWithView: false,
        StatefulBuilder(
          builder: (context, setState) {
            change = setState;
            final second = KeyedSubtree(
              key: key,
              child: list(
                two,
                (drop) => setState(() {
                  at = 'down';
                  if (!takes) return;
                  (one, two) = (drop.outOf(one), drop.into(two));
                }),
              ),
            );
            return ViewCollection(
              views: [
                View(
                  view: tester.view,
                  child: dragApp(
                    Row(
                      children: [
                        Expanded(child: list(one, (_) {})),
                        Expanded(
                          child: switch (at) {
                            'beside' => second,
                            'down' => Padding(
                              padding: const EdgeInsets.only(top: 300),
                              child: second,
                            ),
                            _ => const SizedBox(),
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                View(
                  view: other,
                  child: dragApp(at == 'away' ? second : const SizedBox()),
                ),
              ],
            );
          },
        ),
      );
      final gesture = await liftThing(tester, find.text('a'));
      await carryThing(tester, gesture, const Offset(600, 60));
      await tester.pump(const Duration(seconds: 1));
      expect(_drawn(tester, 'y').top - _drawn(tester, 'x').top, 120);
      return gesture;
    }

    for (final to in ['down', 'away']) {
      testWidgets('from under the finger closes up, $to', (tester) async {
        final gesture = await holdOver(tester);
        change(() => at = to);
        await tester.pumpAndSettle(dragFrame);
        expect(_drawn(tester, 'y').top - _drawn(tester, 'x').top, 60);
        await gesture.up();
        await tester.pumpAndSettle(dragFrame);
        expect(one, ['a', 'b']);
        expect(find.text('a'), findsOneWidget);
        expectRest(tester);
      });
    }

    testWidgets('in the frame of the drop has what it takes land in it', (
      tester,
    ) async {
      final gesture = await holdOver(tester);
      await gesture.up();
      await tester.pump(dragFrame);
      await tester.pump(dragFrame);
      expect(dragPlaces(tester).landing.single.lead.way, CarriedWay.place);
      await tester.pumpAndSettle(dragFrame);
      expect(two, ['x', 'a', 'y']);
      expect(_drawn(tester, 'a').top - _drawn(tester, 'x').top, 60);
      expectRest(tester);
    });

    testWidgets('in the frame of the drop closes up behind what it does not '
        'take', (tester) async {
      final gesture = await holdOver(tester);
      takes = false;
      await gesture.up();
      await tester.pumpAndSettle(dragFrame);
      expect(find.text('a'), findsOneWidget);
      expect(_drawn(tester, 'y').top - _drawn(tester, 'x').top, 60);
      expectRest(tester);
    });
  });

  testWidgets('a move over a list asks after the rows laid out, however many '
      'were scrolled through', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final things = [for (var i = 0; i < 3000; i++) _Counted(i)];
    await tester.pumpWidget(
      dragApp(
        CustomScrollView(
          controller: controller,
          slivers: [
            SliverMotionDragList<_Counted>(
              items: things,
              itemBuilder: (context, thing) =>
                  SizedBox(height: 60, child: Text('${thing.id}')),
              onDrop: (_) {},
            ),
          ],
        ),
      ),
    );
    Future<int> asked() async {
      controller.jumpTo(0);
      await tester.pump(dragFrame);
      final gesture = await liftThing(tester, find.text('2'));
      await carryThing(tester, gesture, const Offset(400, 300));
      await tester.pump(const Duration(seconds: 1));
      _Counted.asked = 0;
      // Not far enough for another gap, which builds.
      await gesture.moveBy(const Offset(0, 1));
      final count = _Counted.asked;
      await gesture.cancel();
      await tester.pumpAndSettle(dragFrame);
      return count;
    }

    final fresh = await asked();
    for (var at = 0.0; at < 3000 * 60 - 600; at += 600) {
      controller.jumpTo(at);
      await tester.pump(dragFrame);
    }
    expect(await asked(), lessThan(8 * fresh));
  });

  testWidgets('a thousand selected of a long list build no row but those in '
      'view, in the hand and as they land', (tester) async {
    final all = [for (var i = 0; i < 3000; i++) 'row $i'];
    final selected = all.take(1000).toList();
    await tester.pumpWidget(
      dragApp(
        _Board({
          'long': all,
          'one': const ['x', 'y'],
        }, carries: (_) => selected),
      ),
    );
    final built = {..._Card.states};
    final gesture = await liftThing(tester, find.text('row 0'));
    await carryThing(tester, gesture, const Offset(200, 400));
    await carryThing(tester, gesture, const Offset(600, 60));
    await gesture.up();
    await tester.pumpAndSettle(dragFrame);
    final board = tester.state<_BoardState>(find.byType(_Board));
    expect(board.columns['one'], [...selected, 'x', 'y']);
    expect(board.columns['long'], hasLength(2000));
    // Two views of the column whose rows leave, as the hand takes those in view
    // and as the rest goes with the drop, and one of that which has them now.
    expect(_Card.states.length - built.length, lessThan(80));
    expectRest(tester);
  });

  testWidgets('what opens over a list whose things are no Tab stops has '
      'its own', (tester) async {
    late BuildContext row;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MotionDragScope(
          look: const MotionDragLook(),
          takesFocus: false,
          child: Builder(
            builder: (context) {
              row = context;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    expect(MotionDragScope.takesFocusAt(row), isFalse);
    late BuildContext opened;
    await tester.pumpWidget(
      InheritedTheme.capture(from: row, to: null).wrap(
        Builder(
          builder: (context) {
            opened = context;
            return const SizedBox();
          },
        ),
      ),
    );
    expect(MotionDragScope.takesFocusAt(opened), isTrue);
  });
}

/// A second view beside the tester's.
class _OtherView(final TestFlutterView of) extends TestFlutterView {
  this
    : super(
        view: of,
        platformDispatcher: of.platformDispatcher,
        display: of.display,
      );

  void dispose() {}

  @override
  int get viewId => of.viewId + 100;

  @override
  void render(Scene scene, {Size? size}) {}

  @override
  void updateSemantics(SemanticsUpdate update) {}
}

/// A thing that is told by its [id], whatever its [name] is.
@immutable
class const _Task(final int id, final String name) {
  @override
  bool operator ==(Object other) => other is _Task && other.id == id;

  @override
  int get hashCode => id;
}

/// A thing that counts how often it is compared or looked up.
@immutable
class const _Counted(final int id) {
  static int asked = 0;

  @override
  bool operator ==(Object other) {
    asked++;
    return other is _Counted && other.id == id;
  }

  @override
  int get hashCode {
    asked++;
    return id;
  }
}
