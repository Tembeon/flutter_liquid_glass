import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/painting/rects.dart';
import 'package:liquid_glass_renderer/src/painting/screen_place.dart';
import 'package:vector_math/vector_math_64.dart' show Matrix4, Vector3;

void main() {
  test('coordinates lie shifted or scaled where the axes keep their places, '
      'and turned under anything else', () {
    Matrix4 at(double x, double y) =>
        Matrix4.translationValues(30, 40, 0)..scaleByVector3(Vector3(x, y, 1));

    expect(ScreenPlace.of(at(1, 1)), const Shifted(Offset(30, 40)));
    expect(ScreenPlace.of(at(1.5, 1)), const Scaled(1.5, 1));
    expect(ScreenPlace.of(at(1, 0.5)), const Scaled(1, 0.5));
    // Each entry that turns, skews, flips or bends alone.
    final turned = {
      'flipped across': at(-1, 1),
      'flipped down': at(1, -1),
      'flat': at(1, 0),
      'a quarter turn': Matrix4.rotationZ(pi / 2),
      'skewed across': at(1, 1)..setEntry(0, 1, 0.1),
      'skewed down': at(1, 1)..setEntry(1, 0, 0.1),
      'nearer across': at(1, 1)..setEntry(3, 0, 0.001),
      'nearer down': at(1, 1)..setEntry(3, 1, 0.001),
      'farther away': at(1, 1)..setEntry(3, 3, 2),
    };
    for (final MapEntry(key: name, value: matrix) in turned.entries) {
      expect(ScreenPlace.of(matrix), const Turned(), reason: name);
    }
  });

  test('a rect is a move of another where all four of its sides moved so', () {
    const was = Rect.fromLTRB(10, 20, 110, 70);
    const by = Offset(3, -4);
    final now = was.shift(by);
    expect(isMoveOf(now, was, by), isTrue);
    expect(isMoveOf(now, was, -by), isFalse);
    for (final off in [
      Rect.fromLTRB(now.left + 1, now.top, now.right, now.bottom),
      Rect.fromLTRB(now.left, now.top + 1, now.right, now.bottom),
      Rect.fromLTRB(now.left, now.top, now.right + 1, now.bottom),
      Rect.fromLTRB(now.left, now.top, now.right, now.bottom + 1),
    ]) {
      expect(isMoveOf(off, was, by), isFalse, reason: '$off');
    }
  });
}
