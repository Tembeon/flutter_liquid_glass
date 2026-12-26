// Which place a drag comes to, by finger and by keys, and how it gets there.

import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_session.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 16);

Widget _app(Widget child) => WidgetsApp(
  color: const Color(0xFF000000),
  debugShowCheckedModeBanner: false,
  pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
    settings: settings,
    transitionDuration: Duration.zero,
    pageBuilder: (context, _, _) => builder(context),
  ),
  home: child,
);

Widget _tile(String name, {double width = 100, double height = 60}) => SizedBox(
  width: width,
  height: height,
  child: Center(child: Text(name)),
);

DragPlaces _places(WidgetTester tester) => DragPlaces.of(tester.view);

Offset _center(WidgetTester tester, String name) =>
    tester.getCenter(find.text(name));

Future<TestGesture> _lift(WidgetTester tester, String name) async {
  final finger = await tester.startGesture(_center(tester, name));
  for (var i = 0; i < 34; i++) {
    await tester.pump(_frame);
  }
  return finger;
}

Future<void> _carry(
  WidgetTester tester,
  TestGesture finger,
  Offset from,
  Offset to,
) async {
  for (var i = 1; i <= 10; i++) {
    await finger.moveTo(Offset.lerp(from, to, i / 10)!);
    await tester.pump(_frame);
  }
}

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle(_frame);
}

/// Has the keyboard pick up [name].
Future<void> _pickUp(WidgetTester tester, String name) async {
  _places(tester).homes.firstWhere((home) => home.item == name).takeFocus();
  await tester.pump(_frame);
  await _press(tester, LogicalKeyboardKey.space);
}

void _expectRest(WidgetTester tester) {
  expect(_places(tester).running, isEmpty);
  expect(tester.binding.hasScheduledFrame, isFalse);
  expect(tester.takeException(), isNull);
}

