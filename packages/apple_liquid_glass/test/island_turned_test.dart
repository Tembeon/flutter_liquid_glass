import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/islands.dart';

/// Where every body of the container draws now, on the container's plane.
List<Rect> _bodies(WidgetTester tester) {
  final host = tester.renderObject<RenderBox>(find.byType(GlassContainer));
  return [
    for (final element in find.byType(GlassSurface).evaluate())
      if (element.widget case GlassSurface(:final frame?)
          when frame.value.opacity > 0)
        MatrixUtils.transformRect(
          element.renderObject!.getTransformTo(host),
          frame.value.rect ??
              Offset.zero & (element.renderObject! as RenderBox).size,
        ),
  ]..sort((a, b) => a.left.compareTo(b.left));
}

void main() {
  for (final (turnName, turn, stray) in [
    ('turned about its upright', Matrix4.rotationY(0.9), 0.5),
    (
      'seen in perspective',
      Matrix4.identity()
        ..setEntry(3, 2, 0.001)
        ..rotateY(0.6),
      2.0,
    ),
    ('turned in the screen', Matrix4.rotationZ(0.2), 2.0),
  ]) {
    for (final (name, slides, before, after) in [
      ('one that comes in beside another', false, ['aaa'], ['aaa', 'bb']),
      ('one that leaves', false, ['aaa', 'bb'], ['aaa']),
      ('two that change places', true, ['aaa', 'b'], ['b', 'aaa']),
      (
        'one that comes in as the rest slide',
        true,
        ['aa', 'b'],
        [
          'aa',
          'ccc',
          'b',
        ],
      ),
    ]) {
      testWidgets('islands of a container $turnName move over its plane as on '
          'a flat one: $name', (tester) async {
        Future<List<List<Rect>>> run(Matrix4 turn) async {
          MotionClock.debugReset();
          await tester.pumpWidget(const SizedBox());
          final row = GlobalKey<IslandRowState>();
          await tester.pumpWidget(
            Transform(
              alignment: Alignment.center,
              transform: turn,
              child: IslandRow(key: row, ids: before, slides: slides),
            ),
          );
          await tester.settleMotion();
          withSpring(Spring.smooth, () => row.currentState!.change(after));
          final frames = <List<Rect>>[];
          for (var i = 0; i < 60; i++) {
            await tester.pump(glassPumpStep);
            frames.add(_bodies(tester));
          }
          return frames;
        }

        final flat = await run(Matrix4.identity());
        final turned = await run(turn);
        for (final (i, bodies) in flat.indexed) {
          final reason = 'frame $i: $bodies, turned ${turned[i]}';
          expect(turned[i].length, bodies.length, reason: reason);
          for (final (j, body) in bodies.indexed) {
            expect(
              turned[i][j],
              within(distance: i == flat.length - 1 ? 0.1 : stray, from: body),
              reason: reason,
            );
          }
        }
      });
    }
  }
}
