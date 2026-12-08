import 'dart:async';

import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 16);
const _width = 400.0;
const _actionWidth = 80.0;

// The open trailing strip of two actions, and the leading one of one.
const _strip = 10 + _actionWidth + 10 + _actionWidth + 10;
const _leadingStrip = 10 + _actionWidth + 10;

// Opens past half the strip with no speed at the release.
const _open = 150.0;

Widget _row(
  String name,
  List<String> log, {
  GlassSwipeActionsController? controller,
  Future<bool> Function()? confirm,
  bool withLeading = true,
}) => RawGlassSwipeActions(
  key: ValueKey(name),
  controller: controller,
  trailing: [
    GlassSwipeAction(
      title: 'A',
      confirm: confirm,
      onPressed: () => log.add('$name A'),
    ),
    GlassSwipeAction(title: 'B', onPressed: () => log.add('$name B')),
  ],
  leading: [
    if (withLeading)
      GlassSwipeAction(title: 'L', onPressed: () => log.add('$name L')),
  ],
  actionBuilder: (context, details) => SizedBox(
    width: _actionWidth,
    child: Text('$name ${details.side.name} ${details.index}'),
  ),
  child: GestureDetector(
    onTap: () => log.add('$name content'),
    child: SizedBox(width: double.infinity, height: 44, child: Text(name)),
  ),
);

Widget _app(
  Widget child, {
  TextDirection direction = TextDirection.ltr,
}) => WidgetsApp(
  color: const Color(0xFF000000),
  builder: (context, _) => Directionality(
    textDirection: direction,
    child: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: _width, height: 400, child: child),
    ),
  ),
);

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 120; i++) {
    await tester.pump(_frame);
  }
}

Future<void> _swipe(WidgetTester tester, String name, double dx) async {
  await tester.drag(find.text(name), Offset(dx, 0), touchSlopX: 0);
  await _settle(tester);
}

double _left(WidgetTester tester, String name) =>
    tester.getTopLeft(find.text(name)).dx;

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

