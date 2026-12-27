// What a drag comes to where something is in its way: another finger, an app
// that changes under it, a place that goes, keys that go past an end.

import 'dart:async' show unawaited;

import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_home.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/drags.dart';

/// The things and the places of a page, from its top down.
Widget _page(List<Widget> children) => dragApp(
  Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
);

void main() {
  testWidgets('a second finger lifts nothing while the first carries', (
    tester,
  ) async {
    final dropped = <String>[];
    await tester.pumpWidget(
      _page([
        MotionDragSource<String>(item: 'a', child: dragTile('a')),
        MotionDragSource<String>(item: 'b', child: dragTile('b')),
        MotionDropTarget<String>(
          onDrop: (drop) => dropped.addAll(drop.items),
          child: dragTile('target'),
        ),
      ]),
    );
    final first = await liftThing(tester, 'a');
    final second = await liftThing(tester, 'b');
    expect(dragPlaces(tester).held!.items, ['a']);
    await second.moveBy(const Offset(200, 200));
    await tester.pump(dragFrame);
    expect(dragCenter(tester, 'b'), const Offset(50, 90));
    await second.up();
    await carryThing(
      tester,
      first,
      const Offset(50, 30),
      dragCenter(tester, 'target'),
    );
    await first.up();
    await tester.pumpAndSettle(dragFrame);
    expect(dropped, ['a']);
    expectDragRest(tester);
  });

  testWidgets('a thing whose drags may do nothing stays where it is', (
    tester,
  ) async {
    await tester.pumpWidget(
      _page([
        MotionDragSource<String>(
          item: 'a',
          operations: const {},
          child: dragTile('a'),
        ),
      ]),
    );
    final finger = await liftThing(tester, 'a');
    await finger.moveBy(const Offset(200, 200));
    await tester.pump(dragFrame);
    expect(dragCenter(tester, 'a'), const Offset(50, 30));
    await finger.up();
    await tester.pumpAndSettle(dragFrame);
    expectDragRest(tester);
  });

  for (final (platform, key) in [
    (TargetPlatform.macOS, LogicalKeyboardKey.altLeft),
    (TargetPlatform.windows, LogicalKeyboardKey.controlLeft),
  ]) {
    testWidgets('on ${platform.name} a thing that may be copied is with '
        '${key.keyLabel}, and one that may not moves', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      final done = <(String, MotionDragOperation)>[];
      await tester.pumpWidget(
        _page([
          MotionDragSource<String>(
            item: 'both',
            operations: const {.move, .copy},
            child: dragTile('both'),
          ),
          MotionDragSource<String>(item: 'moves', child: dragTile('moves')),
          MotionDropTarget<String>(
            onDrop: (drop) => done.add((drop.items.single, drop.operation)),
            child: dragTile('target'),
          ),
        ]),
      );
      Future<void> send(String item, {required bool held}) async {
        final from = dragCenter(tester, item);
        if (held) await tester.sendKeyDownEvent(key);
        final finger = await liftThing(tester, item);
        if (held) await tester.sendKeyUpEvent(key);
        await carryThing(tester, finger, from, dragCenter(tester, 'target'));
        await finger.up();
        await tester.pumpAndSettle(dragFrame);
      }

      await send('both', held: false);
      await send('both', held: true);
      await send('moves', held: true);
      expect(done, [
        ('both', MotionDragOperation.move),
        ('both', MotionDragOperation.copy),
        ('moves', MotionDragOperation.move),
      ]);
      debugDefaultTargetPlatformOverride = null;
    });
  }

  testWidgets('of five things carried three show, one under the other', (
    tester,
  ) async {
    final all = [for (var i = 0; i < 5; i++) 'row $i'];
    await tester.pumpWidget(
      dragApp(
        CustomScrollView(
          slivers: [
            SliverMotionDragList<String>(
              items: all,
              carries: (_) => all,
              itemBuilder: (context, item) => dragTile(item),
              onDrop: (_) {},
            ),
          ],
        ),
      ),
    );
    final finger = await liftThing(tester, 'row 0');
    await tester.pump(const Duration(seconds: 1));
    final carried = dragPlaces(tester).held!.carried;
    expect(
      [for (final item in carried) item.motion.presence.value.round()],
      [1, 1, 1, 0, 0],
    );
    final top = dragCenter(tester, 'row 0');
    expect(
      [for (final name in all) (dragCenter(tester, name) - top).dy.round()],
      [0, 7, 14, 14, 14],
    );
    await finger.cancel();
    await tester.pumpAndSettle(dragFrame);
    for (final (i, name) in all.indexed) {
      expect(dragCenter(tester, name).dy, 30 + 60.0 * i);
    }
    expectDragRest(tester);
  });

  testWidgets('an app that goes under a drag takes it along, and the next one '
      'can be dragged in', (tester) async {
    final phases = <MotionDropPhase>[];
    final target = GlobalKey();
    Widget app({required bool shows}) => dragApp(
      Column(
        children: [
          MotionDragSource<String>(item: 'a', child: dragTile('a')),
          MotionDropTarget<String>(
            key: target,
            onDrop: (_) {},
            builder: (context, phase, child) {
              phases.add(phase);
              return child;
            },
            child: dragTile('target'),
          ),
        ],
      ),
    );
    await tester.pumpWidget(KeyedSubtree(child: app(shows: true)));
    final finger = await liftThing(tester, 'a');
    expect(phases.last, MotionDropPhase.offered);
    // Another app of its own around the same place.
    await tester.pumpWidget(Center(child: app(shows: true)));
    await tester.pump(dragFrame);
    expect(dragPlaces(tester).running, isEmpty);
    expect(phases.last, MotionDropPhase.idle);
    await finger.moveBy(const Offset(0, 40));
    await finger.up();
    await tester.pumpAndSettle(dragFrame);
    expectDragRest(tester);

    final next = await liftThing(tester, 'a');
    expect(dragPlaces(tester).held, isNotNull);
    await next.cancel();
    await tester.pumpAndSettle(dragFrame);
    expectDragRest(tester);
  });

  for (final list in [false, true]) {
    testWidgets(
      'a ${list ? 'list' : 'target'} that goes as a thing flies there '
      'leaves it fading where it is',
      (tester) async {
        late StateSetter change;
        var shows = true;
        var items = const ['x'];
        await tester.pumpWidget(
          dragApp(
            StatefulBuilder(
              builder: (context, setState) {
                change = setState;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MotionDragSource<String>(item: 'a', child: dragTile('a')),
                    const SizedBox(height: 200),
                    if (shows && list)
                      Expanded(
                        child: CustomScrollView(
                          slivers: [
                            SliverMotionDragList<String>(
                              items: items,
                              itemBuilder: (context, item) => dragTile(item),
                              onDrop: (drop) =>
                                  setState(() => items = drop.into(items)),
                            ),
                          ],
                        ),
                      )
                    else if (shows)
                      MotionDropTarget<String>(
                        onDrop: (_) {},
                        child: dragTile('target', width: 400),
                      ),
                  ],
                );
              },
            ),
          ),
        );
        final finger = await liftThing(tester, 'a');
        await carryThing(
          tester,
          finger,
          const Offset(50, 30),
          Offset(20, list ? 500 : 290),
        );
        await finger.up();
        for (var i = 0; i < 4; i++) {
          await tester.pump(dragFrame);
        }
        final motion = dragPlaces(tester).running.single.lead.motion;
        final before = motion.frame.valueAt(motion.now).center;
        change(() => shows = false);
        await tester.pump(dragFrame);
        await tester.pump(dragFrame);
        expect((motion.frame.target.center - before).distance, lessThan(60));
        var last = 1.0;
        while (dragPlaces(tester).running.isNotEmpty) {
          last = motion.presence.value;
          await tester.pump(dragFrame);
        }
        expect(last, lessThan(0.05), reason: 'it goes from sight, not at once');
        await tester.pumpAndSettle(dragFrame);
        expectDragRest(tester);
      },
    );
  }

  testWidgets('a thing whose place goes out of view as it flies there fades '
      'into the list', (tester) async {
    final things = ValueNotifier(['a', 'b', 'c', 'd', 'e', 'f', 'g']);
    addTearDown(things.dispose);
    await tester.pumpWidget(
      dragApp(
        ListenableBuilder(
          listenable: things,
          builder: (_, _) => CustomScrollView(
            slivers: [
              SliverMotionDragList<String>(
                items: things.value,
                onDrop: (drop) => things.value = drop.into(things.value),
                itemBuilder: (_, thing) => dragTile(thing),
              ),
            ],
          ),
        ),
      ),
    );
    final from = dragCenter(tester, 'a');
    final finger = await liftThing(tester, 'a');
    await carryThing(tester, finger, from, dragCenter(tester, 'd'));
    final session = dragPlaces(tester).held!;
    await finger.up();
    for (var i = 0; i < 4; i++) {
      await tester.pump(dragFrame);
    }
    final CarriedItem(:motion) = session.lead;
    expect(motion.presence.value, 1);
    // Further down than the list builds its rows.
    things.value = [for (var i = 0; i < 50; i++) '$i', ...things.value];
    var last = 1.0;
    for (var i = 0; i < 90 && !session.lead.done; i++) {
      last = motion.presence.value;
      await tester.pump(dragFrame);
    }
    expect(last, lessThan(0.05));
    await tester.pumpAndSettle(dragFrame);
    expect(things.value[50], 'b');
    expectDragRest(tester);
  });

  testWidgets('a place that lets a thing in as it is lifted and no more as it '
      'is dropped sends it home', (tester) async {
    var open = true;
    final dropped = <String>[];
    await tester.pumpWidget(
      _page([
        MotionDragSource<String>(item: 'a', child: dragTile('a')),
        MotionDropTarget<String>(
          accepts: (_) => open,
          onDrop: (drop) => dropped.addAll(drop.items),
          child: dragTile('target'),
        ),
      ]),
    );
    final finger = await liftThing(tester, 'a');
    await carryThing(
      tester,
      finger,
      const Offset(50, 30),
      dragCenter(tester, 'target'),
    );
    open = false;
    await finger.up();
    await tester.pumpAndSettle(dragFrame);
    expect(dropped, isEmpty);
    expect(dragCenter(tester, 'a'), const Offset(50, 30));
    expectDragRest(tester);
  });

  testWidgets('a source given another thing under the finger drops neither', (
    tester,
  ) async {
    late StateSetter change;
    var item = 'old';
    final dropped = <String>[];
    await tester.pumpWidget(
      dragApp(
        StatefulBuilder(
          builder: (context, setState) {
            change = setState;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MotionDragSource<String>(item: item, child: dragTile(item)),
                MotionDropTarget<String>(
                  onDrop: (drop) => dropped.addAll(drop.items),
                  child: dragTile('target'),
                ),
              ],
            );
          },
        ),
      ),
    );
    final finger = await liftThing(tester, 'old');
    await carryThing(
      tester,
      finger,
      const Offset(50, 30),
      dragCenter(tester, 'target'),
    );
    change(() => item = 'new');
    await tester.pump(dragFrame);
    await finger.up();
    await tester.pumpAndSettle(dragFrame);
    expect(dropped, isEmpty);
    expect(dragCenter(tester, 'new'), const Offset(50, 30));
    expectDragRest(tester);
  });

  testWidgets('a small target takes what is let go near it, as far as it says '
      'on each side', (tester) async {
    final dropped = <String>[];
    await tester.pumpWidget(
      dragApp(
        Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              child: MotionDragSource<String>(item: 'a', child: dragTile('a')),
            ),
            Positioned(
              left: 300,
              top: 300,
              child: MotionDropTarget<String>(
                reach: const EdgeInsets.fromLTRB(40, 10, 80, 20),
                onDrop: (drop) => dropped.addAll(drop.items),
                child: const SizedBox.square(dimension: 30),
              ),
            ),
          ],
        ),
      ),
    );
    for (final (at, takes) in const [
      (Offset(262, 315), true),
      (Offset(258, 315), false),
      (Offset(408, 315), true),
      (Offset(412, 315), false),
      (Offset(315, 292), true),
      (Offset(315, 288), false),
      (Offset(315, 348), true),
      (Offset(315, 352), false),
      // Past a corner.
      (Offset(400, 345), true),
    ]) {
      dropped.clear();
      final finger = await liftThing(tester, 'a');
      await carryThing(tester, finger, const Offset(50, 30), at);
      await finger.up();
      await tester.pumpAndSettle(dragFrame);
      expect(dropped, [if (takes) 'a'], reason: '$at');
    }
    expectDragRest(tester);
  });

  testWidgets('a list the app takes away as a thing of it is lifted leaves '
      'nothing behind', (tester) async {
    for (final asked in ['accepts', 'carries']) {
      var shows = true;
      late StateSetter set;
      void takeAway() => set(() => shows = false);
      await tester.pumpWidget(
        _page([
          StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return !shows
                  ? const SizedBox(height: 60)
                  : MotionDragLayout<String>(
                      key: ValueKey(asked),
                      items: const ['a', 'b'],
                      itemBuilder: (context, item) => dragTile(item),
                      layoutBuilder: (context, children) =>
                          Row(children: children),
                      onDrop: (_) {},
                      accepts: (_) {
                        if (asked == 'accepts') takeAway();
                        return true;
                      },
                      carries: (item) {
                        if (asked == 'carries') takeAway();
                        return [item];
                      },
                    );
            },
          ),
        ]),
      );
      final finger = await liftThing(tester, 'a');
      expect(shows, isFalse);
      expect(tester.takeException(), isNull, reason: asked);
      await finger.up();
      await tester.pumpAndSettle(dragFrame);
      expectDragRest(tester);
    }
    // Without semantics: with them the actions ask in a build too, where no app
    // can take anything away.
  }, semanticsEnabled: false);

  testWidgets(
    'read from the right, Tab goes from the place on the right to the '
    'one on the left',
    (tester) async {
      await tester.pumpWidget(
        dragApp(
          Directionality(
            textDirection: TextDirection.rtl,
            child: Column(
              children: [
                Row(
                  children: [
                    for (final name in ['first', 'second'])
                      MotionDropTarget<String>(
                        semanticLabel: name,
                        onDrop: (_) {},
                        child: dragTile(name),
                      ),
                  ],
                ),
                MotionDragSource<String>(item: 'a', child: dragTile('a')),
              ],
            ),
          ),
        ),
      );
      dragPlaces(tester).homes.single.takeFocus();
      await tester.pump(dragFrame);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump(dragFrame);
      for (final name in ['first', 'second', 'first']) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle(dragFrame);
        expect(dragPlaces(tester).held!.site!.semanticLabel, name);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle(dragFrame);
      expectDragRest(tester);
    },
  );

  testWidgets('Tab goes round the places both ways, and the arrows go to what '
      'lies there', (tester) async {
    Widget place(String name, double left, double top) => Positioned(
      left: left,
      top: top,
      child: MotionDropTarget<String>(onDrop: (_) {}, child: dragTile(name)),
    );
    await tester.pumpWidget(
      dragApp(
        Stack(
          children: [
            place('low', 300, 500),
            place('right', 600, 250),
            place('left', 0, 250),
            place('high', 300, 0),
            Positioned(
              left: 300,
              top: 250,
              child: MotionDragSource<String>(item: 'a', child: dragTile('a')),
            ),
          ],
        ),
      ),
    );
    dragPlaces(tester).homes.single.takeFocus();
    await tester.pump(dragFrame);
    Future<String?> press(LogicalKeyboardKey key, {bool shift = false}) async {
      if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(key);
      if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle(dragFrame);
      final over = dragPlaces(tester).held!.site;
      for (final name in ['low', 'right', 'left', 'high']) {
        if (over != null &&
            over.bounds ==
                tester.getRect(
                  find.byWidgetPredicate(
                    (w) =>
                        w is MotionDropTarget<String> &&
                        (w.child as SizedBox).child is Center &&
                        (((w.child as SizedBox).child! as Center).child!
                                    as Text)
                                .data ==
                            name,
                  ),
                )) {
          return name;
        }
      }
      return null;
    }

    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump(dragFrame);
    // In reading order.
    for (final name in ['high', 'left', 'right', 'low', 'high']) {
      expect(await press(LogicalKeyboardKey.tab), name);
    }
    for (final name in ['low', 'right', 'left', 'high', 'low']) {
      expect(await press(LogicalKeyboardKey.tab, shift: true), name);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle(dragFrame);

    for (final (key, name) in [
      (LogicalKeyboardKey.arrowUp, 'high'),
      (LogicalKeyboardKey.arrowDown, 'low'),
      (LogicalKeyboardKey.arrowLeft, 'left'),
      (LogicalKeyboardKey.arrowRight, 'right'),
    ]) {
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump(dragFrame);
      expect(await press(key), name);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle(dragFrame);
    }

    // With nowhere chosen yet, Shift+Tab begins at the end.
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump(dragFrame);
    expect(await press(LogicalKeyboardKey.tab, shift: true), 'low');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle(dragFrame);
    expectDragRest(tester);
  });

  testWidgets('Tab goes round the places from the right where the text runs '
      'that way', (tester) async {
    Widget place(String name, double left, double top) => Positioned(
      left: left,
      top: top,
      child: MotionDropTarget<String>(
        semanticLabel: name,
        onDrop: (_) {},
        child: dragTile(name),
      ),
    );
    await tester.pumpWidget(
      dragApp(
        Directionality(
          textDirection: TextDirection.rtl,
          child: Stack(
            children: [
              place('left', 0, 100),
              place('low', 300, 300),
              place('right', 600, 100),
              Positioned(
                left: 300,
                top: 200,
                child: MotionDragSource<String>(
                  item: 'a',
                  child: dragTile('a'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    dragPlaces(tester).homes.single.takeFocus();
    await tester.pump(dragFrame);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump(dragFrame);
    for (final name in ['right', 'left', 'low', 'right']) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle(dragFrame);
      expect(dragPlaces(tester).held!.site!.semanticLabel, name);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle(dragFrame);
    expectDragRest(tester);
  });

  testWidgets('a screen reader hears a place by its name alone, and nothing '
      'of one without a name', (tester) async {
    final semantics = tester.ensureSemantics();
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(supportsAnnounce: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      _page([
        MotionDragSource<String>(item: 'a', child: dragTile('a')),
        MotionDropTarget<String>(onDrop: (_) {}, child: dragTile('nameless')),
        MotionDropTarget<String>(
          semanticLabel: 'Done',
          onDrop: (_) {},
          child: dragTile('named'),
        ),
      ]),
    );
    Future<List<String>> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pump(dragFrame);
      return [for (final said in tester.takeAnnouncements()) said.message];
    }

    dragPlaces(tester).homes.single.takeFocus();
    await tester.pump(dragFrame);
    expect(await press(LogicalKeyboardKey.space), ['Picked up']);
    expect(await press(LogicalKeyboardKey.tab), isEmpty);
    expect(await press(LogicalKeyboardKey.tab), ['Done']);
    expect(await press(LogicalKeyboardKey.enter), ['Moved to Done']);
    await tester.pumpAndSettle(dragFrame);
    semantics.dispose();
  });

  testWidgets('a place that changes its name is offered by the new one', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    late StateSetter change;
    var (target, list, grid) = ('T', 'L', 'G');
    await tester.pumpWidget(
      dragApp(
        StatefulBuilder(
          builder: (context, setState) {
            change = setState;
            return Column(
              children: [
                // It is built once: the place tells it.
                const _Still(
                  child: MotionDragSource<String>(item: 'a', child: Text('a')),
                ),
                MotionDropTarget<String>(
                  semanticLabel: target,
                  onDrop: (_) {},
                  child: dragTile('target'),
                ),
                Expanded(
                  child: CustomScrollView(
                    slivers: [
                      SliverMotionDragList<String>(
                        items: const ['x'],
                        semanticLabel: list,
                        itemBuilder: (context, item) => dragTile(item),
                        onDrop: (_) {},
                      ),
                    ],
                  ),
                ),
                MotionDragLayout<String>(
                  items: const ['y'],
                  semanticLabel: grid,
                  itemBuilder: (context, item) => dragTile(item),
                  layoutBuilder: (context, children) =>
                      Wrap(children: children),
                  onDrop: (_) {},
                ),
              ],
            );
          },
        ),
      ),
    );
    await tester.pump(dragFrame);
    Set<String?> offered() => {
      for (final id
          in tester
                  .getSemantics(find.text('a'))
                  .getSemanticsData()
                  .customSemanticsActionIds ??
              const <int>[])
        CustomSemanticsAction.getAction(id)!.label,
    };
    Set<String> now() => {
      for (final to in [target, list, grid]) 'Move to $to',
    };
    expect(offered(), now());
    for (final renames in [
      () => target = 'T2',
      () => list = 'L2',
      () => grid = 'G2',
    ]) {
      change(renames);
      await tester.pump(dragFrame);
      await tester.pump(dragFrame);
      expect(offered(), now());
    }
    semantics.dispose();
  });

  testWidgets('the room around a thing counts in every size it is asked for', (
    tester,
  ) async {
    const margin = EdgeInsets.fromLTRB(1, 2, 4, 8);
    final thing = GlobalKey();
    await tester.pumpWidget(
      dragApp(
        Center(
          child: Builder(
            builder: (context) => DragHome(
              key: thing,
              item: 'a',
              source: const _Nothing(),
              margin: margin,
              child: const AspectRatio(aspectRatio: 2, child: Text('a')),
            ),
          ),
        ),
      ),
    );
    final box = tester.renderObject<RenderBox>(
      find.descendant(
        of: find.byKey(thing),
        matching: find.byWidgetPredicate(
          (w) => w is SingleChildRenderObjectWidget && '$w'.startsWith('_Home'),
        ),
      ),
    );
    // As padding of the same room around the same thing answers.
    final padded = RenderPadding(
      padding: margin,
      child: RenderAspectRatio(aspectRatio: 2),
    );
    for (final given in [3.0, 48.0, 101.0]) {
      expect(
        box.getMinIntrinsicWidth(given),
        padded.getMinIntrinsicWidth(given),
      );
      expect(
        box.getMaxIntrinsicWidth(given),
        padded.getMaxIntrinsicWidth(given),
      );
      expect(
        box.getMinIntrinsicHeight(given),
        padded.getMinIntrinsicHeight(given),
      );
      expect(
        box.getMaxIntrinsicHeight(given),
        padded.getMaxIntrinsicHeight(given),
      );
    }
    const constraints = BoxConstraints(maxWidth: 205, maxHeight: 400);
    expect(box.getDryLayout(constraints), const Size(205, 110));
    padded.dispose();
  });

  testWidgets('a drag that ends as a page opens under it is told to nothing '
      'on that page', (tester) async {
    // The keys that picked it up are gone with the page below.
    await tester.pumpWidget(
      _page([MotionDragSource<String>(item: 'a', child: dragTile('a'))]),
    );
    final context = tester.element(find.text('a'));
    dragPlaces(tester).homes.single.takeFocus();
    await tester.pump(dragFrame);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump(dragFrame);
    expect(dragPlaces(tester).held, isNotNull);
    unawaited(
      Navigator.of(context).push(
        PageRouteBuilder<void>(
          transitionDuration: Duration.zero,
          pageBuilder: (_, _, _) =>
              const Focus(autofocus: true, child: SizedBox.expand()),
        ),
      ),
    );
    await tester.pumpAndSettle(dragFrame);
    expectDragRest(tester);
  });
}

/// Builds [child] once.
class const _Still({required final Widget child}) extends StatefulWidget {
  @override
  State<_Still> createState() => _StillState();
}

class _StillState() extends State<_Still> {
  late final Widget _child = widget.child;

  @override
  Widget build(BuildContext context) => _child;
}

/// Gives nothing: for a thing that is only laid out.
class const _Nothing() implements DragSource {
  @override
  bool get mounted => true;

  @override
  Set<MotionDragOperation> get operations => const {};

  @override
  List<Object> carries(Object item) => [item];

  @override
  DropSite? get site => null;

  @override
  BorderRadius? cornersOf(BuildContext context, Object item) => null;

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
