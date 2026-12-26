import 'dart:math' as math;

import 'package:apple_liquid_glass/src/foundation/transform_between.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final scaled = GlobalKey();
  final turned = GlobalKey();
  final flat = GlobalKey();
  final holder = GlobalKey();

  // Three boxes in one stack, which a scale of the whole tree shows larger.
  Widget tree() => Directionality(
    textDirection: TextDirection.ltr,
    child: Transform.scale(
      scale: 1.5,
      child: Stack(
        key: holder,
        children: [
          Positioned(
            left: 100,
            top: 40,
            child: Transform.scale(
              scale: 2,
              child: SizedBox(key: scaled, width: 30, height: 20),
            ),
          ),
          Positioned(
            left: 300,
            top: 200,
            child: Transform.rotate(
              angle: math.pi / 6,
              child: SizedBox(key: turned, width: 50, height: 10),
            ),
          ),
          Positioned(
            left: 200,
            top: 100,
            child: Transform.scale(
              scaleX: 0,
              child: SizedBox(key: flat, width: 10, height: 10),
            ),
          ),
        ],
      ),
    ),
  );

  testWidgets('a place in another box is the one the screen shows there', (
    tester,
  ) async {
    await tester.pumpWidget(tree());
    RenderBox box(GlobalKey key) => tester.renderObject(find.byKey(key));

    const place = Offset(7, 3);
    for (final (from, to) in [
      (scaled, turned),
      (turned, scaled),
      (scaled, holder),
      (holder, scaled),
      (turned, turned),
    ]) {
      expect(
        MatrixUtils.transformPoint(
          transformBetween(box(from), box(to)),
          place,
        ),
        offsetMoreOrLessEquals(
          box(to).globalToLocal(box(from).localToGlobal(place)),
          epsilon: 1e-9,
        ),
        reason: '$from in $to',
      );
    }
    expect(
      MatrixUtils.transformPoint(transformBetween(box(scaled), null), place),
      box(scaled).localToGlobal(place),
    );
  });

  testWidgets('a box that shows as a line holds no place', (tester) async {
    await tester.pumpWidget(tree());
    expect(
      transformBetween(
        tester.renderObject(find.byKey(scaled)),
        tester.renderObject(find.byKey(flat)),
      ),
      Matrix4.zero(),
    );
  });
}