void main() {
  setUp(MotionClock.debugReset);

  testWidgets('a passed controller hears a swipe open, a tap away, a scroll '
      'and another row of the group close it', (tester) async {
    final log = <String>[];
    final controller = _controller();
    final heard = _heard(controller);
    await tester.pumpWidget(
      _app(
        ListView(
          children: [
            SwipeGroup(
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

    await _swipe(tester, 'first', -_open);
    expect(controller.openSide, GlassSwipeSide.trailing);
    await tester.tapAt(const Offset(40, 22));
    await _settle(tester);
    expect(controller.openSide, isNull);

    await _swipe(tester, 'first', _open);
    expect(controller.openSide, GlassSwipeSide.leading);
    await tester.drag(find.text('3'), const Offset(0, -30));
    await _settle(tester);
    expect(controller.openSide, isNull);
    await tester.drag(find.text('3'), const Offset(0, 30));
    await _settle(tester);

    await _swipe(tester, 'first', -_open);
    await _swipe(tester, 'second', -_open);
    expect(_left(tester, 'first'), closeTo(0, 0.5));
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
      _app(_row('row', log, controller: controller, withLeading: false)),
    );
    final finger = await tester.startGesture(
      tester.getCenter(find.text('row')),
    );
    for (final step in const [-40.0, -40.0, -40.0]) {
      await finger.moveBy(Offset(step, 0));
      await tester.pump(_frame);
    }
    expect(controller.openSide, GlassSwipeSide.trailing);
    for (final step in const [40.0, 40.0, 40.0]) {
      await finger.moveBy(Offset(step, 0));
      await tester.pump(_frame);
    }
    await finger.up();
    await _settle(tester);
    expect(_left(tester, 'row'), closeTo(0, 0.5));
    expect(heard, [GlassSwipeSide.trailing, null]);
  });

  testWidgets('right to left, the open side is the logical one', (
    tester,
  ) async {
    final log = <String>[];
    final controller = _controller();
    await tester.pumpWidget(
      _app(
        _row('row', log, controller: controller),
        direction: TextDirection.rtl,
      ),
    );
    await _swipe(tester, 'row', _open);
    expect(controller.openSide, GlassSwipeSide.trailing);
    expect(tester.getTopLeft(find.text('row trailing 0')).dx, closeTo(10, 0.5));
    controller.close();
    await _settle(tester);
    await _swipe(tester, 'row', -_open);
    expect(controller.openSide, GlassSwipeSide.leading);
  });

  testWidgets('a controller opens either side of its row; the newest row '
      'given it holds it, and an older one that goes leaves it held', (
    tester,
  ) async {
    final log = <String>[];
    final controller = _controller();
    await tester.pumpWidget(_app(_row('first', log, controller: controller)));
    controller.open();
    await _settle(tester);
    expect(_left(tester, 'first'), closeTo(-_strip, 0.5));
    expect(controller.openSide, GlassSwipeSide.trailing);
    controller.close();
    await _settle(tester);
    expect(_left(tester, 'first'), closeTo(0, 0.5));
    controller.open(GlassSwipeSide.leading);
    await _settle(tester);
    expect(_left(tester, 'first'), closeTo(_leadingStrip, 0.5));
    controller.close();
    await _settle(tester);

    await tester.pumpWidget(
      _app(
        Column(
          children: [
            _row('first', log, controller: controller),
            _row('second', log, controller: controller),
          ],
        ),
      ),
    );
    controller.open();
    await _settle(tester);
    expect(_left(tester, 'second'), closeTo(-_strip, 0.5));
    expect(_left(tester, 'first'), closeTo(0, 0.5));
    controller.close();
    await _settle(tester);

    await tester.pumpWidget(
      _app(Column(children: [_row('second', log, controller: controller)])),
    );
    controller.open();
    await _settle(tester);
    expect(_left(tester, 'second'), closeTo(-_strip, 0.5));
    expect(controller.openSide, GlassSwipeSide.trailing);
  });

  testWidgets('a passed controller outlives its row', (tester) async {
    final log = <String>[];
    final controller = _controller();
    await tester.pumpWidget(_app(_row('row', log, controller: controller)));
    await _swipe(tester, 'row', -_open);
    await tester.pumpWidget(_app(const SizedBox()));
    expect(controller.openSide, isNull);
    controller.close();
    await tester.pumpWidget(_app(_row('row', log, controller: controller)));
    controller.open();
    await _settle(tester);
    expect(controller.openSide, GlassSwipeSide.trailing);
  });

  testWidgets('a confirm that answers false after a full swipe holds the row '
      'swept, then brings it back closed and runs nothing', (tester) async {
    final log = <String>[];
    final controller = _controller();
    final answer = Completer<bool>();
    await tester.pumpWidget(
      _app(
        _row(
          'row',
          log,
          controller: controller,
          confirm: () => answer.future,
        ),
      ),
    );
    await _swipe(tester, 'row', -350);
    expect(_left(tester, 'row'), lessThan(-_width + 1));
    expect(log, isEmpty);
    await _swipe(tester, 'row', 100);
    expect(_left(tester, 'row'), lessThan(-_width + 1));

    answer.complete(false);
    await _settle(tester);
    expect(_left(tester, 'row'), closeTo(0, 0.5));
    expect(controller.openSide, isNull);
    expect(log, isEmpty);
  });

  testWidgets('a confirm that answers true after a full swipe runs the action '
      'and leaves the row swept', (tester) async {
    final log = <String>[];
    final answer = Completer<bool>();
    await tester.pumpWidget(
      _app(_row('row', log, confirm: () => answer.future)),
    );
    await _swipe(tester, 'row', -350);
    answer.complete(true);
    await _settle(tester);
    expect(log, ['row A']);
    expect(_left(tester, 'row'), lessThan(-_width + 1));
  });

  testWidgets('a pending confirm keeps a tapped row open through a tap away, '
      'and true runs the action and closes it', (tester) async {
    final log = <String>[];
    final controller = _controller();
    final answer = Completer<bool>();
    await tester.pumpWidget(
      _app(
        _row(
          'row',
          log,
          controller: controller,
          confirm: () => answer.future,
        ),
      ),
    );
    await _swipe(tester, 'row', -_open);
    await tester.tap(find.text('row trailing 0'));
    await _settle(tester);
    expect(_left(tester, 'row'), closeTo(-_strip, 0.5));
    await tester.tapAt(const Offset(40, 22));
    controller.close();
    await _settle(tester);
    expect(_left(tester, 'row'), closeTo(-_strip, 0.5));
    expect(controller.openSide, GlassSwipeSide.trailing);
    expect(log, isEmpty);

    answer.complete(true);
    await _settle(tester);
    expect(log, ['row A']);
    expect(_left(tester, 'row'), closeTo(0, 0.5));
    expect(controller.openSide, isNull);
  });

  testWidgets("accessibility's action asks the action's confirm", (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final log = <String>[];
    var asked = 0;
    await tester.pumpWidget(
      _app(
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
    final node = tester.getSemantics(find.byType(RawGlassSwipeActions));
    tester.binding.performSemanticsAction(
      SemanticsActionEvent(
        type: SemanticsAction.customAction,
        viewId: tester.view.viewId,
        nodeId: node.id,
        arguments: CustomSemanticsAction.getIdentifier(
          const CustomSemanticsAction(label: 'A'),
        ),
      ),
    );
    await _settle(tester);
    expect(asked, 1);
    expect(log, isEmpty);
    semantics.dispose();
  });

  testWidgets('a row that goes while its confirm is pending runs the action '
      'on true and throws nothing', (tester) async {
    final log = <String>[];
    final answer = Completer<bool>();
    await tester.pumpWidget(
      _app(_row('row', log, confirm: () => answer.future)),
    );
    await _swipe(tester, 'row', -_open);
    await tester.tap(find.text('row trailing 0'));
    await tester.pumpWidget(_app(const SizedBox()));
    answer.complete(true);
    await _settle(tester);
    expect(log, ['row A']);
    expect(tester.takeException(), isNull);
  });
}
