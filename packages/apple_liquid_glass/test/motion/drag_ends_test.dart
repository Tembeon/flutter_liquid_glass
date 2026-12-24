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

/// A thing 60 high.
Widget _tile(String name, {double width = 100}) => SizedBox(
  width: width,
  height: 60,
  child: Center(child: Text(name)),
);

/// The things and the places of a page, from its top down.
Widget _page(List<Widget> children) => _app(
  Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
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

void _expectRest(WidgetTester tester) {
  expect(_places(tester).running, isEmpty);
  expect(tester.binding.hasScheduledFrame, isFalse);
  expect(tester.takeException(), isNull);
}

void main() {
  testWidgets('a second finger lifts nothing while the first carries', (
    tester,
  ) async {
    final dropped = <String>[];
    await tester.pumpWidget(
      _page([
        MotionDragSource<String>(item: 'a', child: _tile('a')),
        MotionDragSource<String>(item: 'b', child: _tile('b')),
        MotionDropTarget<String>(
          onDrop: (drop) => dropped.addAll(drop.items),
          child: _tile('target'),
        ),
      ]),
    );
    final first = await _lift(tester, 'a');
    final second = await _lift(tester, 'b');
    expect(_places(tester).held!.items, ['a']);
    await second.moveBy(const Offset(200, 200));
    await tester.pump(_frame);
    expect(_center(tester, 'b'), const Offset(50, 90));
    await second.up();
    await _carry(
      tester,
      first,
      const Offset(50, 30),
      _center(tester, 'target'),
    );
    await first.up();
    await tester.pumpAndSettle(_frame);
    expect(dropped, ['a']);
    _expectRest(tester);
  });

  testWidgets('a thing whose drags may do nothing stays where it is', (
    tester,
  ) async {
    await tester.pumpWidget(
      _page([
        MotionDragSource<String>(
          item: 'a',
          operations: const {},
          child: _tile('a'),
        ),
      ]),
    );
    final finger = await _lift(tester, 'a');
    await finger.moveBy(const Offset(200, 200));
    await tester.pump(_frame);
    expect(_center(tester, 'a'), const Offset(50, 30));
    await finger.up();
    await tester.pumpAndSettle(_frame);
    _expectRest(tester);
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
            child: _tile('both'),
          ),
          MotionDragSource<String>(item: 'moves', child: _tile('moves')),
          MotionDropTarget<String>(
            onDrop: (drop) => done.add((drop.items.single, drop.operation)),
            child: _tile('target'),
          ),
        ]),
      );
      Future<void> send(String item, {required bool held}) async {
        final from = _center(tester, item);
        if (held) await tester.sendKeyDownEvent(key);
        final finger = await _lift(tester, item);
        if (held) await tester.sendKeyUpEvent(key);
        await _carry(tester, finger, from, _center(tester, 'target'));
        await finger.up();
        await tester.pumpAndSettle(_frame);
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
      _app(
        CustomScrollView(
          slivers: [
            SliverMotionDragList<String>(
              items: all,
              carries: (_) => all,
              itemBuilder: (context, item) => _tile(item),
              onDrop: (_) {},
            ),
          ],
        ),
      ),
    );
    final finger = await _lift(tester, 'row 0');
    await tester.pump(const Duration(seconds: 1));
    final carried = _places(tester).held!.carried;
    expect(
      [for (final item in carried) item.motion.presence.value.round()],
      [1, 1, 1, 0, 0],
    );
    final top = _center(tester, 'row 0');
    expect(
      [for (final name in all) (_center(tester, name) - top).dy.round()],
      [0, 7, 14, 14, 14],
    );
    await finger.cancel();
    await tester.pumpAndSettle(_frame);
    for (final (i, name) in all.indexed) {
      expect(_center(tester, name).dy, 30 + 60.0 * i);
    }
    _expectRest(tester);
  });

  testWidgets('an app that goes under a drag takes it along, and the next one '
      'can be dragged in', (tester) async {
    final phases = <MotionDropPhase>[];
    final target = GlobalKey();
    Widget app({required bool shows}) => _app(
      Column(
        children: [
          MotionDragSource<String>(item: 'a', child: _tile('a')),
          MotionDropTarget<String>(
            key: target,
            onDrop: (_) {},
            builder: (context, phase, child) {
              phases.add(phase);
              return child;
            },
            child: _tile('target'),
          ),
        ],
      ),
    );
    await tester.pumpWidget(KeyedSubtree(child: app(shows: true)));
    final finger = await _lift(tester, 'a');
    expect(phases.last, MotionDropPhase.offered);
    // Another app of its own around the same place.
    await tester.pumpWidget(Center(child: app(shows: true)));
    await tester.pump(_frame);
    expect(_places(tester).running, isEmpty);
    expect(phases.last, MotionDropPhase.idle);
    await finger.moveBy(const Offset(0, 40));
    await finger.up();
    await tester.pumpAndSettle(_frame);
    _expectRest(tester);

    final next = await _lift(tester, 'a');
    expect(_places(tester).held, isNotNull);
    await next.cancel();
    await tester.pumpAndSettle(_frame);
    _expectRest(tester);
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
          _app(
            StatefulBuilder(
              builder: (context, setState) {
                change = setState;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MotionDragSource<String>(item: 'a', child: _tile('a')),
                    const SizedBox(height: 200),
                    if (shows && list)
                      Expanded(
                        child: CustomScrollView(
                          slivers: [
                            SliverMotionDragList<String>(
                              items: items,
                              itemBuilder: (context, item) => _tile(item),
                              onDrop: (drop) =>
                                  setState(() => items = drop.into(items)),
                            ),
                          ],
                        ),
                      )
                    else if (shows)
                      MotionDropTarget<String>(
                        onDrop: (_) {},
                        child: _tile('target', width: 400),
                      ),
                  ],
                );
              },
            ),
          ),
        );
        final finger = await _lift(tester, 'a');
        await _carry(
          tester,
          finger,
          const Offset(50, 30),
          Offset(20, list ? 500 : 290),
        );
        await finger.up();
        for (var i = 0; i < 4; i++) {
          await tester.pump(_frame);
        }
        final motion = _places(tester).running.single.lead.motion;
        final before = motion.frame.valueAt(motion.now).center;
        change(() => shows = false);
        await tester.pump(_frame);
        await tester.pump(_frame);
        expect((motion.frame.target.center - before).distance, lessThan(60));
        var last = 1.0;
        while (_places(tester).running.isNotEmpty) {
          last = motion.presence.value;
          await tester.pump(_frame);
        }
        expect(last, lessThan(0.05), reason: 'it goes from sight, not at once');
        await tester.pumpAndSettle(_frame);
        _expectRest(tester);
      },
    );
  }

  testWidgets('a place that lets a thing in as it is lifted and no more as it '
      'is dropped sends it home', (tester) async {
    var open = true;
    final dropped = <String>[];
    await tester.pumpWidget(
      _page([
        MotionDragSource<String>(item: 'a', child: _tile('a')),
        MotionDropTarget<String>(
          accepts: (_) => open,
          onDrop: (drop) => dropped.addAll(drop.items),
          child: _tile('target'),
        ),
      ]),
    );
    final finger = await _lift(tester, 'a');
    await _carry(
      tester,
      finger,
      const Offset(50, 30),
      _center(tester, 'target'),
    );
    open = false;
    await finger.up();
    await tester.pumpAndSettle(_frame);
    expect(dropped, isEmpty);
    expect(_center(tester, 'a'), const Offset(50, 30));
    _expectRest(tester);
  });

  testWidgets('a source given another thing under the finger drops neither', (
    tester,
  ) async {
    late StateSetter change;
    var item = 'old';
    final dropped = <String>[];
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) {
            change = setState;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MotionDragSource<String>(item: item, child: _tile(item)),
                MotionDropTarget<String>(
                  onDrop: (drop) => dropped.addAll(drop.items),
                  child: _tile('target'),
                ),
              ],
            );
          },
        ),
      ),
    );
    final finger = await _lift(tester, 'old');
    await _carry(
      tester,
      finger,
      const Offset(50, 30),
      _center(tester, 'target'),
    );
    change(() => item = 'new');
    await tester.pump(_frame);
    await finger.up();
    await tester.pumpAndSettle(_frame);
    expect(dropped, isEmpty);
    expect(_center(tester, 'new'), const Offset(50, 30));
    _expectRest(tester);
  });

  testWidgets('a small target takes what is let go near it, as far as it says '
      'on each side', (tester) async {
    final dropped = <String>[];
    await tester.pumpWidget(
      _app(
        Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              child: MotionDragSource<String>(item: 'a', child: _tile('a')),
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
      final finger = await _lift(tester, 'a');
      await _carry(tester, finger, const Offset(50, 30), at);
      await finger.up();
      await tester.pumpAndSettle(_frame);
      expect(dropped, [if (takes) 'a'], reason: '$at');
    }
    _expectRest(tester);
  });

  testWidgets(
    'read from the right, Tab goes from the place on the right to the '
    'one on the left',
    (tester) async {
      await tester.pumpWidget(
        _app(
          Directionality(
            textDirection: TextDirection.rtl,
            child: Column(
              children: [
                Row(
                  children: [
                    for (final name in ['first', 'second'])
                      MotionDropTarget<String>(
                        label: name,
                        onDrop: (_) {},
                        child: _tile(name),
                      ),
                  ],
                ),
                MotionDragSource<String>(item: 'a', child: _tile('a')),
              ],
            ),
          ),
        ),
      );
      _places(tester).homes.single.takeFocus();
      await tester.pump(_frame);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump(_frame);
      for (final name in ['first', 'second', 'first']) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle(_frame);
        expect(_places(tester).held!.site!.label, name);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle(_frame);
      _expectRest(tester);
    },
  );

  testWidgets('Tab goes round the places both ways, and the arrows go to what '
      'lies there', (tester) async {
    Widget place(String name, double left, double top) => Positioned(
      left: left,
      top: top,
      child: MotionDropTarget<String>(onDrop: (_) {}, child: _tile(name)),
    );
    await tester.pumpWidget(
      _app(
        Stack(
          children: [
            place('low', 300, 500),
            place('right', 600, 250),
            place('left', 0, 250),
            place('high', 300, 0),
            Positioned(
              left: 300,
              top: 250,
              child: MotionDragSource<String>(item: 'a', child: _tile('a')),
            ),
          ],
        ),
      ),
    );
    _places(tester).homes.single.takeFocus();
    await tester.pump(_frame);
    Future<String?> press(LogicalKeyboardKey key, {bool shift = false}) async {
      if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(key);
      if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle(_frame);
      final over = _places(tester).held!.site;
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
    await tester.pump(_frame);
    // In reading order.
    for (final name in ['high', 'left', 'right', 'low', 'high']) {
      expect(await press(LogicalKeyboardKey.tab), name);
    }
    for (final name in ['low', 'right', 'left', 'high', 'low']) {
      expect(await press(LogicalKeyboardKey.tab, shift: true), name);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle(_frame);

    for (final (key, name) in [
      (LogicalKeyboardKey.arrowUp, 'high'),
      (LogicalKeyboardKey.arrowDown, 'low'),
      (LogicalKeyboardKey.arrowLeft, 'left'),
      (LogicalKeyboardKey.arrowRight, 'right'),
    ]) {
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump(_frame);
      expect(await press(key), name);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle(_frame);
    }

    // With nowhere chosen yet, Shift+Tab begins at the end.
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump(_frame);
    expect(await press(LogicalKeyboardKey.tab, shift: true), 'low');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle(_frame);
    _expectRest(tester);
  });

  testWidgets('Tab goes round the places from the right where the text runs '
      'that way', (tester) async {
    Widget place(String name, double left, double top) => Positioned(
      left: left,
      top: top,
      child: MotionDropTarget<String>(
        label: name,
        onDrop: (_) {},
        child: _tile(name),
      ),
    );
    await tester.pumpWidget(
      _app(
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
                child: MotionDragSource<String>(item: 'a', child: _tile('a')),
              ),
            ],
          ),
        ),
      ),
    );
    _places(tester).homes.single.takeFocus();
    await tester.pump(_frame);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump(_frame);
    for (final name in ['right', 'left', 'low', 'right']) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle(_frame);
      expect(_places(tester).held!.site!.label, name);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle(_frame);
    _expectRest(tester);
  });

  testWidgets('a screen reader hears a place by its name alone, and nothing '
      'of one without a name', (tester) async {
    final semantics = tester.ensureSemantics();
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(supportsAnnounce: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      _page([
        MotionDragSource<String>(item: 'a', child: _tile('a')),
        MotionDropTarget<String>(onDrop: (_) {}, child: _tile('nameless')),
        MotionDropTarget<String>(
          label: 'Done',
          onDrop: (_) {},
          child: _tile('named'),
        ),
      ]),
    );
    Future<List<String>> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pump(_frame);
      return [for (final said in tester.takeAnnouncements()) said.message];
    }

    _places(tester).homes.single.takeFocus();
    await tester.pump(_frame);
    expect(await press(LogicalKeyboardKey.space), ['Picked up']);
    expect(await press(LogicalKeyboardKey.tab), isEmpty);
    expect(await press(LogicalKeyboardKey.tab), ['Done']);
    expect(await press(LogicalKeyboardKey.enter), ['Moved to Done']);
    await tester.pumpAndSettle(_frame);
    semantics.dispose();
  });

  testWidgets('a place that changes its name is offered by the new one', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    late StateSetter change;
    var (target, list, grid) = ('T', 'L', 'G');
    await tester.pumpWidget(
      _app(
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
                  label: target,
                  onDrop: (_) {},
                  child: _tile('target'),
                ),
                Expanded(
                  child: CustomScrollView(
                    slivers: [
                      SliverMotionDragList<String>(
                        items: const ['x'],
                        label: list,
                        itemBuilder: (context, item) => _tile(item),
                        onDrop: (_) {},
                      ),
                    ],
                  ),
                ),
                MotionDragLayout<String>(
                  items: const ['y'],
                  label: grid,
                  itemBuilder: (context, item) => _tile(item),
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
    await tester.pump(_frame);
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
      await tester.pump(_frame);
      await tester.pump(_frame);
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
      _app(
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
      _page([MotionDragSource<String>(item: 'a', child: _tile('a'))]),
    );
    final context = tester.element(find.text('a'));
    _places(tester).homes.single.takeFocus();
    await tester.pump(_frame);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump(_frame);
    expect(_places(tester).held, isNotNull);
    unawaited(
      Navigator.of(context).push(
        PageRouteBuilder<void>(
          transitionDuration: Duration.zero,
          pageBuilder: (_, _, _) =>
              const Focus(autofocus: true, child: SizedBox.expand()),
        ),
      ),
    );
    await tester.pumpAndSettle(_frame);
    _expectRest(tester);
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
