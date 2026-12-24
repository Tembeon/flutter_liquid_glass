import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/glass_failure.dart';

class const _Lists({required final void Function(String told) tell})
    extends StatefulWidget {
  @override
  State<_Lists> createState() => _ListsState();
}

class _ListsState() extends State<_Lists> {
  var _one = ['a', 'b', 'c'];
  var _two = ['x', 'y'];

  Widget _list(List<String> items, ValueChanged<MotionDrop<String>> onDrop) =>
      Expanded(
        child: CustomScrollView(
          slivers: [
            SliverMotionDragList<String>(
              items: items,
              itemBuilder: (context, item) =>
                  SizedBox(height: 60, child: Center(child: Text(item))),
              onDrop: (drop) {
                setState(() => onDrop(drop));
                widget.tell('${_one.join()} ${_two.join()}');
              },
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: Row(
          children: [
            _list(_one, (drop) {
              _two = drop.outOf(_two);
              _one = drop.into(_one);
            }),
            _list(_two, (drop) {
              _one = drop.outOf(_one);
              _two = drop.into(_two);
            }),
          ],
        ),
      ),
      MotionDropTarget<String>(
        onDrop: (drop) => widget.tell('trash ${drop.items.join()}'),
        child: const SizedBox(height: 60, child: Center(child: Text('Trash'))),
      ),
      const SizedBox(height: 60, child: Center(child: Text('Nothing'))),
    ],
  );
}

void main() {
  for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
    testWidgets('dragGlassItem carries an item to a row and onto a target, by '
        '${kind.name}', (tester) async {
      tester.glassPointer = kind;
      final log = <String>[];
      await tester.pumpWidget(GlassTestApp(home: _Lists(tell: log.add)));
      await tester.dragGlassItem(
        find.text('a'),
        onto: find.text('y'),
      );
      await tester.dragGlassItem(
        find.text('b'),
        onto: find.text('y'),
        at: const Alignment(0, 20),
      );
      await tester.dragGlassItem(find.text('x'), onto: find.text('Trash'));
      expect(log, ['bc xay', 'c xayb', 'trash x']);
    });
  }

  testWidgets('liftGlassItem hands over the finger that holds it', (
    tester,
  ) async {
    await tester.pumpWidget(GlassTestApp(home: _Lists(tell: (_) {})));
    final from = tester.getCenter(find.text('b'));
    final finger = await tester.liftGlassItem(find.text('b'));
    await finger.moveTo(from + const Offset(40, 200));
    await tester.pump(glassPumpStep);
    expect(tester.getCenter(find.text('b')).dy, greaterThan(from.dy + 150));
    await finger.cancel();
    await tester.settleMotion();
    expect(tester.getCenter(find.text('b')), from);
  });

  testWidgets('liftGlassItem fails on what cannot be lifted', (tester) async {
    await tester.pumpWidget(GlassTestApp(home: _Lists(tell: (_) {})));
    await expectLater(
      () => tester.liftGlassItem(find.text('Nothing')),
      throwsGlassFailure('A finger held on'),
    );
  });

  testWidgets('liftGlassItem lifts a thing out of its context menu', (
    tester,
  ) async {
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: MotionDragSource<String>(
            item: 'thing',
            child: GlassContextMenu(
              menuChildren: [GlassMenuItem(title: 'Copy', onPressed: () {})],
              child: const SizedBox(width: 90, height: 60, child: Text('it')),
            ),
          ),
        ),
      ),
    );
    final finger = await tester.liftGlassItem(find.text('it'));
    await finger.up();
    await tester.settleMotion();
    expect(find.text('Copy'), findsNothing);
  });
}
