import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:liquid_glass_renderer/src/painting/drawn_shape.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_field.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_shape.dart';
import 'package:liquid_glass_renderer/src/painting/rects.dart';
import 'package:liquid_glass_renderer/src/painting/shape_distances.dart';
import 'package:liquid_glass_renderer/src/painting/shape_row.dart';
import 'package:meta/meta.dart';

/// What glass measures of a shape that the shaders do not work out themselves.
@internal
extension MeasuredShape on LiquidShape {
  /// The outline in a box of [size] for a [LiquidPathShape] and for a
  /// [LiquidRoundedSuperellipse] whose left corners differ from its right ones;
  /// null for a shape the shaders tell from a few numbers.
  PathShapeBody? measuredIn(Size size) => switch (this) {
    final LiquidPathShape path => path.bodyIn(size),
    final LiquidRoundedSuperellipse box when box.isLopsided =>
      SquircleCorners.bodyOf(box, steadySize(size)),
    _ => null,
  };
}

/// The four quadrants of a rounded superellipse with corners of any radii, as
/// Impeller's `MakeBoundsRadii` cuts it: the radii at the ends of each side
/// split it in their own ratio, and each quadrant is one of a symmetric rounded
/// superellipse around the point where its two splits meet. The shape is what
/// lies in all of them, so where two of them overlap in its middle the nearer
/// edge says how deep a point is.
@internal
final class SquircleCorners {
  SquircleCorners._(this._size, this._quadrants)
    : _distances = ShapeDistances([
        for (final quadrant in _quadrants) quadrant.row,
      ]);

  factory SquircleCorners._of(BorderRadius corners, Size size) {
    final fitted = corners.toRSuperellipse(Offset.zero & size).scaleRadii();
    final Size(:width, :height) = size;
    double split(double before, double after) =>
        before + after <= 0 ? 0.5 : before / (before + after);
    final top = width * split(fitted.tlRadiusX, fitted.trRadiusX);
    final bottom = width * split(fitted.blRadiusX, fitted.brRadiusX);
    final left = height * split(fitted.tlRadiusY, fitted.blRadiusY);
    final right = height * split(fitted.trRadiusY, fitted.brRadiusY);
    return SquircleCorners._(size, [
      for (final (x, y, center, radius) in [
        (-1, -1, Offset(top, left), fitted.tlRadiusX),
        (1, -1, Offset(top, right), fitted.trRadiusX),
        (-1, 1, Offset(bottom, left), fitted.blRadiusX),
        (1, 1, Offset(bottom, right), fitted.brRadiusX),
      ])
        if (_reachOf(x, y, center, size) case final reach when !reach.isEmpty)
          _Quadrant(x, y, center, reach, radius),
    ]);
  }

  static Size _reachOf(int x, int y, Offset center, Size size) => Size(
    x < 0 ? center.dx : size.width - center.dx,
    y < 0 ? center.dy : size.height - center.dy,
  );

  final Size _size;
  final List<_Quadrant> _quadrants;
  final ShapeDistances _distances;

  static final List<(BorderRadius, PathShapeBody)> _bodies = [];
  static const int _kept = 8;

  /// The body of [shape] in a box of [size], the same one for equal corners and
  /// sizes.
  static PathShapeBody bodyOf(LiquidRoundedSuperellipse shape, Size size) {
    final corners = shape.borderRadius;
    for (final (of, body) in _bodies) {
      if (body.size == size && of == corners) return body;
    }
    final body = PathShapeBody(
      size,
      Path()..addRSuperellipse(corners.toRSuperellipse(Offset.zero & size)),
      bounds: Offset.zero & size,
      measure: SquircleCorners._of(corners, size)._measured,
    );
    if (_bodies.length >= _kept) _bodies.removeAt(0);
    _bodies.add((corners, body));
    return body;
  }

  LiquidGlassField _measured(
    Path path, {
    required double step,
    required int margin,
  }) {
    final Size(:width, :height) = _size;
    final columns = (width / step).ceil() + 2 * margin + 1;
    final rows = (height / step).ceil() + 2 * margin + 1;
    final origin = Offset(-margin * step, -margin * step);
    final samples = Float32List(columns * rows * 4);
    final half = _size.shortestSide / 2;
    for (var row = 0, at = 0; row < rows; row++) {
      final y = origin.dy + row * step;
      for (var column = 0; column < columns; column++, at += 4) {
        final (distance, x: gx, y: gy) = _sample(origin.dx + column * step, y);
        samples[at] = distance;
        samples[at + 1] = gx;
        samples[at + 2] = gy;
        samples[at + 3] = half;
      }
    }
    return LiquidGlassField(
      samples: samples,
      columns: columns,
      rows: rows,
      origin: origin,
      step: step,
      edge: path,
    );
  }

  (double, {double x, double y}) _sample(double x, double y) {
    final Size(:width, :height) = _size;
    final acrossSide = x < width / 2 ? -1.0 : 1.0;
    final downSide = y < height / 2 ? -1.0 : 1.0;
    final across = math.max(-x, x - width);
    final down = math.max(-y, y - height);
    var distance = math.max(across, down);
    var gx = across > down ? acrossSide : 0.0;
    var gy = across > down ? 0.0 : downSide;
    for (final (index, quadrant) in _quadrants.indexed) {
      if (!quadrant.holds(x, y)) continue;
      _distances.sampleUnion([index], x, y, 0);
      if (_distances.distance < distance) continue;
      distance = _distances.distance;
      gx = _distances.opticalX;
      gy = _distances.opticalY;
    }
    return (distance, x: gx, y: gy);
  }
}

final class _Quadrant {
  _Quadrant(this._x, this._y, this._center, Size reach, double radius)
    : row = ShapeRow.of(
        LiquidRoundedSuperellipse(radius: radius),
        size: reach * 2,
        center: _center,
        basis: (
          axisX: const Offset(1, 0),
          axisY: const Offset(0, 1),
          determinant: 1,
        ),
        devicePixelRatio: 1,
        blend: 0,
        startsGroup: true,
      );

  // Which way from [_center] the quadrant lies.
  final int _x;
  final int _y;
  final Offset _center;

  final ShapeRow row;

  bool holds(double x, double y) =>
      (x - _center.dx) * _x >= 0 && (y - _center.dy) * _y >= 0;
}
