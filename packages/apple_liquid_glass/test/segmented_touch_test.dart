import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/list_host.dart';

/// A gesture that waits for a pointer, and whether it got it.
final class _Next() extends GestureArenaMember {
  bool? won;

  @override
  void acceptGesture(int pointer) => won = true;

  @override
  void rejectGesture(int pointer) => won = false;
}

Widget _host({required bool scrolls}) {
  final control = GlassSegmentedControl<int>(
    groupValue: 0,
    onChanged: (_) {},
    segments: [
      for (var i = 0; i < 4; i++) GlassSegment(value: i, label: Text('$i')),
    ],
  );
  return listHost(
    scrolls ? ListView(children: [control]) : Center(child: control),
  );
}

void main() {
  var pointer = 77;
  for (final scrolls in [true, false]) {
    for (final end in ['lifted', 'cancelled']) {
      testWidgets('a touch on a segment, held a while and $end, '
          '${scrolls ? 'in a scroll view, ' : ''}leaves its pointer to the '
          'next gesture', (tester) async {
        await tester.pumpWidget(_host(scrolls: scrolls));
        final arena = GestureBinding.instance.gestureArena;
        for (final held in [0, 16, 100, 700]) {
          pointer++;
          final finger = await tester.startGesture(
            tester.getCenter(find.text('2')),
            pointer: pointer,
          );
          await tester.pump(Duration(milliseconds: held));
          await (end == 'lifted' ? finger.up() : finger.cancel());
          await tester.pump();

          final next = _Next();
          final entry = arena.add(pointer, next);
          arena.close(pointer);
          await tester.pump();
          expect(next.won, isTrue, reason: 'held $held ms');
          entry.resolve(GestureDisposition.rejected);
        }
      });
    }
  }
}
