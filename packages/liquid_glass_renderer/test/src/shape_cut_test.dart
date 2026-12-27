import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/rendering/clip_shape.dart';
import 'package:liquid_glass_renderer/src/rendering/shape_cut.dart';

final _sheet = RRect.fromRectAndCorners(
  const Rect.fromLTWH(10, 20, 100, 60),
  topLeft: const Radius.circular(4),
  topRight: const Radius.circular(8),
  bottomRight: const Radius.circular(12),
  bottomLeft: const Radius.circular(16),
);

void main() {
  test('a cut keeps each corner where a mirror or a quarter turn puts it', () {
    expect(
      mapShapeCut(Matrix4.diagonal3Values(-1, 1, 1), _sheet),
      RRect.fromRectAndCorners(
        const Rect.fromLTWH(-110, 20, 100, 60),
        topLeft: const Radius.circular(8),
        topRight: const Radius.circular(4),
        bottomRight: const Radius.circular(16),
        bottomLeft: const Radius.circular(12),
      ),
    );
    final turned = mapShapeCut(Matrix4.rotationZ(pi / 2), _sheet);
    expect(
      turned.outerRect,
      rectMoreOrLessEquals(const Rect.fromLTWH(-80, 10, 60, 100)),
    );
    expect(
      [
        for (final corner in [
          turned.tlRadius,
          turned.trRadius,
          turned.brRadius,
          turned.blRadius,
        ])
          corner.x,
      ],
      [16, 4, 8, 12].map((radius) => moreOrLessEquals(radius.toDouble())),
    );
  });

  test('a cut turned askew is the box around it', () {
    final cut = mapShapeCut(Matrix4.rotationZ(pi / 6), _sheet);
    expect(cut.isRect, isTrue);
    expect(
      cut.outerRect,
      rectMoreOrLessEquals(
        MatrixUtils.transformRect(
          Matrix4.rotationZ(pi / 6),
          _sheet.outerRect,
        ),
      ),
    );
  });

  test('corners too round for their box shrink as Flutter shrinks them', () {
    const pill = Rect.fromLTWH(0, 0, 100, 40);
    final cut = mapShapeCut(
      Matrix4.identity(),
      RRect.fromRectAndRadius(pill, const Radius.circular(999)),
    );
    expect(cut.tlRadius.x, moreOrLessEquals(20));
  });

  test('two cuts keep a corner round where it is the corner of one', () {
    final kept = shapeCutIn(
      _sheet,
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(50, 0, 200, 200),
        const Radius.circular(30),
      ),
    );
    expect(kept.outerRect, const Rect.fromLTRB(50, 20, 110, 80));
    expect(kept.tlRadius, Radius.zero);
    expect(kept.blRadius, Radius.zero);
    expect(kept.trRadius, const Radius.circular(8));
    expect(kept.brRadius, const Radius.circular(12));
  });

  test('cuts that do not meet keep nothing', () {
    final kept = shapeCutIn(
      _sheet,
      RRect.fromRectAndRadius(const Rect.fromLTWH(200, 200, 9, 9), Radius.zero),
    );
    expect(kept.isEmpty, isTrue);
  });

  test('a cut holds what its corners leave whole', () {
    expect(shapeCutHolds(_sheet, const Rect.fromLTWH(20, 30, 60, 30)), isTrue);
    expect(shapeCutHolds(_sheet, const Rect.fromLTWH(10, 40, 100, 10)), isTrue);
    expect(shapeCutHolds(_sheet, _sheet.outerRect), isFalse);
    expect(shapeCutHolds(_sheet, const Rect.fromLTWH(9, 30, 60, 30)), isFalse);
  });

  test('a clip that is no box of round corners counts as one', () {
    const box = Rect.fromLTWH(0, 0, 80, 40);
    final identity = Matrix4.identity();
    expect(
      shapeCutOf(PathClip(Path()..addOval(box)), identity),
      RRect.fromRectAndRadius(box, Radius.zero),
    );
    expect(shapeCutOf(OvalClip(box), identity).outerRect, box);
  });
}
