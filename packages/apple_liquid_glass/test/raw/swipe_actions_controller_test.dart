import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/painted_fills.dart';
import '../support/swipe_rows.dart';

const _leadingStrip = 10 + swipeActionWidth + 10;

Widget _row(
  String name,
  List<String> log, {
  GlassSwipeActionsController? controller,
  Future<bool> Function()? confirm,
  Future<bool> Function()? leadingConfirm,
  bool withLeading = true,
  bool destructive = false,
}) => RawGlassSwipeActions(
  key: ValueKey(name),
  controller: controller,
  trailing: [
    GlassSwipeAction(
      title: 'A',
      destructive: destructive,
      confirm: confirm,
      onPressed: () => log.add('$name A'),
    ),
    GlassSwipeAction(title: 'B', onPressed: () => log.add('$name B')),
  ],
  leading: [
    if (withLeading)
      GlassSwipeAction(
        title: 'L',
        confirm: leadingConfirm,
        onPressed: () => log.add('$name L'),
      ),
  ],
  actionBuilder: (context, details) => SizedBox(
    width: swipeActionWidth,
    child: Text('$name ${details.side.name} ${details.index}'),
  ),
  child: GestureDetector(
    onTap: () => log.add('$name content'),
    child: SizedBox(width: double.infinity, height: 44, child: Text(name)),
  ),
);

GlassSwipeActionsController _controller() {
  final controller = GlassSwipeActionsController();
  addTearDown(controller.dispose);
  return controller;
}

List<GlassSwipeSide?> _heard(GlassSwipeActionsController controller) {
  final heard = <GlassSwipeSide?>[];
  controller.addListener(() => heard.add(controller.openSide));
  return heard;
}

void _callAction(WidgetTester tester, String label) {
  final node = tester.getSemantics(find.byType(RawGlassSwipeActions));
  tester.binding.performSemanticsAction(
    SemanticsActionEvent(
      type: SemanticsAction.customAction,
      viewId: tester.view.viewId,
      nodeId: node.id,
      arguments: CustomSemanticsAction.getIdentifier(
        CustomSemanticsAction(label: label),
      ),
    ),
  );
}

Widget _listening(
  GlassSwipeActionsController controller,
  List<Widget> rows,
) => ListenableBuilder(
  listenable: controller,
  builder: (context, _) => Column(
    children: [Text('side ${controller.openSide?.name}'), ...rows],
  ),
);

class const _Owner({required final List<String> log}) extends StatefulWidget {
  @override
  State<_Owner> createState() => _OwnerState();
}

class _OwnerState() extends State<_Owner> {
  final _controller = GlassSwipeActionsController();

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {});
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _row('row', widget.log, controller: _controller);
}

