import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/list_host.dart';
import 'support/painted_fills.dart';
import 'support/swipe_rows.dart';

const _red = Color(0xFFFF0000);

/// Three rows, the second with a Delete for as long as [_RowsState.acts].
class const _Rows({
  required final VoidCallback onDelete,
  required final GlassSwipeActionsController controller,
  final Future<bool> Function()? confirm,
  super.key,
}) extends StatefulWidget {
  @override
  State<_Rows> createState() => _RowsState();
}

class _RowsState() extends State<_Rows> {
  final ValueNotifier<bool> acts = ValueNotifier(true);
  List<String> notes = ['a', 'b', 'c'];

  void delete() => withSpring(
    Spring.smooth,
    () => setState(() => notes = ['a', 'c']),
  );

  @override
  void dispose() {
    acts.dispose();
    super.dispose();
  }

  // The row hears of its actions by itself, also while it leaves.
  Widget _row(String note) => ValueListenableBuilder(
    valueListenable: acts,
    builder: (context, acts, child) => GlassSwipeActions(
      controller: note == 'b' ? widget.controller : null,
      trailing: [
        if (acts && note == 'b')
          GlassSwipeAction(
            title: 'Delete',
            destructive: true,
            backgroundColor: _red,
            confirm: widget.confirm,
            onPressed: widget.onDelete,
          ),
      ],
      child: child!,
    ),
    child: GlassListRow(title: Text(note)),
  );

  @override
  Widget build(BuildContext context) => listHost(
    GlassListSection(
      ids: notes,
      children: [
        for (final note in notes)
          KeyedSubtree(key: ValueKey(note), child: _row(note)),
      ],
    ),
  );
}

void main() {
  final key = GlobalKey<_RowsState>();
  late GlassSwipeActionsController controller;
  setUp(() => controller = GlassSwipeActionsController());
  tearDown(() => controller.dispose());

  double moved(WidgetTester tester) =>
      tester.getTopLeft(find.text('b')).dx -
      tester.getTopLeft(find.text('a')).dx;

  // How much of the row's place neither its content nor its action covers,
  // with [gap] points around the action free.
  double empty(WidgetTester tester) {
    final view = tester.renderObject<RenderBox>(find.byType(_Rows));
    final fills = paintedFills(view, _red);
    final shown = fills.isEmpty ? 0.0 : fills.single.shown.width;
    return -moved(tester) - shown - 2 * 10;
  }

  Future<void> fullSwipe(WidgetTester tester) async {
    final finger = await tester.startGesture(tester.getCenter(find.text('b')));
    await finger.moveBy(const Offset(-380, 0));
    await tester.pump(swipeCatchUp);
    await finger.up();
    await tester.pumpMotionFrames(2);
  }

  for (final (moment, settles) in [('at rest', true), ('on its way', false)]) {
    testWidgets('a row a full swipe swept off comes home, its action under it, '
        'when its app takes the actions away instead of the row, $moment', (
      tester,
    ) async {
      // The frames of the way home: how far the row stands off, and what shows
      // of its action.
      Future<List<(double, double)>> home(VoidCallback send) async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          _Rows(key: key, controller: controller, onDelete: () {}),
        );
        await fullSwipe(tester);
        if (settles) await tester.settleMotion();
        expect(moved(tester), lessThan(-300));
        send();
        final frames = <(double, double)>[];
        for (var i = 0; i < 90; i++) {
          await tester.pump(glassPumpStep);
          frames.add((moved(tester), empty(tester)));
        }
        return frames;
      }

      final closed = await home(() => controller.close());
      final taken = await home(() => key.currentState!.acts.value = false);
      for (final (i, (off, bare)) in taken.indexed) {
        // A swept row on its way hears a frame later that its actions went, and
        // stands a little further off by then.
        if (!settles) {
          if (i > 1) expect(bare, lessThan(closed[i - 1].$2 + 2));
          continue;
        }
        expect(off, moreOrLessEquals(closed[i].$1, epsilon: 0.01));
        expect(bare, moreOrLessEquals(closed[i].$2, epsilon: 0.01));
      }
      expect(moved(tester), closeTo(0, 0.5));
      expect(controller.openSide, isNull);
      expect(tester.binding.hasScheduledFrame, isFalse);

      // It takes no swipe any more, and nothing shows under it.
      await tester.drag(find.text('b'), const Offset(-200, 0), touchSlopX: 0);
      await tester.settleMotion();
      expect(moved(tester), 0);
      key.currentState!.acts.value = true;
      await tester.pump();
      controller.open();
      await tester.settleMotion();
      expect(moved(tester), lessThan(-50));
      expect(find.text('Delete'), findsOneWidget);
    });
  }

  testWidgets('a deleted row goes off under its action though its app takes '
      'the action away on the way', (tester) async {
    await tester.pumpWidget(
      _Rows(
        key: key,
        controller: controller,
        onDelete: () => key.currentState!.delete(),
      ),
    );
    controller.open();
    await tester.settleMotion();
    await tester.tap(find.text('Delete'));
    await tester.pumpMotionFrames(3);
    var last = moved(tester);
    expect(last, lessThan(-80));
    key.currentState!.acts.value = false;
    for (var i = 0; i < 60; i++) {
      await tester.pump(glassPumpStep);
      if (find.text('b').evaluate().isEmpty) break;
      expect(moved(tester), lessThanOrEqualTo(last + 0.01));
      if (moved(tester) > -400) expect(empty(tester), lessThan(1));
      last = moved(tester);
    }
    await tester.settleMotion();
    expect(find.text('b'), findsNothing);
  });

  for (final yes in [true, false]) {
    testWidgets('a confirm that answers $yes after its action has gone sends '
        'the swept row home', (tester) async {
      final answer = Completer<bool>();
      var deleted = 0;
      await tester.pumpWidget(
        _Rows(
          key: key,
          controller: controller,
          confirm: () => answer.future,
          onDelete: () => deleted++,
        ),
      );
      await fullSwipe(tester);
      await tester.settleMotion();
      key.currentState!.acts.value = false;
      await tester.settleMotion();
      expect(empty(tester), lessThan(1));
      answer.complete(yes);
      await tester.pump();
      await tester.settleMotion();
      expect(deleted, yes ? 1 : 0);
      expect(moved(tester), closeTo(0, 0.5));
    });
  }

  testWidgets('a controller opens no row that is swept off; once it is closed '
      'it opens', (tester) async {
    await tester.pumpWidget(
      _Rows(key: key, controller: controller, onDelete: () {}),
    );
    await fullSwipe(tester);
    await tester.settleMotion();
    final off = moved(tester);
    expect(off, lessThan(-350));
    controller.open();
    await tester.settleMotion();
    expect(moved(tester), off);
    expect(controller.openSide, isNull);

    controller.close();
    await tester.settleMotion();
    expect(moved(tester), 0);
    controller.open();
    await tester.settleMotion();
    expect(moved(tester), inExclusiveRange(-200, -50));
    expect(controller.openSide, GlassSwipeSide.trailing);
  });
}
