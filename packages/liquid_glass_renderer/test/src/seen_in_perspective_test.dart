import 'dart:ui';

import 'package:flutter/painting.dart' show MatrixUtils;
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/rendering/filter_pass_transform.dart';
import 'package:vector_math/vector_math_64.dart';

/// Glass on a page that turns about both of its axes, [near] a pixel, the way
/// an app's flip does it.
Matrix4 _turned({required double near}) => Matrix4.identity()
  ..translateByDouble(200, 300, 0, 1)
  ..setEntry(3, 2, near)
  ..rotateY(0.9)
  ..rotateX(0.5)
  ..translateByDouble(-120, -80, 0, 1);

const _bounds = Rect.fromLTRB(20, 10, 260, 170);

double _depth(Matrix4 at, Offset point) =>
    at.entry(3, 0) * point.dx + at.entry(3, 1) * point.dy + at.entry(3, 3);

void main() {
  test('glass seen in perspective is the flat glass over its four corners', () {
    final toScreen = _turned(near: 0.002);
    final toGlass = layerSeenAt(toScreen, _bounds)!;
    // The flat glass takes no corner to itself: they miss it by as much, two
    // one way and two the other.
    var sum = Offset.zero;
    for (final corner in [
      _bounds.topLeft,
      _bounds.topRight,
      _bounds.bottomLeft,
      _bounds.bottomRight,
    ]) {
      expect(_depth(toScreen, corner), greaterThan(0));
      final seen = MatrixUtils.transformPoint(toScreen, corner);
      sum += MatrixUtils.transformPoint(toGlass, seen) - corner;
    }
    expect(sum.distance, lessThan(1e-6));
  });

  test('glass with a corner behind the eye is the flat glass that lies along '
      'it in its middle', () {
    final toScreen = _turned(near: 0.012);
    expect(
      [
        _bounds.topLeft,
        _bounds.topRight,
        _bounds.bottomLeft,
        _bounds.bottomRight,
      ].any((corner) => _depth(toScreen, corner) <= 0),
      isTrue,
    );
    final toGlass = layerSeenAt(toScreen, _bounds)!;
    for (final away in const [
      Offset.zero,
      Offset(0.01, 0),
      Offset(0, 0.01),
      Offset(-0.01, 0.01),
    ]) {
      final seen = MatrixUtils.transformPoint(toScreen, _bounds.center + away);
      final back = MatrixUtils.transformPoint(toGlass, seen) - _bounds.center;
      expect((back - away).distance, lessThan(2e-5), reason: '$away');
    }
  });
}
