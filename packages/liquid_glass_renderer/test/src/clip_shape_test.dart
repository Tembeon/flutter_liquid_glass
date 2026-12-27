import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/painting/rects.dart';
import 'package:liquid_glass_renderer/src/rendering/clip_shape.dart';

void main() {
  test('what a clip says it holds of a rect lies in both, off its edges', () {
    final random = Random(7);
    double of(double most) => random.nextDouble() * most;
    for (var i = 0; i < 2000; i++) {
      final at = Rect.fromLTWH(of(50), of(50), 20 + of(380), 20 + of(380));
      final radii = BorderRadius.only(
        topLeft: Radius.elliptical(of(60), of(60)),
        topRight: Radius.circular(of(60)),
        bottomLeft: Radius.circular(of(60)),
        bottomRight: Radius.elliptical(of(60), of(60)),
      );
      final rect = Rect.fromLTWH(of(300), of(300), of(200), of(200));
      final inset = of(2);
      for (final shape in [
        RectClip(at),
        RRectClip(radii.toRRect(at)),
        RSuperellipseClip(radii.toRSuperellipse(at)),
        OvalClip(at),
        PathClip(Path()..addRect(at)),
      ]) {
        final held = shape.heldIn(rect, inset);
        if (held == null) continue;
        expect(shape, isNot(isA<PathClip>()));
        expect(held.isEmpty, isFalse);
        expect(shape.holds(held), isTrue, reason: '$shape $rect');
        expect(encloses(rect, held), isTrue, reason: '$shape $rect');
        if (shape is! OvalClip) {
          expect(
            encloses(at.deflate(inset), held),
            isTrue,
            reason: '$shape $rect',
          );
        }
      }
    }
  });

  test('a rounded clip holds its box between its corners', () {
    const box = Rect.fromLTWH(10, 20, 350, 500);
    const row = Rect.fromLTWH(10, 20, 350, 52);
    for (final radius in [8.0, 16.0, 26.0]) {
      final corner = Radius.circular(radius);
      for (final (rect, least) in [
        (box, Rect.fromLTRB(11, 20 + 1.6 * radius, 359, 520 - 1.6 * radius)),
        (row, Rect.fromLTRB(10 + 1.6 * radius, 21, 360 - 1.6 * radius, 71)),
      ]) {
        for (final shape in [
          RRectClip(RRect.fromRectAndRadius(rect, corner)),
          RSuperellipseClip(RSuperellipse.fromRectAndRadius(rect, corner)),
        ]) {
          expect(
            encloses(shape.heldIn(rect, 1)!, least),
            isTrue,
            reason: '$radius $rect ${shape.heldIn(rect, 1)}',
          );
        }
      }
    }
  });
}
