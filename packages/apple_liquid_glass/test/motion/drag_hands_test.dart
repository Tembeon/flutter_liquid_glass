// What a list and a grid do under the hand: which gap opens, what scrolls into
// view, what the hand shows, and what may be picked up at all.

import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/drags.dart';

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle(dragFrame);
}

/// The color the screen shows at [at].
Future<Color> _shown(WidgetTester tester, Offset at) async {
  final view = tester.binding.renderViews.single;
  final ratio = view.flutterView.devicePixelRatio;
  final data = await tester.runAsync(() async {
    final image = await (view.debugLayer! as OffsetLayer).toImage(
      at * ratio & const Size.square(1),
    );
    final data = await image.toByteData();
    image.dispose();
    return data!;
  });
  final [red, green, blue, ...] = data!.buffer.asUint8List();
  return Color.fromARGB(255, red, green, blue);
}

final _opposite = {
  LogicalKeyboardKey.arrowDown: LogicalKeyboardKey.arrowUp,
  LogicalKeyboardKey.arrowUp: LogicalKeyboardKey.arrowDown,
};

void main() {
  for (final grid in [false, true]) {
    testWidgets('a ${grid ? 'grid' : 'list'} without an onDrop gives and takes '
        'nothing', (tester) async {
      const items = ['a', 'b', 'c'];
      final dropped = <String>[];
      await tester.pumpWidget(
        dragApp(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 200,
                child: grid
                    ? MotionDragLayout<String>(
                        items: items,
                        itemBuilder: (context, item) => dragTile(item),
                        layoutBuilder: (context, children) => Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: children,
                        ),
                      )
                    : CustomScrollView(
                        slivers: [
                          SliverMotionDragList<String>(
                            items: items,
                            itemBuilder: (context, item) => dragTile(item),
                          ),
                        ],
                      ),
              ),
              MotionDragSource<String>(item: 'other', child: dragTile('other')),
              MotionDropTarget<String>(
                onDrop: (drop) => dropped.addAll(drop.items),
                child: dragTile('target'),
              ),
            ],
          ),
        ),
      );
      final at = dragCenter(tester, 'b');
      var finger = await liftThing(tester, 'b');
      expect(dragPlaces(tester).held, isNull);
      await carryThing(tester, finger, at, dragCenter(tester, 'target'));
      await finger.up();
      await tester.pumpAndSettle(dragFrame);
      expect(dropped, isEmpty);

      finger = await liftThing(tester, 'other');
      await carryThing(tester, finger, dragCenter(tester, 'other'), at);
      await tester.pump(const Duration(milliseconds: 700));
      expect(dragCenter(tester, 'b'), at);
      expect(dragCenter(tester, 'c'), at + const Offset(0, 60));
      await finger.up();
      await tester.pumpAndSettle(dragFrame);
      expectDragRest(tester);
    });
  }

  testWidgets('of several copied together none goes to a list that has one of '
      'them', (tester) async {
    var two = ['a', 'z'];
    await tester.pumpWidget(
      dragApp(
        StatefulBuilder(
          builder: (context, setState) => Row(
            children: [
              Expanded(
                child: CustomScrollView(
                  slivers: [
                    SliverMotionDragList<String>(
                      items: const ['a', 'b'],
                      operations: const {.copy},
                      carries: (_) => ['a', 'b'],
                      itemBuilder: (context, item) => dragTile(item),
                      onDrop: (_) {},
                    ),
                  ],
                ),
              ),
              Expanded(
                child: CustomScrollView(
                  slivers: [
                    SliverMotionDragList<String>(
                      items: two,
                      itemBuilder: (context, item) => dragTile('$item there'),
                      onDrop: (drop) => setState(() => two = drop.into(two)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final finger = await liftThing(tester, 'b');
    await carryThing(
      tester,
      finger,
      const Offset(200, 90),
      const Offset(600, 60),
    );
    await finger.up();
    await tester.pumpAndSettle(dragFrame);
    expect(two, ['a', 'z']);
    expectDragRest(tester);
  });

  testWidgets('the keys scroll a long list to the gap they open', (
    tester,
  ) async {
    await tester.pumpWidget(
      dragApp(
        CustomScrollView(
          slivers: [
            SliverMotionDragList<String>(
              items: [for (var i = 0; i < 40; i++) 'row $i'],
              itemBuilder: (context, item) => dragTile(item),
              onDrop: (_) {},
            ),
          ],
        ),
      ),
    );
    dragPlaces(tester).homes
        .firstWhere((home) => home.item == 'row 0')
        .takeFocus();
    await tester.pump(dragFrame);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump(dragFrame);
    for (var i = 0; i < 20; i++) {
      await _press(tester, LogicalKeyboardKey.arrowDown);
      final screen = Offset.zero & const Size(800, 600);
      final held = dragPlaces(tester).held!.lead.motion.frame.target;
      expect(
        screen.intersect(held).height,
        moreOrLessEquals(60, epsilon: 0.5),
        reason: 'after ${i + 1} steps it is seen whole',
      );
    }
    await _press(tester, LogicalKeyboardKey.escape);
    expectDragRest(tester);
  });

  for (final reverse in [false, true]) {
    testWidgets('the keys scroll the gap they open clear of the bars over the '
        'list${reverse ? ' that grows from the bottom' : ''}', (tester) async {
      const bars = EdgeInsets.only(top: 100, bottom: 80);
      await tester.pumpWidget(
        dragApp(
          MediaQuery(
            data: const MediaQueryData(size: Size(800, 600), padding: bars),
            child: CustomScrollView(
              reverse: reverse,
              slivers: [
                const SliverToBoxAdapter(child: SizedBox(height: 120)),
                SliverMotionDragList<String>(
                  items: [for (var i = 0; i < 40; i++) 'row $i'],
                  itemBuilder: (context, item) => dragTile(item),
                  onDrop: (_) {},
                ),
              ],
            ),
          ),
        ),
      );
      dragPlaces(tester).homes
          .firstWhere((home) => home.item == 'row 0')
          .takeFocus();
      await tester.pump(dragFrame);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump(dragFrame);
      final clear = bars.deflateRect(Offset.zero & const Size(800, 600));
      for (final key in [
        for (var i = 0; i < 20; i++) LogicalKeyboardKey.arrowDown,
        for (var i = 0; i < 20; i++) LogicalKeyboardKey.arrowUp,
      ]) {
        await _press(tester, reverse ? _opposite[key]! : key);
        final held = dragPlaces(tester).held!.lead.motion.frame.target;
        expect(
          clear.intersect(held).height,
          moreOrLessEquals(60, epsilon: 0.5),
          reason: 'seen whole at $held',
        );
      }
      await _press(tester, LogicalKeyboardKey.escape);
      expectDragRest(tester);
    });
  }

  testWidgets('a Space held on as it drops a thing does not pick it up again', (
    tester,
  ) async {
    await tester.pumpWidget(
      dragApp(
        CustomScrollView(
          slivers: [
            SliverMotionDragList<String>(
              items: const ['a', 'b', 'c'],
              itemBuilder: (context, item) => dragTile(item),
              onDrop: (_) {},
            ),
          ],
        ),
      ),
    );
    dragPlaces(tester).homes.firstWhere((home) => home.item == 'a').takeFocus();
    await tester.pump(dragFrame);
    await _press(tester, LogicalKeyboardKey.space);
    expect(dragPlaces(tester).held, isNotNull);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space);
    }
    expect(dragPlaces(tester).held, isNull);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle(dragFrame);
    expectDragRest(tester);
  });

  testWidgets('a control in a thing keeps Space, and Shift+Space picks the '
      'thing up, but not from a text field', (tester) async {
    var pressed = 0;
    final button = FocusNode();
    final field = FocusNode();
    final text = TextEditingController();
    addTearDown(button.dispose);
    addTearDown(field.dispose);
    addTearDown(text.dispose);
    await tester.pumpWidget(
      dragApp(
        Column(
          children: [
            MotionDragSource<String>(
              item: 'a',
              child: CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.space): () =>
                      pressed++,
                },
                child: Focus(focusNode: button, child: dragTile('a')),
              ),
            ),
            MotionDragSource<String>(
              item: 'b',
              child: SizedBox(
                height: 60,
                child: EditableText(
                  controller: text,
                  focusNode: field,
                  style: const TextStyle(fontSize: 14),
                  cursorColor: const Color(0xFF000000),
                  backgroundCursorColor: const Color(0xFF000000),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    Future<void> shifted() async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump(dragFrame);
    }

    button.requestFocus();
    await tester.pump(dragFrame);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump(dragFrame);
    expect(pressed, 1);
    expect(dragPlaces(tester).held, isNull);
    await shifted();
    expect(dragPlaces(tester).held?.items, ['a']);
    await _press(tester, LogicalKeyboardKey.escape);

    field.requestFocus();
    await tester.pump(dragFrame);
    await shifted();
    expect(dragPlaces(tester).held, isNull);
    field.unfocus();
    await tester.pumpAndSettle(dragFrame);
  });

  testWidgets('a look is told of the thing the keys are at, and of it alone', (
    tester,
  ) async {
    final look = _Look();
    await tester.pumpWidget(
      dragApp(
        MotionDragScope(
          look: look,
          child: Column(
            children: [
              MotionDragSource<String>(item: 'a', child: dragTile('a')),
              MotionDragSource<String>(item: 'b', child: dragTile('b')),
            ],
          ),
        ),
      ),
    );
    List<bool> focused() => [
      for (final name in ['a', 'b'])
        tester
            .widget<_Focused>(
              find.ancestor(
                of: find.text(name),
                matching: find.byType(_Focused),
              ),
            )
            .focused,
    ];
    expect(focused(), [false, false]);
    await _press(tester, LogicalKeyboardKey.tab);
    expect(focused(), [true, false]);
    await _press(tester, LogicalKeyboardKey.tab);
    expect(focused(), [false, true]);
    // A touch hides it.
    await tester.tapAt(const Offset(5, 500));
    await tester.pumpAndSettle(dragFrame);
    expect(focused(), [false, false]);
  });

  testWidgets('what is caught in flight is as lifted as it was, and what was '
      'left of the flight is over', (tester) async {
    await tester.pumpWidget(
      dragApp(
        MotionDragScope(
          look: _Look(),
          child: Align(
            alignment: Alignment.topLeft,
            child: MotionDragSource<String>(item: 'a', child: dragTile('a')),
          ),
        ),
      ),
    );
    var finger = await liftThing(tester, 'a');
    await carryThing(
      tester,
      finger,
      const Offset(50, 30),
      const Offset(200, 400),
    );
    await finger.up();
    for (var i = 0; i < 5; i++) {
      await tester.pump(dragFrame);
    }
    final flying = dragPlaces(tester).running.single;
    final lift = flying.lead.motion.lift.value;
    expect(lift, inExclusiveRange(0.2, 1));
    final width = tester.getRect(find.text('a')).width;
    finger = await tester.startGesture(
      const Offset(50, 30),
      kind: PointerDeviceKind.mouse,
    );
    await finger.moveBy(const Offset(0, 5));
    final held = dragPlaces(tester).held!;
    expect(held.lead.motion.lift.value, moreOrLessEquals(lift, epsilon: 0.02));
    expect(dragPlaces(tester).running, [held]);
    await tester.pump(dragFrame);
    expect(
      tester.getRect(find.text('a')).width,
      moreOrLessEquals(width, epsilon: width * 0.06),
    );
    await finger.cancel();
    await tester.pumpAndSettle(dragFrame);
    expectDragRest(tester);
  });

  testWidgets('the hand shows the preview alone, and as it lands the thing is '
      'itself again', (tester) async {
    const red = Color(0xFFFF0000);
    const blue = Color(0xFF0000FF);
    await tester.pumpWidget(
      dragApp(
        Align(
          alignment: Alignment.topLeft,
          child: MotionDragSource<String>(
            item: 'a',
            previewBuilder: (context) => const ColoredBox(
              color: blue,
              child: SizedBox(width: 100, height: 60),
            ),
            child: const ColoredBox(
              color: red,
              child: SizedBox(width: 100, height: 60, child: Text('a')),
            ),
          ),
        ),
      ),
    );
    const at = Offset(80, 45);
    expect(await _shown(tester, at), red);
    final finger = await tester.startGesture(const Offset(50, 30));
    while (dragPlaces(tester).held == null) {
      await tester.pump(dragFrame);
    }
    // It turns into it: on the way neither is there alone.
    final mixed = <Color>{};
    for (var i = 0; i < 30; i++) {
      await tester.pump(dragFrame);
      mixed.add(await _shown(tester, at));
    }
    expect(mixed.length, greaterThan(3));
    expect(await _shown(tester, at), blue);
    await finger.moveTo(const Offset(350, 330));
    await tester.pump(dragFrame);
    expect(await _shown(tester, at + const Offset(300, 300)), blue);
    await finger.up();
    await tester.pumpAndSettle(dragFrame);
    expect(await _shown(tester, at), red);
    expectDragRest(tester);
  });

  // A folder of a list, whichever way its rows follow each other, takes what
  // is over its middle half, and past it the rows part on that side.
  for (final (name, axis, reverse, direction) in [
    ('down', Axis.vertical, false, TextDirection.ltr),
    ('up', Axis.vertical, true, TextDirection.ltr),
    ('across', Axis.horizontal, false, TextDirection.ltr),
    ('across from the right', Axis.horizontal, false, TextDirection.rtl),
  ]) {
    testWidgets('a folder in a list that goes $name takes what is over its '
        'middle half', (tester) async {
      final did = <Object>[];
      await tester.pumpWidget(
        dragApp(
          direction: direction,
          CustomScrollView(
            scrollDirection: axis,
            reverse: reverse,
            slivers: [
              SliverMotionDragList<String>(
                items: const ['a', 'folder', 'c', 'thing'],
                itemBuilder: (context, item) {
                  final tile = Center(child: Text(item));
                  return SizedBox(
                    width: axis == Axis.horizontal ? 100 : null,
                    height: axis == Axis.vertical ? 80 : null,
                    child: item == 'folder'
                        ? MotionDropTarget<String>(
                            onDrop: (_) => did.add('in'),
                            child: tile,
                          )
                        : tile,
                  );
                },
                onDrop: (drop) => did.add(drop.index),
              ),
            ],
          ),
        ),
      );
      final folder = dragCenter(tester, 'folder');
      // Along the list, from its start.
      final way = dragCenter(tester, 'c') - folder;
      final extent = way.distance;
      for (final (share, ends) in [
        (-0.3, 1),
        (-0.22, 'in'),
        (0.22, 'in'),
        (0.3, 2),
      ]) {
        did.clear();
        final from = dragCenter(tester, 'thing');
        final finger = await liftThing(tester, 'thing');
        // From aside, so that no other row gives way before.
        final aside = axis == Axis.vertical
            ? const Offset(-300, 0)
            : const Offset(0, -200);
        await finger.moveTo(from + aside);
        await tester.pump(dragFrame);
        await finger.moveTo(folder + way / extent * (extent * share));
        await tester.pump(dragFrame);
        await finger.up();
        await tester.pumpAndSettle(dragFrame);
        expect(did, [ends], reason: '$share');
      }
      expectDragRest(tester);
    });
  }

  testWidgets('over rows that take a drop themselves a gap waits for the '
      'finger, not for the middle of the thing', (tester) async {
    final did = <Object>[];
    final into = <String>[];
    await tester.pumpWidget(
      dragApp(
        CustomScrollView(
          slivers: [
            SliverMotionDragList<String>(
              items: const ['f0', 'f1', 'f2', 'f3', 'f4', 'f5'],
              itemBuilder: (context, item) => MotionDropTarget<String>(
                onDrop: (_) => into.add(item),
                child: SizedBox(height: 80, child: Center(child: Text(item))),
              ),
              onDrop: (drop) => did.add(drop.index),
            ),
          ],
        ),
      ),
    );
    // Picked up at its lower end, so that the finger is ahead of its middle.
    final finger = await tester.startGesture(const Offset(400, 75));
    for (var i = 0; i < 34; i++) {
      await tester.pump(dragFrame);
    }
    // The finger comes to the middle of the next row, which is still there.
    for (var y = 75.0; y <= 120; y += 3) {
      await finger.moveTo(Offset(400, y));
      await tester.pump(dragFrame);
    }
    await tester.pump(const Duration(milliseconds: 600));
    expect(dragCenter(tester, 'f1').dy, 120);
    await finger.up();
    await tester.pumpAndSettle(dragFrame);
    expect(into, ['f1']);
    expect(did, isEmpty);
    expectDragRest(tester);
  });

  for (final direction in TextDirection.values) {
    testWidgets('a thing goes after the last of a row of tiles, and below the '
        'last of a column of them, ${direction.name}', (tester) async {
      for (final wide in [true, false]) {
        final dropped = <int>[];
        await tester.pumpWidget(
          dragApp(
            direction: direction,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MotionDragSource<String>(
                  item: 'thing',
                  child: dragTile('thing'),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 400),
                  child: SizedBox(
                    width: 700,
                    child: MotionDragLayout<String>(
                      items: const ['a', 'b', 'c'],
                      itemBuilder: (context, item) => dragTile(item),
                      layoutBuilder: (context, children) => Wrap(
                        direction: wide ? Axis.horizontal : Axis.vertical,
                        children: children,
                      ),
                      onDrop: (drop) => dropped.add(drop.index),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
        final last = dragCenter(tester, 'c');
        final next = last * 2 - dragCenter(tester, 'b');
        for (final (at, index) in [(next, 3), (last, 2)]) {
          dropped.clear();
          final from = dragCenter(tester, 'thing');
          final finger = await liftThing(tester, 'thing');
          // In at once, so that no gap opens on its way.
          await finger.moveTo(from + const Offset(0, -10));
          await finger.moveTo(at);
          await tester.pump(dragFrame);
          await finger.up();
          expect(dropped, [index], reason: 'wide: $wide, at $at');
          await tester.pumpAndSettle(dragFrame);
        }
        await tester.pumpWidget(const SizedBox());
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'a finger feels each gap it opens in a list, and none that stays',
    (
      tester,
    ) async {
      final recorder = MotionHapticRecorder();
      await tester.pumpWidget(
        dragApp(
          MotionHapticScope(
            player: recorder,
            child: CustomScrollView(
              slivers: [
                SliverMotionDragList<String>(
                  items: const ['a', 'b', 'c', 'd', 'e'],
                  itemBuilder: (context, item) => dragTile(item),
                  onDrop: (_) {},
                ),
              ],
            ),
          ),
        ),
      );
      final at = dragCenter(tester, 'a');
      final finger = await liftThing(tester, 'a');
      expect(recorder.played, [MotionHaptic.mediumImpact]);
      for (var gap = 1; gap < 4; gap++) {
        await finger.moveTo(at + Offset(0, 60.0 * gap));
        await tester.pump(dragFrame);
        expect(recorder.played, hasLength(gap + 1), reason: '$gap');
        expect(recorder.played.last, MotionHaptic.selection);
        await finger.moveTo(at + Offset(3, 60.0 * gap + 4));
        await tester.pump(const Duration(milliseconds: 400));
        expect(recorder.played, hasLength(gap + 1), reason: '$gap');
      }
      await finger.cancel();
      await tester.pumpAndSettle(dragFrame);
      expectDragRest(tester);
    },
  );

  for (final inPlace in [false, true]) {
    testWidgets(
      'the gap the keys have opened stays with the row after it as the '
      'app changes the list${inPlace ? ' in place' : ''}',
      (tester) async {
        late StateSetter change;
        var items = ['a', 'b', 'c', 'd'];
        final dropped = <int>[];
        await tester.pumpWidget(
          dragApp(
            StatefulBuilder(
              builder: (context, setState) {
                change = setState;
                return Row(
                  children: [
                    MotionDragSource<String>(
                      item: 'thing',
                      child: dragTile('thing'),
                    ),
                    Expanded(
                      child: CustomScrollView(
                        slivers: [
                          SliverMotionDragList<String>(
                            items: items,
                            itemBuilder: (context, item) => dragTile(item),
                            onDrop: (drop) => dropped.add(drop.index),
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
        Future<void> check(
          List<String> after, {
          required String? before,
        }) async {
          change(() => items = ['a', 'b', 'c', 'd']);
          await tester.pumpAndSettle(dragFrame);
          dropped.clear();
          dragPlaces(
            tester,
          ).homes.firstWhere((home) => home.item == 'thing').takeFocus();
          await tester.pump(dragFrame);
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.pump(dragFrame);
          await _press(tester, LogicalKeyboardKey.arrowRight);
          while (dragPlaces(tester).held!.site!
                  .positionOf(dragPlaces(tester).held!) !=
              (3, 5)) {
            await _press(tester, LogicalKeyboardKey.arrowUp);
          }
          change(() {
            if (inPlace) {
              items.replaceRange(0, items.length, after);
            } else {
              items = after;
            }
          });
          await tester.pumpAndSettle(dragFrame);
          final gap = dragPlaces(tester).held!.lead.motion.frame.target.top;
          final index = before == null ? after.length : after.indexOf(before);
          expect(gap, 60.0 * index, reason: '$after');
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          expect(dropped, [index], reason: '$after');
          await tester.pumpAndSettle(dragFrame);
        }

        // It opened between b and c.
        await check(['z', 'a', 'b', 'c', 'd'], before: 'c');
        await check(['b', 'c', 'd'], before: 'c');
        await check(['a', 'b', 'd'], before: 'd');
        await check(['a', 'b'], before: null);
        await check(['c', 'a', 'b', 'd'], before: 'c');
        expectDragRest(tester);
      },
    );
  }

  testWidgets(
    'a drop into a list the app has emptied in place in the same frame '
    'lands in it',
    (tester) async {
      late StateSetter change;
      final items = [for (var i = 0; i < 6; i++) 'row $i'];
      await tester.pumpWidget(
        dragApp(
          StatefulBuilder(
            builder: (context, setState) {
              change = setState;
              return Row(
                children: [
                  MotionDragSource<String>(
                    item: 'thing',
                    child: dragTile('thing'),
                  ),
                  Expanded(
                    child: CustomScrollView(
                      slivers: [
                        SliverMotionDragList<String>(
                          items: items,
                          itemBuilder: (context, item) => dragTile(item),
                          onDrop: (drop) => setState(() {
                            items.insert(
                              math.min(drop.index, items.length),
                              drop.items.single,
                            );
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
      final to = dragCenter(tester, 'row 4');
      final finger = await liftThing(tester, 'thing');
      await finger.moveTo(to);
      await tester.pump(dragFrame);
      change(items.clear);
      await finger.moveTo(to + const Offset(0, 40));
      await finger.up();
      await tester.pumpAndSettle(dragFrame);
      expect(items, ['thing']);
      expectDragRest(tester);
    },
  );

  testWidgets(
    'under Reduce Motion a thing flies nowhere: it goes from the hand as '
    'it comes to its place',
    (tester) async {
      const red = Color(0xFFFF0000);
      const black = Color(0xFF000000);
      await tester.pumpWidget(
        dragApp(
          const MotionTraitsOverride(
            reduceMotion: true,
            child: ColoredBox(
              color: black,
              child: Align(
                alignment: Alignment.topLeft,
                child: MotionDragSource<String>(
                  item: 'a',
                  child: ColoredBox(
                    color: red,
                    child: SizedBox(width: 100, height: 60, child: Text('a')),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      const home = Offset(80, 45);
      const hand = Offset(480, 345);
      final finger = await liftThing(tester, 'a');
      await carryThing(
        tester,
        finger,
        const Offset(50, 30),
        const Offset(450, 330),
      );
      expect(await _shown(tester, home), black);
      expect(await _shown(tester, hand), red);
      await finger.up();
      final reds = <(double, double, double)>[(0, 0, 1)];
      while (dragPlaces(tester).running.isNotEmpty) {
        await tester.pump(dragFrame);
        reds.add((
          (await _shown(tester, home)).r,
          (await _shown(tester, Offset.lerp(home, hand, 0.5)!)).r,
          (await _shown(tester, hand)).r,
        ));
      }
      for (final (i, (at, between, held)) in reds.indexed) {
        expect(between, 0, reason: '$i');
        if (i == 0) continue;
        final (last, _, lastHeld) = reds[i - 1];
        expect(at, greaterThanOrEqualTo(last), reason: '$i');
        expect(at - last, lessThan(0.4), reason: '$i');
        expect(held, lessThanOrEqualTo(lastHeld), reason: '$i');
        expect(lastHeld - held, lessThan(0.4), reason: '$i');
      }
      await tester.pumpAndSettle(dragFrame);
      expect(await _shown(tester, home), red);
      expect(await _shown(tester, hand), black);
      expectDragRest(tester);
    },
  );

  testWidgets(
    'under Reduce Motion a row that goes from its list into a target fades '
    'where the hand let it go',
    (tester) async {
      const red = Color(0xFFFF0000);
      var items = ['a', 'b'];
      await tester.pumpWidget(
        dragApp(
          MotionTraitsOverride(
            reduceMotion: true,
            child: StatefulBuilder(
              builder: (context, setState) => Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: CustomScrollView(
                      slivers: [
                        SliverMotionDragList<String>(
                          items: items,
                          itemBuilder: (context, item) => ColoredBox(
                            color: item == 'a' ? red : const Color(0xFF000000),
                            child: SizedBox(height: 60, child: Text(item)),
                          ),
                          onDrop: (_) {},
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: MotionDropTarget<String>(
                      onDrop: (drop) => setState(
                        () => items = [
                          for (final item in items)
                            if (!drop.items.contains(item)) item,
                        ],
                      ),
                      child: const SizedBox(height: 200),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      const hand = Offset(600, 110);
      final finger = await liftThing(tester, 'a');
      await carryThing(tester, finger, dragCenter(tester, 'a'), hand);
      const at = Offset(620, 90);
      var held = (await _shown(tester, at)).r;
      expect(held, 1);
      await finger.up();
      while (dragPlaces(tester).running.isNotEmpty) {
        await tester.pump(dragFrame);
        final last = held;
        held = (await _shown(tester, at)).r;
        expect(held, lessThanOrEqualTo(last));
        expect(last - held, lessThan(0.4));
      }
      expect(held, 0);
      expect(items, ['b']);
      await tester.pumpAndSettle(dragFrame);
      expectDragRest(tester);
    },
  );

  for (final (operation, frames) in [
    for (final operation in MotionDragOperation.values)
      for (final frames in [0, 3, 8, 14]) (operation, frames),
  ]) {
    testWidgets(
      'under Reduce Motion a thing picked up again to ${operation.name}, '
      '$frames frames after its drop, leaves its place, and what the hand had '
      'of it goes on fading',
      (tester) async {
        const red = Color(0xFFFF0000);
        const black = Color(0xFF000000);
        await tester.pumpWidget(
          dragApp(
            MotionTraitsOverride(
              reduceMotion: true,
              child: ColoredBox(
                color: black,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: MotionDragSource<String>(
                    item: 'a',
                    operations: {operation},
                    child: const ColoredBox(
                      color: red,
                      child: SizedBox(width: 100, height: 60, child: Text('a')),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        const home = Offset(80, 45);
        const hand = Offset(480, 345);
        final finger = await liftThing(tester, 'a');
        await carryThing(
          tester,
          finger,
          const Offset(50, 30),
          const Offset(450, 330),
        );
        await finger.up();
        var at = operation == .copy ? 1.0 : 0.0;
        var held = 1.0;
        Future<void> look(String when) async {
          await tester.pump(dragFrame);
          final (lastAt, lastHeld) = (at, held);
          at = (await _shown(tester, home)).r;
          held = (await _shown(tester, hand)).r;
          expect(at, greaterThanOrEqualTo(lastAt), reason: when);
          expect(at - lastAt, lessThan(0.4), reason: when);
          expect(held, lessThanOrEqualTo(lastHeld), reason: when);
          expect(lastHeld - held, lessThan(0.4), reason: when);
        }

        await look('dropped');
        for (var i = 0; i < frames; i++) {
          await look('$i after the drop');
        }
        // A mouse lifts at once.
        final mouse = await tester.startGesture(
          const Offset(50, 30),
          kind: PointerDeviceKind.mouse,
        );
        await mouse.moveBy(const Offset(5, 0));
        await mouse.moveBy(const Offset(-5, 0));
        expect(dragPlaces(tester).held, isNotNull);
        for (var i = 0; i < 40; i++) {
          await look('$i after the lift');
        }
        expect((at, held), (1, 0));
        await mouse.up();
        await tester.pumpAndSettle(dragFrame);
        expect(await _shown(tester, home), red);
        expectDragRest(tester);
      },
    );
  }

  testWidgets(
    'under Reduce Motion a row that is back in its list shows as it scrolls '
    'out of view and in again',
    (tester) async {
      const red = Color(0xFFFF0000);
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        dragApp(
          MotionTraitsOverride(
            reduceMotion: true,
            child: CustomScrollView(
              controller: controller,
              slivers: [
                SliverMotionDragList<String>(
                  items: [for (var i = 0; i < 100; i++) 'row $i'],
                  itemBuilder: (context, item) => ColoredBox(
                    color: red,
                    child: SizedBox(height: 60, child: Text(item)),
                  ),
                  onDrop: (_) {},
                ),
              ],
            ),
          ),
        ),
      );
      const row = Offset(400, 90);
      final finger = await liftThing(tester, 'row 1');
      await carryThing(tester, finger, row, const Offset(400, 480));
      await finger.cancel();
      for (var i = 0; i < 6; i++) {
        await tester.pump(dragFrame);
      }
      expect((await _shown(tester, row)).r, greaterThan(0));
      controller.jumpTo(3000);
      await tester.pump(dragFrame);
      controller.jumpTo(0);
      await tester.pump(dragFrame);
      expect(dragPlaces(tester).running, isNotEmpty);
      while (dragPlaces(tester).running.isNotEmpty) {
        expect((await _shown(tester, row)).r, 1);
        await tester.pump(dragFrame);
      }
      await tester.pumpAndSettle(dragFrame);
      expectDragRest(tester);
    },
  );

  testWidgets(
    'a thing that went into a place and that the app keeps comes back to '
    'view where it lay',
    (tester) async {
      const red = Color(0xFFFF0000);
      await tester.pumpWidget(
        dragApp(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const MotionDragSource<String>(
                item: 'a',
                child: ColoredBox(
                  color: red,
                  child: SizedBox(width: 100, height: 60, child: Text('a')),
                ),
              ),
              const SizedBox(height: 200),
              MotionDropTarget<String>(
                onDrop: (_) {},
                child: dragTile('target'),
              ),
            ],
          ),
        ),
      );
      const at = Offset(80, 45);
      final finger = await liftThing(tester, 'a');
      await carryThing(
        tester,
        finger,
        const Offset(50, 30),
        dragCenter(tester, 'target'),
      );
      await finger.up();
      while (dragPlaces(tester).running.isNotEmpty) {
        expect((await _shown(tester, at)).r, 0);
        await tester.pump(dragFrame);
      }
      final reds = <double>[];
      while (tester.binding.hasScheduledFrame) {
        await tester.pump(dragFrame);
        reds.add((await _shown(tester, at)).r);
      }
      expect(reds.first, lessThan(0.5));
      expect(reds.last, 1);
      expect(reds.length, greaterThan(4));
      expectDragRest(tester);
    },
  );

  testWidgets('a screen reader is offered the places that take the thing and '
      'that can be got to, and none for one that cannot be picked up', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    Widget place(String name, {bool accepts = true, bool receives = true}) =>
        MotionDropTarget<String>(
          semanticLabel: name,
          accepts: (_) => accepts,
          onDrop: receives ? (_) {} : null,
          onSpringLoad: () {},
          child: const SizedBox(width: 50, height: 20),
        );
    await tester.pumpWidget(
      dragApp(
        Column(
          children: [
            MotionDragSource<String>(item: 'a', child: dragTile('a')),
            MotionDragSource<String>(
              item: 'fixed',
              enabled: false,
              child: dragTile('fixed'),
            ),
            place('Takes'),
            place('Refuses', accepts: false),
            place('Opens', receives: false),
            // A tab that does not show.
            Offstage(
              child: TickerMode(enabled: false, child: place('Hidden')),
            ),
            // The panes of an app's own switcher.
            IndexedStack(
              index: 1,
              children: [place('Behind'), place('In front')],
            ),
          ],
        ),
      ),
    );
    await tester.pump(dragFrame);
    await tester.pump(dragFrame);
    Set<String?> offered(String name) => {
      for (final id
          in tester
                  .getSemantics(find.text(name))
                  .getSemanticsData()
                  .customSemanticsActionIds ??
              const <int>[])
        CustomSemanticsAction.getAction(id)!.label,
    };
    expect(offered('a'), {'Move to Takes', 'Move to In front'});
    expect(offered('fixed'), isEmpty);
    semantics.dispose();
  });

  testWidgets('things of sources of their own are carried together, each from '
      'its place and back to it', (tester) async {
    const names = ['a', 'b', 'c'];
    await tester.pumpWidget(
      dragApp(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, name) in names.indexed)
              MotionDragSource<String>(
                item: name,
                carries: () => names,
                child: dragTile(name, width: 100.0 + 40 * i),
              ),
          ],
        ),
      ),
    );
    final before = [for (final name in names) tester.getRect(find.text(name))];
    final finger = await liftThing(tester, 'b');
    await tester.pump(const Duration(seconds: 1));
    final held = dragPlaces(tester).held!;
    expect(held.items, names);
    expect(
      [for (final item in held.carried) item.size.width],
      [140, 100, 180],
    );
    final top = dragCenter(tester, 'b');
    expect(
      dragCenter(tester, 'a').dy - top.dy,
      moreOrLessEquals(7, epsilon: 0.5),
    );
    expect(
      dragCenter(tester, 'c').dy - top.dy,
      moreOrLessEquals(14, epsilon: 0.5),
    );
    await finger.cancel();
    await tester.pumpAndSettle(dragFrame);
    expect(
      [for (final name in names) tester.getRect(find.text(name))],
      before,
    );
    expectDragRest(tester);
  });

  testWidgets('a control that shows its thing elsewhere, and larger, lifts it '
      'from there', (tester) async {
    late BuildContext inner;
    var lifted = false;
    await tester.pumpWidget(
      dragApp(
        Align(
          alignment: Alignment.topLeft,
          child: MotionDragSource<String>(
            item: 'a',
            child: SizedBox(
              width: 200,
              height: 100,
              child: Stack(
                children: [
                  Positioned(
                    left: 20,
                    top: 50,
                    child: Builder(
                      builder: (context) {
                        inner = context;
                        return dragTile('a', width: 40, height: 20);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    expect(MotionDragSource.lifts(inner, at: const Offset(30, 55)), isTrue);
    final finger = await tester.startGesture(
      const Offset(30, 55),
      pointer: 9,
    );
    // Its part, 40 by 20 at (20, 50), shows twice as large at (300, 200).
    const drawn = Rect.fromLTWH(300, 200, 80, 40);
    lifted = MotionDragSource.lift(
      inner,
      pointer: 9,
      at: const Offset(310, 210),
      drawn: drawn,
    );
    expect(lifted, isTrue);
    final motion = dragPlaces(tester).held!.lead.motion;
    // The whole is then 400 by 200, with that part where it shows.
    expect(
      motion.frame.valueAt(motion.now),
      const Rect.fromLTWH(260, 100, 400, 200),
    );
    expect(MotionDragSource.lifts(inner, at: const Offset(30, 55)), isFalse);
    await finger.cancel();
    await tester.pumpAndSettle(dragFrame);
    expectDragRest(tester);

    // A finger that has gone off it since has it as it lay under the finger,
    // wherever it shows meanwhile.
    final gone = await tester.startGesture(const Offset(30, 55), pointer: 10);
    const at = Offset(330, 400);
    lifted = MotionDragSource.lift(
      inner,
      pointer: 10,
      at: at,
      landed: const Offset(30, 55),
      drawn: drawn,
    );
    expect(lifted, isTrue);
    final held = dragPlaces(tester).held!.lead.motion;
    expect(
      held.frame.valueAt(held.now),
      const Rect.fromLTWH(260, 100, 400, 200),
      reason: 'it sets out from where it shows',
    );
    await tester.pumpAndSettle(dragFrame);
    expect(
      held.frame.valueAt(held.now),
      const Rect.fromLTWH(0, 0, 200, 100).shift(at - const Offset(30, 55)),
    );
    await gone.cancel();
    await tester.pumpAndSettle(dragFrame);
    expectDragRest(tester);
  });
}

/// Draws a lifted thing larger, and keeps what it is told of the focus.
final class _Look() extends MotionDragLook {
  @override
  double get scale => 1.5;

  @override
  Widget source(
    BuildContext context, {
    required Map<CustomSemanticsAction, VoidCallback> actions,
    required bool focused,
    required BorderRadius borderRadius,
    required Widget child,
  }) => _Focused(focused: focused, child: child);
}

class const _Focused({required final bool focused, required final Widget child})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => child;
}
