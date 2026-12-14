import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/kinesis/testing.dart';
import 'package:apple_liquid_glass/kinesis/widgets.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 16);
const _width = 400.0;
const _actionWidth = 80.0;

// The open strip: UIKit's 10 point margins and gap around the buttons.
const _strip = 10 + _actionWidth + 10 + _actionWidth + 10;

// A drag with no speed at its release opens the row only past half its
// strip, 25 points of slop before it.
const _open = 150.0;

Widget _row(String name, List<String> log) => RawGlassSwipeActions(
  trailing: [
    GlassSwipeAction(title: 'A', onPressed: () => log.add('$name action 0')),
    GlassSwipeAction(title: 'B', onPressed: () => log.add('$name action 1')),
  ],
  actionBuilder: (context, details) => SizedBox(
    width: _actionWidth,
    child: Text('$name ${details.index}'),
  ),
  child: GestureDetector(
    onTap: () => log.add('$name content'),
    child: SizedBox(
      width: double.infinity,
      height: 44,
      child: Text(name),
    ),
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

void main() {
  setUp(MotionClock.debugReset);

  testWidgets('a drag reveals the actions against the trailing edge', (
    tester,
  ) async {
    final log = <String>[];
    await tester.pumpWidget(_app(_row('row', log)));
    expect(find.text('row 0'), findsNothing);

    await _swipe(tester, 'row', -_open);
    expect(_left(tester, 'row'), closeTo(-_strip, 0.5));
    expect(_left(tester, 'row 0'), closeTo(_width - 10 - _actionWidth, 0.5));
    expect(
      _left(tester, 'row 1'),
      closeTo(_width - 20 - 2 * _actionWidth, 0.5),
    );
    expect(log, isEmpty);
  });

  testWidgets('a row with no actions takes no swipe, focus or action', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final states = WidgetStatesController();
    addTearDown(states.dispose);
    await tester.pumpWidget(
      _app(
        RawGlassSwipeActions(
          trailing: const [],
          statesController: states,
          actionBuilder: (context, details) => const SizedBox(),
          child: const SizedBox(
            width: double.infinity,
            height: 44,
            child: Text('row'),
          ),
        ),
      ),
    );
    await _swipe(tester, 'row', -_open);
    expect(_left(tester, 'row'), 0);
    expect(states.value, {WidgetState.disabled});
    final owner = tester.binding.renderViews.first.owner!.semanticsOwner!;
    final nodes = <SemanticsNode>[];
    void visit(SemanticsNode node) {
      nodes.add(node);
      node.visitChildren((child) {
        visit(child);
        return true;
      });
    }

    visit(owner.rootSemanticsNode!);
    expect(
      nodes.where(
        (node) =>
            node.getSemanticsData().hasAction(SemanticsAction.focus) ||
            node.getSemanticsData().hasAction(SemanticsAction.customAction),
      ),
      isEmpty,
    );
    semantics.dispose();
  });

  testWidgets('a full swipe performs the first action', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(_app(_row('row', log)));
    await _swipe(tester, 'row', -350);
    expect(log, ['row action 0']);
  });

  testWidgets('crossing into the full swipe commit plays a light impact, '
      'and leaving it a selection tick, as on iOS 27', (tester) async {
    final haptics = MotionHapticRecorder();
    final log = <String>[];
    await tester.pumpWidget(
      MotionHapticScope(player: haptics, child: _app(_row('row', log))),
    );
    final finger = await tester.startGesture(
      tester.getCenter(find.text('row')),
    );
    for (final step in const [-60.0, -60.0, -60.0, -60.0, -60.0, -60.0]) {
      await finger.moveBy(Offset(step, 0));
      await tester.pump(_frame);
    }
    expect(haptics.played, [MotionHaptic.lightImpact]);
    for (var i = 0; i < 3; i++) {
      await finger.moveBy(const Offset(60, 0));
      await tester.pump(_frame);
    }
    expect(haptics.played, [
      MotionHaptic.lightImpact,
      MotionHaptic.selection,
    ]);
    await finger.up();
    await _settle(tester);
    expect(log, isEmpty);
  });

  testWidgets('a tap on the open row closes it and the content does not '
      'hear it; a tap on an action presses it', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(_app(_row('row', log)));
    await _swipe(tester, 'row', -_open);

    await tester.tapAt(const Offset(40, 22));
    await _settle(tester);
    expect(_left(tester, 'row'), closeTo(0, 0.5));
    expect(log, isEmpty);

    await tester.tap(find.text('row'));
    await _settle(tester);
    expect(log, ['row content']);

    log.clear();
    await _swipe(tester, 'row', -_open);
    await tester.tap(find.text('row 1'));
    await _settle(tester);
    expect(log, ['row action 1']);
    expect(_left(tester, 'row'), closeTo(0, 0.5));
  });

  testWidgets('a touch outside the open row closes it as the finger comes '
      'down', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(
      _app(
        Column(
          children: [
            _row('row', log),
            const SizedBox(height: 44, child: Text('below')),
          ],
        ),
      ),
    );
    await _swipe(tester, 'row', -_open);
    expect(_left(tester, 'row'), closeTo(-_strip, 0.5));
    final finger = await tester.startGesture(
      tester.getCenter(find.text('below')),
    );
    await _settle(tester);
    expect(_left(tester, 'row'), closeTo(0, 0.5));
    await finger.up();
    expect(log, isEmpty);
  });

  testWidgets('a row of a group that starts to open closes the open one', (
    tester,
  ) async {
    final log = <String>[];
    await tester.pumpWidget(
      _app(
        SwipeGroup(
          child: Column(children: [_row('first', log), _row('second', log)]),
        ),
      ),
    );
    await _swipe(tester, 'first', -_open);
    expect(_left(tester, 'first'), closeTo(-_strip, 0.5));

    await _swipe(tester, 'second', -_open);
    expect(_left(tester, 'second'), closeTo(-_strip, 0.5));
    expect(_left(tester, 'first'), closeTo(0, 0.5));
  });

  testWidgets('a scroll closes the open row', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(
      _app(
        ListView(
          children: [
            _row('row', log),
            for (var i = 0; i < 20; i++)
              SizedBox(height: 44, child: Text('$i')),
          ],
        ),
      ),
    );
    await _swipe(tester, 'row', -_open);
    expect(_left(tester, 'row'), closeTo(-_strip, 0.5));

    await tester.drag(find.text('3'), const Offset(0, -30));
    await _settle(tester);
    expect(_left(tester, 'row'), closeTo(0, 0.5));
  });

  testWidgets('right to left, the row swipes the other way and the actions '
      'open on the left', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(
      _app(_row('row', log), direction: TextDirection.rtl),
    );
    final closed = tester.getTopRight(find.text('row')).dx;
    await _swipe(tester, 'row', _open);
    expect(
      tester.getTopRight(find.text('row')).dx,
      closeTo(closed + _strip, 0.5),
    );
    expect(tester.getTopLeft(find.text('row 0')).dx, closeTo(10, 0.5));
    expect(
      tester.getTopLeft(find.text('row 1')).dx,
      closeTo(20 + _actionWidth, 0.5),
    );

    await tester.tap(find.text('row 0'));
    await _settle(tester);
    expect(log, ['row action 0']);
  });
}