void main() {
  testWidgets('of two lists in one scroll view the nearer one takes a thing '
      'let go in the room around them', (tester) async {
    final taken = <String>[];
    SliverPadding list(String name) => SliverPadding(
      padding: const EdgeInsets.symmetric(vertical: 50),
      sliver: SliverMotionDragList<String>(
        items: ['$name 1', '$name 2'],
        itemBuilder: (context, item) => _tile(item),
        onDrop: (drop) => taken.add(name),
      ),
    );
    await tester.pumpWidget(
      _app(
        Row(
          children: [
            MotionDragSource<String>(item: 'thing', child: _tile('thing')),
            Expanded(
              child: CustomScrollView(slivers: [list('one'), list('two')]),
            ),
          ],
        ),
      ),
    );
    // One lies from 50 to 170, the other from 270 to 390.
    for (final (y, name) in [
      (10.0, 'one'),
      (100.0, 'one'),
      (210.0, 'one'),
      (230.0, 'two'),
      (300.0, 'two'),
      (590.0, 'two'),
    ]) {
      taken.clear();
      final from = _center(tester, 'thing');
      final finger = await _lift(tester, 'thing');
      await _carry(tester, finger, from, Offset(500, y));
      await finger.up();
      await tester.pumpAndSettle(_frame);
      expect(taken, [name], reason: '$y');
    }
    _expectRest(tester);
  });

  testWidgets('a drop at the end of a list ends the scrolling, and so does '
      'Escape', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      _app(
        Row(
          children: [
            MotionDragSource<String>(item: 'thing', child: _tile('thing')),
            Expanded(
              child: CustomScrollView(
                controller: scroll,
                slivers: [
                  SliverMotionDragList<String>(
                    items: [for (var i = 0; i < 200; i++) 'row $i'],
                    itemBuilder: (context, item) => _tile(item),
                    onDrop: (_) {},
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    for (final escapes in [false, true]) {
      final before = scroll.offset;
      final from = _center(tester, 'thing');
      final finger = await _lift(tester, 'thing');
      await _carry(tester, finger, from, const Offset(500, 590));
      for (var i = 0; i < 30; i++) {
        await tester.pump(_frame);
      }
      expect(scroll.offset, greaterThan(before + 20));
      if (escapes) {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      } else {
        await finger.up();
      }
      await tester.pump(_frame);
      final at = scroll.offset;
      await tester.pumpAndSettle(_frame);
      expect(scroll.offset, moreOrLessEquals(at, epsilon: 12));
      if (escapes) await finger.up();
      await tester.pumpAndSettle(_frame);
    }
    _expectRest(tester);
  });

  testWidgets('a tall thing held in the middle of a list scrolls nothing', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      _app(
        Row(
          children: [
            MotionDragSource<String>(
              item: 'thing',
              child: _tile('thing', width: 300, height: 560),
            ),
            Expanded(
              child: CustomScrollView(
                controller: scroll,
                slivers: [
                  SliverMotionDragList<String>(
                    items: [for (var i = 0; i < 60; i++) 'row $i'],
                    itemBuilder: (context, item) => _tile(item),
                    onDrop: (_) {},
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    scroll.jumpTo(600);
    await tester.pump(_frame);
    final from = _center(tester, 'thing');
    final finger = await _lift(tester, 'thing');
    await _carry(tester, finger, from, const Offset(550, 300));
    for (var i = 0; i < 40; i++) {
      await tester.pump(_frame);
    }
    expect(scroll.offset, 600);
    await finger.cancel();
    await tester.pumpAndSettle(_frame);
    _expectRest(tester);
  });

  testWidgets('a thing goes into a place that keeps no room for it at the '
      'middle of that, smaller than it', (tester) async {
    await tester.pumpWidget(
      _app(
        Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              child: MotionDragSource<String>(
                item: 'a',
                child: _tile('a', width: 300, height: 150),
              ),
            ),
            for (final (left, size) in [
              (400.0, const Size(60, 90)),
              (600.0, const Size(200, 300)),
            ])
              Positioned(
                left: left,
                top: 250,
                child: MotionDropTarget<String>(
                  onDrop: (_) {},
                  child: SizedBox.fromSize(size: size),
                ),
              ),
          ],
        ),
      ),
    );
    for (final (at, center, size) in [
      // A fifth of it is as wide as the smaller side of the place.
      (const Offset(410, 330), const Offset(430, 295), const Size(60, 30)),
      // No more than two fifths of its own size are left of it.
      (const Offset(780, 540), const Offset(700, 400), const Size(120, 60)),
    ]) {
      final finger = await _lift(tester, 'a');
      await _carry(tester, finger, const Offset(150, 75), at);
      await finger.up();
      late CarriedItem item;
      var last = Rect.zero;
      while (_places(tester).running.isNotEmpty) {
        item = _places(tester).running.single.lead;
        last = item.motion.frame.valueAt(item.motion.now);
        await tester.pump(_frame);
      }
      expect((last.center - center).distance, lessThan(1), reason: '$at');
      expect(last.width, moreOrLessEquals(size.width, epsilon: 1));
      expect(last.height, moreOrLessEquals(size.height, epsilon: 1));
      await tester.pumpAndSettle(_frame);
    }
    _expectRest(tester);
  });

  testWidgets('a place that scrolls while a thing flies there takes the thing '
      'along', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    var items = [for (var i = 0; i < 40; i++) 'row $i'];
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => Row(
            children: [
              MotionDragSource<String>(item: 'thing', child: _tile('thing')),
              Expanded(
                child: CustomScrollView(
                  controller: scroll,
                  slivers: [
                    SliverMotionDragList<String>(
                      items: items,
                      itemBuilder: (context, item) => _tile(item),
                      onDrop: (drop) =>
                          setState(() => items = drop.into(items)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    scroll.jumpTo(200);
    await tester.pump(_frame);
    final from = _center(tester, 'thing');
    final finger = await _lift(tester, 'thing');
    await _carry(tester, finger, from, const Offset(500, 300));
    await finger.up();
    for (var i = 0; i < 6; i++) {
      await tester.pump(_frame);
    }
    final motion = _places(tester).running.single.lead.motion;
    double off() =>
        motion.frame.valueAt(motion.now).center.dy -
        motion.frame.target.center.dy;
    for (var i = 0; i < 8; i++) {
      final before = motion.frame.target.center.dy;
      final away = off().abs();
      scroll.jumpTo(scroll.offset + 9);
      await tester.pump(_frame);
      expect(
        motion.frame.target.center.dy,
        moreOrLessEquals(before - 9, epsilon: 0.01),
      );
      // It comes no later for it.
      expect(off().abs(), lessThanOrEqualTo(away + 0.5));
    }
    await tester.pumpAndSettle(_frame);
    expect(items, contains('thing'));
    _expectRest(tester);
  });

  testWidgets('the arrows go to the nearest place on their way, one straight '
      'ahead before a nearer one aside', (tester) async {
    Widget place(double left, double top, {double width = 60}) => Positioned(
      left: left,
      top: top,
      child: MotionDropTarget<String>(
        onDrop: (_) {},
        child: SizedBox(width: width, height: 60),
      ),
    );
    await tester.pumpWidget(
      _app(
        Stack(
          children: [
            Positioned(
              left: 370,
              top: 270,
              child: MotionDragSource<String>(
                item: 'a',
                child: _tile('a', width: 60),
              ),
            ),
            // Right: straight ahead and far; near, but aside; farther still.
            place(620, 270),
            place(520, 350),
            place(720, 270),
            // Down: a wide one, whose middle is far aside.
            place(150, 440, width: 260),
            place(480, 440),
            // Left: only one that lies more aside than ahead.
            place(300, 20),
            // Up: two in a row.
            place(370, 150),
            place(370, 60),
          ],
        ),
      ),
    );
    Rect? over() => _places(tester).held!.site?.bounds;
    Future<Rect?> once(LogicalKeyboardKey key) async {
      await _pickUp(tester, 'a');
      await _press(tester, key);
      final at = over();
      await _press(tester, LogicalKeyboardKey.escape);
      return at;
    }

    expect(
      await once(LogicalKeyboardKey.arrowRight),
      const Rect.fromLTWH(620, 270, 60, 60),
    );
    expect(
      await once(LogicalKeyboardKey.arrowDown),
      const Rect.fromLTWH(150, 440, 260, 60),
    );
    expect(await once(LogicalKeyboardKey.arrowLeft), isNull);

    await _pickUp(tester, 'a');
    await _press(tester, LogicalKeyboardKey.arrowUp);
    expect(over(), const Rect.fromLTWH(370, 150, 60, 60));
    await _press(tester, LogicalKeyboardKey.arrowUp);
    expect(over(), const Rect.fromLTWH(370, 60, 60, 60));
    await _press(tester, LogicalKeyboardKey.arrowDown);
    expect(over(), const Rect.fromLTWH(370, 150, 60, 60));
    await _press(tester, LogicalKeyboardKey.escape);
    _expectRest(tester);
  });

  testWidgets('the keys bring a thing into the list beside at its height, and '
      'a place out of view into it', (tester) async {
    final far = GlobalKey();
    await tester.pumpWidget(
      _app(
        SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final name in ['one', 'two'])
                    MotionDragLayout<String>(
                      items: [for (var i = 0; i < 5; i++) '$name $i'],
                      itemBuilder: (context, item) => _tile(item),
                      layoutBuilder: (context, children) =>
                          Column(children: children),
                      onDrop: (_) {},
                    ),
                ],
              ),
              const SizedBox(height: 900),
              MotionDropTarget<String>(
                key: far,
                onDrop: (_) {},
                child: _tile('far'),
              ),
            ],
          ),
        ),
      ),
    );
    for (final (item, position) in [('one 0', 1), ('one 2', 3), ('one 3', 4)]) {
      await _pickUp(tester, item);
      await _press(tester, LogicalKeyboardKey.arrowRight);
      final held = _places(tester).held!;
      expect(held.site!.positionOf(held), (position, 6), reason: item);
      await _press(tester, LogicalKeyboardKey.escape);
    }

    await _pickUp(tester, 'one 1');
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await _press(tester, LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(tester.getRect(find.byKey(far)).bottom, lessThanOrEqualTo(600));
    await _press(tester, LogicalKeyboardKey.escape);
    _expectRest(tester);
  });

  testWidgets('of two things carried one the app deletes goes, and the other '
      'is dropped alone', (tester) async {
    late StateSetter change;
    var items = ['a', 'b', 'c'];
    final dropped = <List<String>>[];
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) {
            change = setState;
            return Row(
              children: [
                Expanded(
                  child: CustomScrollView(
                    slivers: [
                      SliverMotionDragList<String>(
                        items: items,
                        carries: (_) => ['a', 'b'],
                        itemBuilder: (context, item) => _tile(item),
                        onDrop: (_) {},
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: MotionDropTarget<String>(
                    onDrop: (drop) => dropped.add(drop.items),
                    child: const SizedBox.expand(),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
    final from = _center(tester, 'a');
    final finger = await _lift(tester, 'a');
    await _carry(tester, finger, from, const Offset(600, 300));
    final held = _places(tester).held!;
    final [_, second] = held.carried;
    change(() => items = ['a', 'c']);
    await tester.pumpAndSettle(_frame);
    expect(_places(tester).held, held);
    expect(held.items, ['a']);
    expect(second.way, CarriedWay.gone);
    await finger.up();
    await tester.pumpAndSettle(_frame);
    expect(dropped, [
      ['a'],
    ]);
    expect(find.text('b'), findsNothing);
    _expectRest(tester);
  });

  testWidgets('a place that comes while a thing is carried would take it too, '
      'under the finger at once', (tester) async {
    late StateSetter change;
    var shows = false;
    final phases = <String, MotionDropPhase>{};
    Widget place(String name) => MotionDropTarget<String>(
      onDrop: (_) {},
      builder: (context, phase, child) {
        phases[name] = phase;
        return child;
      },
      child: _tile(name),
    );
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) {
            change = setState;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MotionDragSource<String>(item: 'a', child: _tile('a')),
                const SizedBox(height: 100),
                if (shows) ...[place('under'), place('beside')],
              ],
            );
          },
        ),
      ),
    );
    final finger = await _lift(tester, 'a');
    await _carry(tester, finger, const Offset(50, 30), const Offset(50, 190));
    await tester.pumpAndSettle(_frame);
    change(() => shows = true);
    await tester.pumpAndSettle(_frame);
    expect(phases, {
      'under': MotionDropPhase.over,
      'beside': MotionDropPhase.offered,
    });
    await finger.cancel();
    await tester.pumpAndSettle(_frame);
    expect(phases.values.toSet(), {MotionDropPhase.idle});
    _expectRest(tester);
  });
}