void main() {
  testWidgets("an open row's actions are Tab stops in place of the row "
      'however it opened, and the row is one once it closes', (tester) async {
    final controller = _controller();
    await tester.pumpWidget(swipeHost(_row('row', [], controller: controller)));
    int stops() => FocusManager.instance.rootScope.traversalDescendants.length;
    final closed = stops();
    final around = closed - 1;
    for (final open in [
      () async => controller.open(),
      () => swipeRow(tester, 'row', -swipeOpen),
    ]) {
      await open();
      await tester.settleMotion();
      expect(stops(), around + 2);
      controller.close();
      await tester.settleMotion();
      expect(stops(), closed);
    }
  });

  testWidgets('a passed controller hears a swipe open, a tap away, a scroll '
      'and another row of the group close it', (tester) async {
    final log = <String>[];
    final controller = _controller();
    final heard = _heard(controller);
    await tester.pumpWidget(
      swipeHost(
        ListView(
          children: [
            RawGlassSwipeGroup(
              child: Column(
                children: [
                  _row('first', log, controller: controller),
                  _row('second', log),
                ],
              ),
            ),
            for (var i = 0; i < 20; i++)
              SizedBox(height: 44, child: Text('$i')),
          ],
        ),
      ),
    );

    await swipeRow(tester, 'first', -swipeOpen);
    expect(controller.openSide, GlassSwipeSide.trailing);
    await tester.tapAt(const Offset(40, 22));
    await tester.settleMotion();
    expect(controller.openSide, isNull);

    await swipeRow(tester, 'first', swipeOpen);
    expect(controller.openSide, GlassSwipeSide.leading);
    await tester.drag(find.text('3'), const Offset(0, -30));
    await tester.settleMotion();
    expect(controller.openSide, isNull);
    await tester.drag(find.text('3'), const Offset(0, 30));
    await tester.settleMotion();

    await swipeRow(tester, 'first', -swipeOpen);
    await swipeRow(tester, 'second', -swipeOpen);
    expect(leftOf(tester, 'first'), closeTo(0, 0.5));
    expect(controller.openSide, isNull);
    expect(heard, [
      GlassSwipeSide.trailing,
      null,
      GlassSwipeSide.leading,
      null,
      GlassSwipeSide.trailing,
      null,
    ]);
    expect(log, isEmpty);
  });

  testWidgets('a drag reports its side as it starts to open the row, and a '
      'release that closes reports none', (tester) async {
    final log = <String>[];
    final controller = _controller();
    final heard = _heard(controller);
    await tester.pumpWidget(
      swipeHost(_row('row', log, controller: controller, withLeading: false)),
    );
    final finger = await tester.startGesture(
      tester.getCenter(find.text('row')),
    );
    for (final step in const [-40.0, -40.0, -40.0]) {
      await finger.moveBy(Offset(step, 0));
      await tester.pump(glassPumpStep);
    }
    expect(controller.openSide, GlassSwipeSide.trailing);
    for (final step in const [40.0, 40.0, 40.0]) {
      await finger.moveBy(Offset(step, 0));
      await tester.pump(glassPumpStep);
    }
    await finger.up();
    await tester.settleMotion();
    expect(leftOf(tester, 'row'), closeTo(0, 0.5));
    expect(heard, [GlassSwipeSide.trailing, null]);
  });

  testWidgets('an open row that moves to another group is the open one there '
      'and none in the group it left', (tester) async {
    final keys = {for (final name in 'abcd'.split('')) name: GlobalKey()};
    final controllers = {for (final name in keys.keys) name: _controller()};
    Future<void> pump(List<List<String>> groups) => tester.pumpWidget(
      swipeHost(
        Column(
          children: [
            for (final names in groups)
              RawGlassSwipeGroup(
                child: Column(
                  children: [
                    for (final name in names)
                      KeyedSubtree(
                        key: keys[name],
                        child: _row(name, [], controller: controllers[name]),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
    Set<String> open() => {
      for (final MapEntry(key: name, value: controller) in controllers.entries)
        if (controller.openSide != null) name,
    };
    await pump([
      ['a', 'b'],
      ['c', 'd'],
    ]);
    controllers['b']!.open();
    controllers['c']!.open();
    await tester.settleMotion();
    expect(open(), {'b', 'c'});
    await pump([
      ['a'],
      ['b', 'c', 'd'],
    ]);
    await tester.settleMotion();
    expect(open(), {'b'});
    controllers['a']!.open();
    await tester.settleMotion();
    expect(open(), {'a', 'b'});
    controllers['d']!.open();
    await tester.settleMotion();
    expect(open(), {'a', 'd'});
  });

  testWidgets('right to left, the open side is the logical one', (
    tester,
  ) async {
    final log = <String>[];
    final controller = _controller();
    await tester.pumpWidget(
      swipeHost(
        _row('row', log, controller: controller),
        direction: TextDirection.rtl,
      ),
    );
    await swipeRow(tester, 'row', swipeOpen);
    expect(controller.openSide, GlassSwipeSide.trailing);
    expect(tester.getTopLeft(find.text('row trailing 0')).dx, closeTo(10, 0.5));
    controller.close();
    await tester.settleMotion();
    await swipeRow(tester, 'row', -swipeOpen);
    expect(controller.openSide, GlassSwipeSide.leading);
  });

  testWidgets('a controller opens either side of its row; the newest row '
      'given it holds it, and an older one that goes leaves it held', (
    tester,
  ) async {
    final log = <String>[];
    final controller = _controller();
    await tester.pumpWidget(
      swipeHost(_row('first', log, controller: controller)),
    );
    controller.open();
    await tester.settleMotion();
    expect(leftOf(tester, 'first'), closeTo(-swipeStrip, 0.5));
    expect(controller.openSide, GlassSwipeSide.trailing);
    controller.close();
    await tester.settleMotion();
    expect(leftOf(tester, 'first'), closeTo(0, 0.5));
    controller.open(GlassSwipeSide.leading);
    await tester.settleMotion();
    expect(leftOf(tester, 'first'), closeTo(_leadingStrip, 0.5));
    controller.close();
    await tester.settleMotion();

    await tester.pumpWidget(
      swipeHost(
        Column(
          children: [
            _row('first', log, controller: controller),
            _row('second', log, controller: controller),
          ],
        ),
      ),
    );
    controller.open();
    await tester.settleMotion();
    expect(leftOf(tester, 'second'), closeTo(-swipeStrip, 0.5));
    expect(leftOf(tester, 'first'), closeTo(0, 0.5));
    controller.close();
    await tester.settleMotion();

    await tester.pumpWidget(
      swipeHost(
        Column(children: [_row('second', log, controller: controller)]),
      ),
    );
    controller.open();
    await tester.settleMotion();
    expect(leftOf(tester, 'second'), closeTo(-swipeStrip, 0.5));
    expect(controller.openSide, GlassSwipeSide.trailing);
  });

  testWidgets('a passed controller outlives its row', (tester) async {
    final log = <String>[];
    final controller = _controller();
    await tester.pumpWidget(
      swipeHost(_row('row', log, controller: controller)),
    );
    await swipeRow(tester, 'row', -swipeOpen);
    await tester.pumpWidget(swipeHost(const SizedBox()));
    expect(controller.openSide, isNull);
    controller.close();
    await tester.pumpWidget(
      swipeHost(_row('row', log, controller: controller)),
    );
    controller.open();
    await tester.settleMotion();
    expect(controller.openSide, GlassSwipeSide.trailing);
  });

  testWidgets('a confirm that answers false after a full swipe holds the row '
      'swept, then brings it back closed and runs nothing', (tester) async {
    final log = <String>[];
    final controller = _controller();
    final answer = Completer<bool>();
    await tester.pumpWidget(
      swipeHost(
        _row(
          'row',
          log,
          controller: controller,
          destructive: true,
          confirm: () => answer.future,
        ),
      ),
    );
    await swipeRow(tester, 'row', -350);
    expect(leftOf(tester, 'row'), lessThan(-swipeHostWidth + 1));
    expect(log, isEmpty);
    await tester.drag(find.text('row'), const Offset(100, 0), touchSlopX: 0);
    // The confirm stays pending: 1.92 s in which the row must stay swept.
    await tester.pumpMotionFrames(120);
    expect(leftOf(tester, 'row'), lessThan(-swipeHostWidth + 1));

    answer.complete(false);
    await tester.settleMotion();
    expect(leftOf(tester, 'row'), closeTo(0, 0.5));
    expect(controller.openSide, isNull);
    expect(log, isEmpty);
  });

  testWidgets('a confirm that answers true after a full swipe runs the action '
      'and leaves the row swept', (tester) async {
    final log = <String>[];
    final answer = Completer<bool>();
    await tester.pumpWidget(
      swipeHost(
        _row(
          'row',
          log,
          destructive: true,
          confirm: () => answer.future,
        ),
      ),
    );
    await swipeRow(tester, 'row', -350);
    answer.complete(true);
    await tester.settleMotion();
    expect(log, ['row A']);
    expect(leftOf(tester, 'row'), lessThan(-swipeHostWidth + 1));
  });

  testWidgets('a full swipe runs its action once: the row it swept off takes '
      'no tap, no swipe and no accessibility action until it has closed', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final log = <String>[];
    final controller = _controller();
    await tester.pumpWidget(
      swipeHost(_row('row', log, controller: controller, destructive: true)),
    );
    await swipeRow(tester, 'row', -350);
    expect(log, ['row A']);
    for (final x in const [50.0, 200.0, 380.0]) {
      await tester.tapAt(Offset(x, 22));
      await tester.settleMotion();
    }
    await tester.dragFrom(const Offset(300, 22), const Offset(-100, 0));
    _callAction(tester, 'A');
    await tester.settleMotion();
    expect(log, ['row A']);
    expect(leftOf(tester, 'row'), lessThan(-swipeHostWidth + 1));

    controller.close();
    await tester.settleMotion();
    expect(leftOf(tester, 'row'), closeTo(0, 0.5));
    await swipeRow(tester, 'row', -350);
    expect(log, ['row A', 'row A']);
    semantics.dispose();
  });

  testWidgets(
    'a second tap on an action that is closing its row runs nothing',
    (
      tester,
    ) async {
      final log = <String>[];
      await tester.pumpWidget(swipeHost(_row('row', log)));
      await swipeRow(tester, 'row', -swipeOpen);
      final action = tester.getCenter(find.text('row trailing 0'));
      await tester.tapAt(action);
      await tester.pumpMotionFrames(4);
      await tester.tapAt(action);
      await tester.settleMotion();
      expect(log, ['row A']);
      expect(leftOf(tester, 'row'), closeTo(0, 0.5));
    },
  );

  testWidgets('a pending confirm keeps a tapped row open through a tap away, '
      'and true runs the action and closes it', (tester) async {
    final log = <String>[];
    final controller = _controller();
    final answer = Completer<bool>();
    await tester.pumpWidget(
      swipeHost(
        _row(
          'row',
          log,
          controller: controller,
          confirm: () => answer.future,
        ),
      ),
    );
    await swipeRow(tester, 'row', -swipeOpen);
    await tester.tap(find.text('row trailing 0'));
    await tester.settleMotion();
    expect(leftOf(tester, 'row'), closeTo(-swipeStrip, 0.5));
    await tester.tapAt(const Offset(40, 22));
    controller.close();
    // The confirm stays pending: 1.92 s in which the row must stay open.
    await tester.pumpMotionFrames(120);
    expect(leftOf(tester, 'row'), closeTo(-swipeStrip, 0.5));
    expect(controller.openSide, GlassSwipeSide.trailing);
    expect(log, isEmpty);

    answer.complete(true);
    await tester.settleMotion();
    expect(log, ['row A']);
    expect(leftOf(tester, 'row'), closeTo(0, 0.5));
    expect(controller.openSide, isNull);
  });

  for (final direction in TextDirection.values) {
    testWidgets('a pressed action that destroys takes the row off its place '
        'while its confirm is pending, and the answer brings it home, '
        '${direction.name}', (tester) async {
      final toward = direction == TextDirection.ltr ? -1.0 : 1.0;
      for (final yes in [true, false]) {
        final log = <String>[];
        final controller = _controller();
        final answer = Completer<bool>();
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          swipeHost(
            _row(
              'row',
              log,
              controller: controller,
              destructive: true,
              confirm: () => answer.future,
            ),
            direction: direction,
          ),
        );
        final place = leftOf(tester, 'row');
        double off() => (leftOf(tester, 'row') - place) * toward;
        await swipeRow(tester, 'row', toward * swipeOpen);
        expect(off(), closeTo(swipeStrip, 0.5));
        await tester.tap(find.text('row trailing 0'));
        var last = off();
        for (var i = 0; i < 40; i++) {
          await tester.pump(glassPumpStep);
          expect(off(), greaterThanOrEqualTo(last - 0.01));
          last = off();
        }
        expect(last, closeTo(swipeHostWidth, 0.5));
        await tester.tapAt(const Offset(200, 22));
        controller.close();
        // The confirm stays pending: 1.92 s in which the row must stay off.
        await tester.pumpMotionFrames(120);
        expect(off(), closeTo(swipeHostWidth, 0.5));
        expect(controller.openSide, GlassSwipeSide.trailing);
        expect(log, isEmpty);

        answer.complete(yes);
        await tester.settleMotion();
        expect(log, [if (yes) 'row A']);
        expect(off(), closeTo(0, 0.5));
        expect(controller.openSide, isNull);
      }
    });
  }

  testWidgets('a pressed action that destroys and leaves the row in its list '
      'sends it out and home again', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(swipeHost(_row('row', log, destructive: true)));
    await swipeRow(tester, 'row', -swipeOpen);
    await tester.tap(find.text('row trailing 0'));
    expect(log, ['row A']);
    var furthest = 0.0;
    for (var i = 0; i < 60; i++) {
      await tester.pump(glassPumpStep);
      furthest = math.min(furthest, leftOf(tester, 'row'));
    }
    expect(furthest, inInclusiveRange(-swipeHostWidth * 0.8, -swipeStrip - 40));
    await tester.settleMotion();
    expect(leftOf(tester, 'row'), closeTo(0, 0.5));
    expect(log, ['row A']);
  });

  testWidgets("accessibility's action asks the action's confirm", (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final log = <String>[];
    var asked = 0;
    await tester.pumpWidget(
      swipeHost(
        _row(
          'row',
          log,
          confirm: () async {
            asked++;
            return false;
          },
        ),
      ),
    );
    _callAction(tester, 'A');
    await tester.settleMotion();
    expect(asked, 1);
    expect(log, isEmpty);
    semantics.dispose();
  });

  testWidgets('a row that goes while its confirm is pending runs the action '
      'on true and throws nothing', (tester) async {
    final log = <String>[];
    final answer = Completer<bool>();
    await tester.pumpWidget(
      swipeHost(_row('row', log, confirm: () => answer.future)),
    );
    await swipeRow(tester, 'row', -swipeOpen);
    await tester.tap(find.text('row trailing 0'));
    await tester.pumpWidget(swipeHost(const SizedBox()));
    answer.complete(true);
    await tester.settleMotion();
    expect(log, ['row A']);
    expect(tester.takeException(), isNull);
  });

  group('the controller hears its open side change with its holder', () {
    testWidgets('an open row that goes: after the frame, so a listener '
        'that rebuilds on it throws nothing', (tester) async {
      final log = <String>[];
      final controller = _controller();
      final heard = _heard(controller);
      await tester.pumpWidget(
        swipeHost(
          _listening(controller, [_row('row', log, controller: controller)]),
        ),
      );
      await swipeRow(tester, 'row', -swipeOpen);
      expect(find.text('side trailing'), findsOneWidget);
      await tester.pumpWidget(swipeHost(_listening(controller, const [])));
      expect(heard, [GlassSwipeSide.trailing, null]);
      await tester.pump();
      expect(find.text('side null'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a newer row that takes it from an open one', (tester) async {
      final log = <String>[];
      final controller = _controller();
      final heard = _heard(controller);
      await tester.pumpWidget(
        swipeHost(
          _listening(controller, [_row('first', log, controller: controller)]),
        ),
      );
      await swipeRow(tester, 'first', -swipeOpen);
      await tester.pumpWidget(
        swipeHost(
          _listening(controller, [
            _row('first', log, controller: controller),
            _row('second', log, controller: controller),
          ]),
        ),
      );
      expect(leftOf(tester, 'first'), closeTo(-swipeStrip, 0.5));
      expect(controller.openSide, isNull);
      expect(heard, [GlassSwipeSide.trailing, null]);
      await tester.pump();
      expect(find.text('side null'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an open row given another controller: the old one hears '
        "none, the new one the row's side", (tester) async {
      final log = <String>[];
      final old = _controller();
      final next = _controller();
      final heardOld = _heard(old);
      final heardNext = _heard(next);
      await tester.pumpWidget(swipeHost(_row('row', log, controller: old)));
      await swipeRow(tester, 'row', -swipeOpen);
      await tester.pumpWidget(swipeHost(_row('row', log, controller: next)));
      expect(old.openSide, isNull);
      expect(next.openSide, GlassSwipeSide.trailing);
      expect(heardOld, [GlassSwipeSide.trailing, null]);
      expect(heardNext, [GlassSwipeSide.trailing]);
      next.close();
      await tester.settleMotion();
      expect(heardNext, [GlassSwipeSide.trailing, null]);
    });

    testWidgets('a controller its owner disposes as its open row goes is '
        'not told after', (tester) async {
      final log = <String>[];
      await tester.pumpWidget(swipeHost(_Owner(log: log)));
      await swipeRow(tester, 'row', -swipeOpen);
      await tester.pumpWidget(swipeHost(const SizedBox()));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('a trailing full swipe of an action that removes nothing springs '
      'the row home while its confirm is pending', (tester) async {
    final log = <String>[];
    final controller = _controller();
    final answer = Completer<bool>();
    await tester.pumpWidget(
      swipeHost(
        _row(
          'row',
          log,
          controller: controller,
          confirm: () => answer.future,
        ),
      ),
    );
    await swipeRow(tester, 'row', -350);
    expect(leftOf(tester, 'row'), closeTo(0, 0.5));
    expect(controller.openSide, isNull);
    expect(log, isEmpty);
    answer.complete(true);
    await tester.settleMotion();
    expect(log, ['row A']);
  });

  testWidgets('a leading full swipe whose confirm is pending reports the row '
      'closed as it springs home, and the answer adds nothing', (tester) async {
    final log = <String>[];
    final controller = _controller();
    final heard = _heard(controller);
    final answer = Completer<bool>();
    await tester.pumpWidget(
      swipeHost(
        _row(
          'row',
          log,
          controller: controller,
          leadingConfirm: () => answer.future,
        ),
      ),
    );
    final finger = await tester.startGesture(
      tester.getCenter(find.text('row')),
    );
    await tester.pump(glassPumpStep);
    await finger.moveBy(const Offset(350, 0));
    await finger.up();
    await tester.settleMotion();
    expect(leftOf(tester, 'row'), closeTo(0, 0.5));
    expect(log, isEmpty);
    expect(controller.openSide, isNull);
    expect(heard, [GlassSwipeSide.leading, null]);
    answer.complete(true);
    await tester.settleMotion();
    expect(log, ['row L']);
    expect(heard, [GlassSwipeSide.leading, null]);
  });

  testWidgets('a confirm that throws is reported and closes the row, running '
      'nothing, also where it throws at once or after the row went', (
    tester,
  ) async {
    final log = <String>[];
    final controller = _controller();
    final reported = <FlutterErrorDetails>[];
    final seen = <(double, GlassSwipeSide?)>[];
    void see() => seen.add((leftOf(tester, 'row'), controller.openSide));
    final onError = FlutterError.onError;
    FlutterError.onError = reported.add;
    try {
      final answer = Completer<bool>();
      await tester.pumpWidget(
        swipeHost(
          _row(
            'row',
            log,
            controller: controller,
            destructive: true,
            confirm: () => answer.future,
          ),
        ),
      );
      await swipeRow(tester, 'row', -350);
      see();
      answer.completeError(StateError('offline'));
      await tester.settleMotion();
      see();

      await tester.pumpWidget(
        swipeHost(
          _row(
            'row',
            log,
            controller: controller,
            confirm: () => throw StateError('at once'),
          ),
        ),
      );
      await swipeRow(tester, 'row', -swipeOpen);
      await tester.tap(find.text('row trailing 0'));
      await tester.settleMotion();
      see();

      final late = Completer<bool>();
      await tester.pumpWidget(
        swipeHost(_row('row', log, confirm: () => late.future)),
      );
      await swipeRow(tester, 'row', -swipeOpen);
      await tester.tap(find.text('row trailing 0'));
      await tester.pumpWidget(swipeHost(const SizedBox()));
      late.completeError(StateError('late'));
      await tester.settleMotion();
    } finally {
      FlutterError.onError = onError;
    }
    expect(seen, [
      (-swipeHostWidth, GlassSwipeSide.trailing),
      (0.0, null),
      (0.0, null),
    ]);
    expect(log, isEmpty);
    expect(
      [for (final details in reported) details.exceptionAsString()],
      [
        'Bad state: offline',
        'Bad state: at once',
        'Bad state: late',
      ],
    );
    expect([
      for (final details in reported) details.library,
    ], everyElement('apple_liquid_glass'));
  });

  testWidgets("an action's confirm that starts while another finger drags "
      'the row ends the drag: the row settles open and its release performs '
      'nothing', (tester) async {
    final log = <String>[];
    var asked = 0;
    final controller = _controller();
    final answer = Completer<bool>();
    await tester.pumpWidget(
      swipeHost(
        _row(
          'row',
          log,
          controller: controller,
          confirm: () {
            asked++;
            return answer.future;
          },
        ),
      ),
    );
    await swipeRow(tester, 'row', -swipeOpen);
    final finger = await tester.startGesture(const Offset(100, 22));
    for (var i = 0; i < 3; i++) {
      await finger.moveBy(const Offset(-20, 0));
      await tester.pump(glassPumpStep);
    }
    await tester.tap(find.text('row trailing 0'));
    for (var i = 0; i < 5; i++) {
      await finger.moveBy(const Offset(-40, 0));
      await tester.pump(glassPumpStep);
    }
    await finger.up();
    await tester.settleMotion();
    expect(asked, 1);
    expect(leftOf(tester, 'row'), closeTo(-swipeStrip, 0.5));
    expect(controller.openSide, GlassSwipeSide.trailing);
    expect(log, isEmpty);

    answer.complete(true);
    await tester.settleMotion();
    expect(log, ['row A']);
    expect(leftOf(tester, 'row'), closeTo(0, 0.5));
    expect(controller.openSide, isNull);
  });

  group('a row that closes under the finger that drags it stays closed for '
      'the rest of that touch, as', () {
    late GlassSwipeActionsController controller;
    late GlassSwipeActionsController other;
    late ScrollController scroll;
    late List<String> log;

    Widget host({bool withTrailing = true}) => swipeHost(
      RawGlassSwipeGroup(
        child: ListView(
          controller: scroll,
          children: [
            RawGlassSwipeActions(
              controller: controller,
              trailing: [
                if (withTrailing)
                  GlassSwipeAction(title: 'A', onPressed: () => log.add('A')),
              ],
              leading: [
                GlassSwipeAction(title: 'L', onPressed: () => log.add('L')),
              ],
              actionBuilder: (context, details) =>
                  const SizedBox(width: swipeActionWidth),
              child: const SizedBox(height: 44, child: Text('row')),
            ),
            _row('other', log, controller: other),
            const SizedBox(height: 2000),
          ],
        ),
      ),
    );

    setUp(() {
      controller = _controller();
      other = _controller();
      scroll = ScrollController();
      addTearDown(scroll.dispose);
      log = [];
    });

    final closers = <String, Future<void> Function(WidgetTester tester)>{
      'its controller closes it': (tester) async => controller.close(),
      'another finger lands outside it': (tester) async {
        final outside = await tester.startGesture(const Offset(200, 300));
        addTearDown(outside.up);
      },
      'its list scrolls': (tester) async => unawaited(
        scroll.animateTo(
          30,
          duration: const Duration(milliseconds: 100),
          curve: Curves.linear,
        ),
      ),
      'another row of its group opens': (tester) async => other.open(),
      'its actions go': (tester) => tester.pumpWidget(
        host(withTrailing: false),
      ),
    };
    for (final MapEntry(key: what, value: close) in closers.entries) {
      testWidgets(what, (tester) async {
        await tester.pumpWidget(host());
        final finger = await tester.startGesture(const Offset(380, 22));
        for (var i = 0; i < 4; i++) {
          await finger.moveBy(const Offset(-20, 0));
          await tester.pump(glassPumpStep);
        }
        await tester.pump(swipeCatchUp);
        expect(leftOf(tester, 'row'), closeTo(-55, 0.5));
        expect(controller.openSide, GlassSwipeSide.trailing);

        await close(tester);
        await tester.pump(glassPumpStep);
        expect(controller.openSide, isNull);
        var last = leftOf(tester, 'row');
        for (var i = 0; i < 12; i++) {
          await finger.moveBy(const Offset(-20, 0));
          await tester.pump(glassPumpStep);
          final now = leftOf(tester, 'row');
          expect(now, inInclusiveRange(last, 0), reason: 'move $i');
          last = now;
        }
        await finger.up();
        await tester.settleMotion();
        expect(leftOf(tester, 'row'), 0);
        expect(controller.openSide, isNull);
        expect(log, isEmpty);
      });
    }

    testWidgets('its controller opens it, it opens', (tester) async {
      await tester.pumpWidget(host());
      final finger = await tester.startGesture(const Offset(380, 22));
      for (var i = 0; i < 2; i++) {
        await finger.moveBy(const Offset(-20, 0));
        await tester.pump(glassPumpStep);
      }
      controller.open();
      for (var i = 0; i < 12; i++) {
        await finger.moveBy(const Offset(5, 0));
        await tester.pump(glassPumpStep);
      }
      await finger.up();
      await tester.settleMotion();
      expect(leftOf(tester, 'row'), closeTo(-20 - swipeActionWidth, 0.5));
      expect(controller.openSide, GlassSwipeSide.trailing);
    });
  });

  testWidgets('a full swipe taken away closes its row as code does: its '
      'action scales out on the way', (tester) async {
    const fill = Color(0xFFFF0000);
    final controller = _controller();
    var ran = false;
    await tester.pumpWidget(
      swipeHost(
        RawGlassSwipeActions(
          controller: controller,
          trailing: [GlassSwipeAction(title: 'A', onPressed: () => ran = true)],
          actionBuilder: (context, details) => const SizedBox(
            width: swipeActionWidth,
            child: ColoredBox(color: fill),
          ),
          child: const SizedBox(height: 44, child: Text('row')),
        ),
      ),
    );
    final row = tester.renderObject<RenderBox>(
      find.byType(RawGlassSwipeActions),
    );
    final finger = await tester.startGesture(const Offset(380, 22));
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(const Offset(-30, 0));
      await tester.pump(glassPumpStep);
    }
    await tester.pump(swipeCatchUp);
    double height() => paintedFills(row, fill).single.whole.height;
    final whole = height();
    expect(controller.openSide, GlassSwipeSide.trailing);
    await finger.cancel();
    expect(controller.openSide, isNull);
    final heights = [whole];
    while (leftOf(tester, 'row') < -40) {
      await tester.pump(glassPumpStep);
      heights.add(height());
    }
    expect(heights.last, lessThan(whole / 2));
    for (final (i, now) in heights.indexed.skip(1)) {
      expect(now, lessThanOrEqualTo(heights[i - 1]));
    }
    await tester.settleMotion();
    expect(leftOf(tester, 'row'), 0);
    expect(ran, isFalse);
  });

  testWidgets('a row whose drag is taken away opens from its controller as '
      'one never dragged: its actions scale in', (tester) async {
    const fill = Color(0xFFFF0000);
    final controller = _controller();
    await tester.pumpWidget(
      swipeHost(
        RawGlassSwipeActions(
          controller: controller,
          trailing: [GlassSwipeAction(title: 'A', onPressed: () {})],
          actionBuilder: (context, details) => const SizedBox(
            width: swipeActionWidth,
            child: ColoredBox(color: fill),
          ),
          child: const SizedBox(height: 44, child: Text('row')),
        ),
      ),
    );
    final row = tester.renderObject<RenderBox>(
      find.byType(RawGlassSwipeActions),
    );
    // How tall the action stands in the first frames that show it.
    Future<List<double>> opening() async {
      controller.open();
      final heights = <double>[];
      while (heights.length < 6) {
        await tester.pump(glassPumpStep);
        heights.addAll([
          for (final shown in paintedFills(row, fill)) shown.whole.height,
        ]);
      }
      await tester.settleMotion();
      controller.close();
      await tester.settleMotion();
      return heights;
    }

    final untouched = await opening();
    expect(untouched.first, lessThan(row.size.height / 4));
    final finger = await tester.startGesture(const Offset(380, 22));
    await finger.moveBy(const Offset(-60, 0));
    await tester.pump(glassPumpStep);
    await finger.cancel();
    await tester.settleMotion();
    for (final (i, height) in (await opening()).indexed) {
      expect(height, moreOrLessEquals(untouched[i], epsilon: 0.5));
    }
  });

  testWidgets('a row deleted off its place in a layout of an app leaves on the '
      "layout's animation, as the row behind it closes up", (tester) async {
    final controller = _controller();
    final names = ValueNotifier(['a', 'b', 'c']);
    addTearDown(names.dispose);
    await tester.pumpWidget(
      swipeHost(
        ValueListenableBuilder(
          valueListenable: names,
          builder: (context, names, _) => MotionLayout(
            layoutBuilder: (context, children) =>
                Column(mainAxisSize: MainAxisSize.min, children: children),
            children: [
              for (final name in names)
                RawGlassSwipeActions(
                  key: ValueKey(name),
                  controller: name == 'b' ? controller : null,
                  trailing: [
                    GlassSwipeAction(
                      title: 'Delete $name',
                      destructive: true,
                      onPressed: () {},
                    ),
                  ],
                  actionBuilder: (context, details) =>
                      const SizedBox(width: swipeActionWidth),
                  child: SizedBox(
                    width: swipeHostWidth,
                    height: 53,
                    child: Text(name),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    controller.open();
    await tester.settleMotion();
    final open = leftOf(tester, 'b');
    withSpring(const Spring.response(1.5), () => names.value = ['a', 'c']);
    double share(double from, double to, double now) =>
        (now - from) / (to - from);
    for (var frame = 0; frame < 40; frame++) {
      await tester.pump(glassPumpStep);
      expect(
        share(open, -swipeHostWidth, leftOf(tester, 'b')),
        moreOrLessEquals(
          share(106, 53, tester.getTopLeft(find.text('c')).dy),
          epsilon: 1e-3,
        ),
        reason: 'frame $frame',
      );
    }
  });
}
