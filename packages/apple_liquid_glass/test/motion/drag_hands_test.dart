// What a list and a grid do under the hand: which gap opens, what scrolls into
// view, what the hand shows, and what may be picked up at all.

import 'dart:ui' show PointerDeviceKind;

import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_session.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 16);

Widget _app(Widget child, {TextDirection direction = TextDirection.ltr}) =>
    WidgetsApp(
      color: const Color(0xFF000000),
      debugShowCheckedModeBanner: false,
      pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
        settings: settings,
        transitionDuration: Duration.zero,
        pageBuilder: (context, _, _) => builder(context),
      ),
      home: Directionality(textDirection: direction, child: child),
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

void _expectRest(WidgetTester tester) {
  expect(_places(tester).running, isEmpty);
  expect(tester.binding.hasScheduledFrame, isFalse);
  expect(tester.takeException(), isNull);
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

void main() {
  for (final grid in [false, true]) {
    testWidgets('a ${grid ? 'grid' : 'list'} without an onDrop gives and takes '
        'nothing', (tester) async {
      const items = ['a', 'b', 'c'];
      final dropped = <String>[];
      await tester.pumpWidget(
        _app(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 200,
                child: grid
                    ? MotionDragLayout<String>(
                        items: items,
                        itemBuilder: (context, item) => _tile(item),
                        layoutBuilder: (context, children) => Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: children,
                        ),
                      )
                    : CustomScrollView(
                        slivers: [
                          SliverMotionDragList<String>(
                            items: items,
                            itemBuilder: (context, item) => _tile(item),
                          ),
                        ],
                      ),
              ),
              MotionDragSource<String>(item: 'other', child: _tile('other')),
              MotionDropTarget<String>(
                onDrop: (drop) => dropped.addAll(drop.items),
                child: _tile('target'),
              ),
            ],
          ),
        ),
      );
      final at = _center(tester, 'b');
      var finger = await _lift(tester, 'b');
      expect(_places(tester).held, isNull);
      await _carry(tester, finger, at, _center(tester, 'target'));
      await finger.up();
      await tester.pumpAndSettle(_frame);
      expect(dropped, isEmpty);

      finger = await _lift(tester, 'other');
      await _carry(tester, finger, _center(tester, 'other'), at);
      await tester.pump(const Duration(milliseconds: 700));
      expect(_center(tester, 'b'), at);
      expect(_center(tester, 'c'), at + const Offset(0, 60));
      await finger.up();
      await tester.pumpAndSettle(_frame);
      _expectRest(tester);
    });
  }

  testWidgets('of several copied together none goes to a list that has one of '
      'them', (tester) async {
    var two = ['a', 'z'];
    await tester.pumpWidget(
      _app(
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
                      itemBuilder: (context, item) => _tile(item),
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
                      itemBuilder: (context, item) => _tile('$item there'),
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
    final finger = await _lift(tester, 'b');
    await _carry(tester, finger, const Offset(200, 90), const Offset(600, 60));
    await finger.up();
    await tester.pumpAndSettle(_frame);
    expect(two, ['a', 'z']);
    _expectRest(tester);
  });

  testWidgets('the keys scroll a long list to the gap they open', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        CustomScrollView(
          slivers: [
            SliverMotionDragList<String>(
              items: [for (var i = 0; i < 40; i++) 'row $i'],
              itemBuilder: (context, item) => _tile(item),
              onDrop: (_) {},
            ),
          ],
        ),
      ),
    );
    _places(tester).homes
        .firstWhere((home) => home.item == 'row 0')
        .takeFocus();
    await tester.pump(_frame);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump(_frame);
    for (var i = 0; i < 20; i++) {
      await _press(tester, LogicalKeyboardKey.arrowDown);
      final screen = Offset.zero & const Size(800, 600);
      final held = _places(tester).held!.lead.motion.frame.target;
      expect(
        screen.intersect(held).height,
        moreOrLessEquals(60, epsilon: 0.5),
        reason: 'after ${i + 1} steps it is seen whole',
      );
    }
    await _press(tester, LogicalKeyboardKey.escape);
    _expectRest(tester);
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
      _app(
        Column(
          children: [
            MotionDragSource<String>(
              item: 'a',
              child: CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.space): () =>
                      pressed++,
                },
                child: Focus(focusNode: button, child: _tile('a')),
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
      await tester.pump(_frame);
    }

    button.requestFocus();
    await tester.pump(_frame);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump(_frame);
    expect(pressed, 1);
    expect(_places(tester).held, isNull);
    await shifted();
    expect(_places(tester).held?.items, ['a']);
    await _press(tester, LogicalKeyboardKey.escape);

    field.requestFocus();
    await tester.pump(_frame);
    await shifted();
    expect(_places(tester).held, isNull);
    field.unfocus();
    await tester.pumpAndSettle(_frame);
  });

  testWidgets('a look is told of the thing the keys are at, and of it alone', (
    tester,
  ) async {
    final look = _Look();
    await tester.pumpWidget(
      _app(
        MotionDragScope(
          look: look,
          child: Column(
            children: [
              MotionDragSource<String>(item: 'a', child: _tile('a')),
              MotionDragSource<String>(item: 'b', child: _tile('b')),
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
    await tester.pumpAndSettle(_frame);
    expect(focused(), [false, false]);
  });

  testWidgets('what is caught in flight is as lifted as it was, and what was '
      'left of the flight is over', (tester) async {
    await tester.pumpWidget(
      _app(
        MotionDragScope(
          look: _Look(),
          child: Align(
            alignment: Alignment.topLeft,
            child: MotionDragSource<String>(item: 'a', child: _tile('a')),
          ),
        ),
      ),
    );
    var finger = await _lift(tester, 'a');
    await _carry(tester, finger, const Offset(50, 30), const Offset(200, 400));
    await finger.up();
    for (var i = 0; i < 5; i++) {
      await tester.pump(_frame);
    }
    final flying = _places(tester).running.single;
    final lift = flying.lead.motion.lift.value;
    expect(lift, inExclusiveRange(0.2, 1));
    final width = tester.getRect(find.text('a')).width;
    finger = await tester.startGesture(
      const Offset(50, 30),
      kind: PointerDeviceKind.mouse,
    );
    await finger.moveBy(const Offset(0, 5));
    final held = _places(tester).held!;
    expect(held.lead.motion.lift.value, moreOrLessEquals(lift, epsilon: 0.02));
    expect(_places(tester).running, [held]);
    await tester.pump(_frame);
    expect(
      tester.getRect(find.text('a')).width,
      moreOrLessEquals(width, epsilon: width * 0.06),
    );
    await finger.cancel();
    await tester.pumpAndSettle(_frame);
    _expectRest(tester);
  });

  testWidgets('the hand shows the preview alone, and as it lands the thing is '
      'itself again', (tester) async {
    const red = Color(0xFFFF0000);
    const blue = Color(0xFF0000FF);
    await tester.pumpWidget(
      _app(
        Align(
          alignment: Alignment.topLeft,
          child: MotionDragSource<String>(
            item: 'a',
            preview: (context) => const ColoredBox(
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
    while (_places(tester).held == null) {
      await tester.pump(_frame);
    }
    // It turns into it: on the way neither is there alone.
    final mixed = <Color>{};
    for (var i = 0; i < 30; i++) {
      await tester.pump(_frame);
      mixed.add(await _shown(tester, at));
    }
    expect(mixed.length, greaterThan(3));
    expect(await _shown(tester, at), blue);
    await finger.moveTo(const Offset(350, 330));
    await tester.pump(_frame);
    expect(await _shown(tester, at + const Offset(300, 300)), blue);
    await finger.up();
    await tester.pumpAndSettle(_frame);
    expect(await _shown(tester, at), red);
    _expectRest(tester);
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
        _app(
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
      final folder = _center(tester, 'folder');
      // Along the list, from its start.
      final way = _center(tester, 'c') - folder;
      final extent = way.distance;
      for (final (share, ends) in [
        (-0.3, 1),
        (-0.22, 'in'),
        (0.22, 'in'),
        (0.3, 2),
      ]) {
        did.clear();
        final from = _center(tester, 'thing');
        final finger = await _lift(tester, 'thing');
        // From aside, so that no other row gives way before.
        final aside = axis == Axis.vertical
            ? const Offset(-300, 0)
            : const Offset(0, -200);
        await finger.moveTo(from + aside);
        await tester.pump(_frame);
        await finger.moveTo(folder + way / extent * (extent * share));
        await tester.pump(_frame);
        await finger.up();
        await tester.pumpAndSettle(_frame);
        expect(did, [ends], reason: '$share');
      }
      _expectRest(tester);
    });
  }

  testWidgets('over rows that take a drop themselves a gap waits for the '
      'finger, not for the middle of the thing', (tester) async {
    final did = <Object>[];
    final into = <String>[];
    await tester.pumpWidget(
      _app(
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
      await tester.pump(_frame);
    }
    // The finger comes to the middle of the next row, which is still there.
    for (var y = 75.0; y <= 120; y += 3) {
      await finger.moveTo(Offset(400, y));
      await tester.pump(_frame);
    }
    await tester.pump(const Duration(milliseconds: 600));
    expect(_center(tester, 'f1').dy, 120);
    await finger.up();
    await tester.pumpAndSettle(_frame);
    expect(into, ['f1']);
    expect(did, isEmpty);
    _expectRest(tester);
  });

  for (final direction in TextDirection.values) {
    testWidgets('a thing goes after the last of a row of tiles, and below the '
        'last of a column of them, ${direction.name}', (tester) async {
      for (final wide in [true, false]) {
        final dropped = <int>[];
        await tester.pumpWidget(
          _app(
            direction: direction,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MotionDragSource<String>(item: 'thing', child: _tile('thing')),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 400),
                  child: SizedBox(
                    width: 700,
                    child: MotionDragLayout<String>(
                      items: const ['a', 'b', 'c'],
                      itemBuilder: (context, item) => _tile(item),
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
        final last = _center(tester, 'c');
        final next = last * 2 - _center(tester, 'b');
        for (final (at, index) in [(next, 3), (last, 2)]) {
          dropped.clear();
          final from = _center(tester, 'thing');
          final finger = await _lift(tester, 'thing');
          // In at once, so that no gap opens on its way.
          await finger.moveTo(from + const Offset(0, -10));
          await finger.moveTo(at);
          await tester.pump(_frame);
          await finger.up();
          expect(dropped, [index], reason: 'wide: $wide, at $at');
          await tester.pumpAndSettle(_frame);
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
        _app(
          MotionHapticScope(
            player: recorder,
            child: CustomScrollView(
              slivers: [
                SliverMotionDragList<String>(
                  items: const ['a', 'b', 'c', 'd', 'e'],
                  itemBuilder: (context, item) => _tile(item),
                  onDrop: (_) {},
                ),
              ],
            ),
          ),
        ),
      );
      final at = _center(tester, 'a');
      final finger = await _lift(tester, 'a');
      expect(recorder.played, [MotionHaptic.mediumImpact]);
      for (var gap = 1; gap < 4; gap++) {
        await finger.moveTo(at + Offset(0, 60.0 * gap));
        await tester.pump(_frame);
        expect(recorder.played, hasLength(gap + 1), reason: '$gap');
        expect(recorder.played.last, MotionHaptic.selection);
        await finger.moveTo(at + Offset(3, 60.0 * gap + 4));
        await tester.pump(const Duration(milliseconds: 400));
        expect(recorder.played, hasLength(gap + 1), reason: '$gap');
      }
      await finger.cancel();
      await tester.pumpAndSettle(_frame);
      _expectRest(tester);
    },
  );

  testWidgets('the gap the keys have opened stays with the row after it as the '
      'app changes the list', (tester) async {
    late StateSetter change;
    var items = ['a', 'b', 'c', 'd'];
    final dropped = <int>[];
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) {
            change = setState;
            return Row(
              children: [
                MotionDragSource<String>(item: 'thing', child: _tile('thing')),
                Expanded(
                  child: CustomScrollView(
                    slivers: [
                      SliverMotionDragList<String>(
                        items: items,
                        itemBuilder: (context, item) => _tile(item),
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
    Future<void> check(List<String> after, {required String? before}) async {
      change(() => items = ['a', 'b', 'c', 'd']);
      await tester.pumpAndSettle(_frame);
      dropped.clear();
      _places(
        tester,
      ).homes.firstWhere((home) => home.item == 'thing').takeFocus();
      await tester.pump(_frame);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump(_frame);
      await _press(tester, LogicalKeyboardKey.arrowRight);
      while (_places(tester).held!.site!.positionOf(_places(tester).held!) !=
          (3, 5)) {
        await _press(tester, LogicalKeyboardKey.arrowUp);
      }
      change(() => items = after);
      await tester.pumpAndSettle(_frame);
      final gap = _places(tester).held!.lead.motion.frame.target.top;
      final index = before == null ? after.length : after.indexOf(before);
      expect(gap, 60.0 * index, reason: '$after');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(dropped, [index], reason: '$after');
      await tester.pumpAndSettle(_frame);
    }

    // It opened between b and c.
    await check(['z', 'a', 'b', 'c', 'd'], before: 'c');
    await check(['b', 'c', 'd'], before: 'c');
    await check(['a', 'b', 'd'], before: 'd');
    await check(['a', 'b'], before: null);
    await check(['c', 'a', 'b', 'd'], before: 'c');
    _expectRest(tester);
  });

  testWidgets(
    'under Reduce Motion a thing flies nowhere: it goes from the hand as '
    'it comes to its place',
    (tester) async {
      const red = Color(0xFFFF0000);
      const black = Color(0xFF000000);
      await tester.pumpWidget(
        _app(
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
      final finger = await _lift(tester, 'a');
      await _carry(
        tester,
        finger,
        const Offset(50, 30),
        const Offset(450, 330),
      );
      expect(await _shown(tester, home), black);
      expect(await _shown(tester, hand), red);
      await finger.up();
      final reds = <(double, double, double)>[];
      while (_places(tester).running.isNotEmpty) {
        await tester.pump(_frame);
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
      await tester.pumpAndSettle(_frame);
      expect(await _shown(tester, home), red);
      expect(await _shown(tester, hand), black);
      _expectRest(tester);
    },
  );

  testWidgets(
    'a thing that went into a place and that the app keeps comes back to '
    'view where it lay',
    (tester) async {
      const red = Color(0xFFFF0000);
      await tester.pumpWidget(
        _app(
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
              MotionDropTarget<String>(onDrop: (_) {}, child: _tile('target')),
            ],
          ),
        ),
      );
      const at = Offset(80, 45);
      final finger = await _lift(tester, 'a');
      await _carry(
        tester,
        finger,
        const Offset(50, 30),
        _center(tester, 'target'),
      );
      await finger.up();
      while (_places(tester).running.isNotEmpty) {
        expect((await _shown(tester, at)).r, 0);
        await tester.pump(_frame);
      }
      final reds = <double>[];
      while (tester.binding.hasScheduledFrame) {
        await tester.pump(_frame);
        reds.add((await _shown(tester, at)).r);
      }
      expect(reds.first, lessThan(0.5));
      expect(reds.last, 1);
      expect(reds.length, greaterThan(4));
      _expectRest(tester);
    },
  );

  testWidgets('a screen reader is offered the places that take the thing and '
      'that can be got to, and none for one that cannot be picked up', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    Widget place(String name, {bool accepts = true, bool receives = true}) =>
        MotionDropTarget<String>(
          label: name,
          accepts: (_) => accepts,
          onDrop: receives ? (_) {} : null,
          opens: () {},
          child: const SizedBox(width: 50, height: 20),
        );
    await tester.pumpWidget(
      _app(
        Column(
          children: [
            MotionDragSource<String>(item: 'a', child: _tile('a')),
            MotionDragSource<String>(
              item: 'fixed',
              enabled: false,
              child: _tile('fixed'),
            ),
            place('Takes'),
            place('Refuses', accepts: false),
            place('Opens', receives: false),
            // A tab that does not show.
            Offstage(
              child: TickerMode(enabled: false, child: place('Hidden')),
            ),
          ],
        ),
      ),
    );
    await tester.pump(_frame);
    await tester.pump(_frame);
    Set<String?> offered(String name) => {
      for (final id
          in tester
                  .getSemantics(find.text(name))
                  .getSemanticsData()
                  .customSemanticsActionIds ??
              const <int>[])
        CustomSemanticsAction.getAction(id)!.label,
    };
    expect(offered('a'), {'Move to Takes'});
    expect(offered('fixed'), isEmpty);
    semantics.dispose();
  });

  testWidgets('things of sources of their own are carried together, each from '
      'its place and back to it', (tester) async {
    const names = ['a', 'b', 'c'];
    await tester.pumpWidget(
      _app(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, name) in names.indexed)
              MotionDragSource<String>(
                item: name,
                carries: () => names,
                child: _tile(name, width: 100.0 + 40 * i),
              ),
          ],
        ),
      ),
    );
    final before = [for (final name in names) tester.getRect(find.text(name))];
    final finger = await _lift(tester, 'b');
    await tester.pump(const Duration(seconds: 1));
    final held = _places(tester).held!;
    expect(held.items, ['b', 'a', 'c']);
    expect(
      [for (final item in held.carried) item.size.width],
      [140, 100, 180],
    );
    final top = _center(tester, 'b');
    expect(_center(tester, 'a').dy - top.dy, moreOrLessEquals(7, epsilon: 0.5));
    expect(
      _center(tester, 'c').dy - top.dy,
      moreOrLessEquals(14, epsilon: 0.5),
    );
    await finger.cancel();
    await tester.pumpAndSettle(_frame);
    expect(
      [for (final name in names) tester.getRect(find.text(name))],
      before,
    );
    _expectRest(tester);
  });

  testWidgets('a control that shows its thing elsewhere, and larger, lifts it '
      'from there', (tester) async {
    late BuildContext inner;
    var lifted = false;
    await tester.pumpWidget(
      _app(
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
                        return _tile('a', width: 40, height: 20);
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
    final motion = _places(tester).held!.lead.motion;
    // The whole is then 400 by 200, with that part where it shows.
    expect(
      motion.frame.valueAt(motion.now),
      const Rect.fromLTWH(260, 100, 400, 200),
    );
    expect(MotionDragSource.lifts(inner, at: const Offset(30, 55)), isFalse);
    await finger.cancel();
    await tester.pumpAndSettle(_frame);
    _expectRest(tester);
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
