import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/painted_fills.dart';

const _delete = Color(0xFFFF0000);

class const _Notes({required final bool sliver, required final bool flags})
    extends StatefulWidget {
  @override
  State<_Notes> createState() => _NotesState();
}

class _NotesState() extends State<_Notes> {
  List<String> notes = ['a', 'b', 'c', 'd'];

  void change(List<String> next) => withSpring(
    const Spring.response(0.5),
    () => setState(() => notes = next),
  );

  Widget _row(String note) => GlassSwipeActions(
    key: ValueKey(note),
    trailing: [
      GlassSwipeAction(
        title: 'Delete',
        destructive: true,
        backgroundColor: _delete,
        onPressed: () => change([
          for (final other in notes)
            if (other != note) other,
        ]),
      ),
      if (widget.flags) GlassSwipeAction(title: 'Flag', onPressed: () {}),
    ],
    child: GlassListRow(title: Text(note)),
  );

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: const MediaQueryData(),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: GlassTestScope(
        child: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: 402,
            child: widget.sliver
                ? CustomScrollView(
                    slivers: [
                      GlassSliverListSection(
                        ids: notes,
                        itemCount: notes.length,
                        itemBuilder: (context, i) => _row(notes[i]),
                      ),
                    ],
                  )
                : ListView(
                    children: [
                      GlassListSection(
                        ids: notes,
                        children: [for (final note in notes) _row(note)],
                      ),
                    ],
                  ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  for (final sliver in [false, true]) {
    for (final full in [false, true]) {
      testWidgets('${full ? 'a full swipe' : 'a tap on Delete'} in a '
          '${sliver ? 'sliver' : 'box'} section stretches the button over the '
          'row, which goes on off its place as the rows below close up', (
        tester,
      ) async {
        await tester.pumpWidget(_Notes(sliver: sliver, flags: false));
        final row = tester.getRect(find.byType(GlassSwipeActions).at(1));
        final view = tester.renderObject<RenderBox>(find.byType(_Notes));
        final top = tester.getTopLeft(find.text('c')).dy;
        Rect button() => paintedFills(view, _delete).single.shown;
        final rest = tester.getTopLeft(find.text('b')).dx;
        // How far the content still stands in the row.
        double left() =>
            math.max(tester.getTopLeft(find.text('b')).dx, rest - row.width);

        final finger = await tester.startGesture(
          Offset(row.right - 5, row.center.dy),
        );
        for (var i = 0; i < 10; i++) {
          await finger.moveBy(Offset(full ? -35 : -12, 0));
          await tester.pump(glassPumpStep);
        }
        final from = button().width;
        await finger.up();
        if (!full) {
          await tester.settleMotion();
          await tester.tap(find.text('Delete'));
        }
        var content = left();
        var width = from;
        var closed = 0.0;
        for (var i = 0; i < 40; i++) {
          await tester.pump(glassPumpStep);
          closed = (top - tester.getTopLeft(find.text('c')).dy) / row.height;
          if (closed > 0.97) break;
          // The content goes on the way it was swiped, never back, and the
          // button grows into all the room it leaves.
          expect(left(), lessThanOrEqualTo(content + 0.01), reason: '$i');
          content = left();
          expect(button().width, greaterThanOrEqualTo(width - 0.01));
          width = button().width;
          final whole = row.width - 2 * 10;
          if (!full) {
            expect(
              (width - from) / (whole - from),
              closeTo(closed, 0.12),
              reason: 'frame $i',
            );
          }
        }
        expect(closed, greaterThan(0.97));
        expect(width, greaterThan(row.width - 40));
        await tester.settleMotion();
        expect(find.text('b'), findsNothing);
        expect(paintedFills(view, _delete), isEmpty);
      });
    }
  }

  testWidgets('a deleted row that comes back before it is gone closes', (
    tester,
  ) async {
    await tester.pumpWidget(const _Notes(sliver: true, flags: true));
    final list = tester.state<_NotesState>(find.byType(_Notes));
    final left = tester.getTopLeft(find.text('b')).dx;
    await tester.drag(find.text('b'), const Offset(-200, 0), touchSlopX: 0);
    await tester.settleMotion();
    await tester.tap(find.text('Delete'));
    await tester.pumpMotionFrames(6);
    list.change(['a', 'b', 'c', 'd']);
    await tester.settleMotion();
    expect(tester.getTopLeft(find.text('b')).dx, closeTo(left, 0.5));
    await tester.drag(find.text('b'), const Offset(-200, 0), touchSlopX: 0);
    await tester.settleMotion();
    expect(find.text('Flag'), findsOneWidget);
  });
}
