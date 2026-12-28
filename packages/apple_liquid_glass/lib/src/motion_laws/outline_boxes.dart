import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:liquid_glass_renderer/painting.dart';

/// Rounded boxes laid out for inner loops: per box its center, half
/// extents and the radius of each of its corners, clamped to half its
/// thickness.
///
/// A sheet's glass rounds its top corners less than its bottom ones, as
/// UIKit's one SDF element of a floating sheet does, and on iPhone Duo its left
/// ones apart from its right ones; every point of a box lies in the quarter of
/// it that gives it its radius.
///
/// The menu's fused outline, the plain union of rounded boxes and the
/// popover's field measure distances and optical corners through it.
@internal
class OutlineBoxes(List<RRect> shapes) {
  /// Lays out [shapes], whose corners are circular.
  this : length = shapes.length, _data = Float64List(shapes.length * _stride) {
    for (var i = 0; i < shapes.length; i++) {
      final shape = shapes[i];
      assertCircularCorners(shape);
      final hx = shape.width / 2;
      final hy = shape.height / 2;
      final half = math.min(hx, hy);
      _data[i * _stride] = shape.center.dx;
      _data[i * _stride + 1] = shape.center.dy;
      _data[i * _stride + 2] = hx;
      _data[i * _stride + 3] = hy;
      _data[i * _stride + _corners] = math.min(shape.tlRadiusX, half);
      _data[i * _stride + _corners + 1] = math.min(shape.trRadiusX, half);
      _data[i * _stride + _corners + 2] = math.min(shape.blRadiusX, half);
      _data[i * _stride + _corners + 3] = math.min(shape.brRadiusX, half);
    }
  }

  static const int _stride = 8;

  // Where a box's radii start: the top left one, the top right one, and the
  // bottom ones the same.
  static const int _corners = 4;

  /// The number of boxes.
  final int length;

  final Float64List _data;

  /// The x of box [i]'s center.
  double centerX(int i) => _data[i * _stride];

  /// The y of box [i]'s center.
  double centerY(int i) => _data[i * _stride + 1];

  /// Half the width of box [i].
  double halfX(int i) => _data[i * _stride + 2];

  /// Half the height of box [i].
  double halfY(int i) => _data[i * _stride + 3];

  /// The radius of the corner of box [i] at its [right] and [bottom] side, at
  /// most [halfMinor].
  double cornerOf(int i, {required bool right, required bool bottom}) =>
      _data[i * _stride + _corners + (bottom ? 2 : 0) + (right ? 1 : 0)];

  /// The radius of the corner in the quarter of box [i] that (x, y) lies in.
  double radiusAt(int i, double x, double y) => cornerOf(
    i,
    right: x >= _data[i * _stride],
    bottom: y >= _data[i * _stride + 1],
  );

  /// The half thickness of box [i].
  double halfMinor(int i) =>
      math.min(_data[i * _stride + 2], _data[i * _stride + 3]);

  /// The corner radius box [i]'s optical normals turn on for an exact
  /// [radius] of its: [radius] times
  /// [LiquidGlassField.opticalCornerScale], at most [halfMinor].
  double opticalOf(int i, double radius) =>
      math.min(radius * LiquidGlassField.opticalCornerScale, halfMinor(i));

  /// Whether box [i]'s optical normals ever differ from its exact ones:
  /// false for a capsule or a circle, whose corners are already as round
  /// as its thickness allows.
  bool turns(int i) {
    final half = halfMinor(i);
    for (var corner = 0; corner < 4; corner++) {
      final radius = _data[i * _stride + _corners + corner];
      if (radius > 0 && radius < half) return true;
    }
    return false;
  }

  /// The signed distance from (x, y) to box [i].
  double distance(int i, double x, double y) {
    final r = radiusAt(i, x, y);
    final qx = (x - centerX(i)).abs() - halfX(i) + r;
    final qy = (y - centerY(i)).abs() - halfY(i) + r;
    return boxDistance(qx, qy, r);
  }

  /// Whether (x, y) lies where box [i]'s optical normals can differ from
  /// its exact ones: in the square of a corner of the optical radius.
  bool inOpticalCorner(int i, double x, double y) {
    final optical = opticalOf(i, radiusAt(i, x, y));
    return (x - centerX(i)).abs() > halfX(i) - optical &&
        (y - centerY(i)).abs() > halfY(i) - optical;
  }

  /// Whether [x] may lie in the columns of box [i]'s optical corners, top
  /// or bottom: the horizontal half of [inOpticalCorner], which holds less
  /// where the row's corner is the smaller one ([inOpticalCornerRows]).
  bool inOpticalCornerColumns(int i, double x) {
    final right = x >= centerX(i);
    final radius = math.max(
      cornerOf(i, right: right, bottom: false),
      cornerOf(i, right: right, bottom: true),
    );
    return (x - centerX(i)).abs() > halfX(i) - opticalOf(i, radius);
  }

  /// Whether [y] may lie in the rows of box [i]'s optical corners, left or
  /// right: the vertical half of [inOpticalCorner].
  bool inOpticalCornerRows(int i, double y) {
    final bottom = y >= centerY(i);
    final radius = math.max(
      cornerOf(i, right: false, bottom: bottom),
      cornerOf(i, right: true, bottom: bottom),
    );
    return (y - centerY(i)).abs() > halfY(i) - opticalOf(i, radius);
  }

  /// The rotation from box [i]'s exact normal at (x, y) to its optical
  /// normal, the one a corner [LiquidGlassField.opticalCornerScale] times
  /// rounder gives, as (cos, sin) written into [out] at [at].
  void opticalTurn(int i, double x, double y, Float64List out, int at) {
    final exact = radiusAt(i, x, y);
    final optical = opticalOf(i, exact);
    final px = x - centerX(i);
    final py = y - centerY(i);
    final ax = px.abs() - halfX(i);
    final ay = py.abs() - halfY(i);
    writeOpticalTurn(
      exact: exact,
      optical: optical,
      ox: ax + optical,
      oy: ay + optical,
      ex: ax + exact,
      ey: ay + exact,
      mirrored: (px < 0) != (py < 0),
      out: out,
      at: at,
    );
  }
}

/// Writes into [out] at [at], as (cos, sin), the rotation from a rounded
/// box's exact normal at a point to its optical one.
///
/// [ex], [ey] are the point's offsets past the inner corner of the exact
/// radius [exact] along each axis, [ox], [oy] past that of the [optical]
/// radius, both measured in the box's quadrant; [mirrored] is true in the
/// two quadrants whose axes turn the other way. Outside the optical
/// corner, or where the optical radius is no rounder, the turn is none.
@internal
@pragma('vm:prefer-inline')
void writeOpticalTurn({
  required double exact,
  required double optical,
  required double ox,
  required double oy,
  required double ex,
  required double ey,
  required bool mirrored,
  required Float64List out,
  required int at,
}) {
  out[at] = 1;
  out[at + 1] = 0;
  if (optical <= exact || ox <= 0 || oy <= 0) return;
  double enx;
  double eny;
  if (ex > 0 && ey > 0) {
    final length = math.sqrt(ex * ex + ey * ey);
    enx = ex / length;
    eny = ey / length;
  } else if (ex > ey) {
    enx = 1;
    eny = 0;
  } else {
    enx = 0;
    eny = 1;
  }
  final length = math.sqrt(ox * ox + oy * oy);
  final onx = ox / length;
  final ony = oy / length;
  out[at] = enx * onx + eny * ony;
  out[at + 1] = (enx * ony - eny * onx) * (mirrored ? -1 : 1);
}

/// Normalizes the (cos, sin) pair at [at], blended from several turns.
@internal
void normalizeTurn(Float64List turn, int at) {
  final c = turn[at];
  final s = turn[at + 1];
  final length = math.sqrt(c * c + s * s);
  if (length < 1e-9) {
    turn[at] = 1;
    turn[at + 1] = 0;
  } else {
    turn[at] = c / length;
    turn[at + 1] = s / length;
  }
}

/// The signed distance of a rounded box from its corner-relative offsets
/// [qx], [qy] (the distance past the box's inner rectangle along each
/// axis) and its corner radius [r].
@internal
double boxDistance(double qx, double qy, double r) {
  double outside;
  if (qx > 0) {
    outside = qy > 0 ? math.sqrt(qx * qx + qy * qy) : qx;
  } else {
    outside = qy > 0 ? qy : 0;
  }
  final inner = qx > qy ? qx : qy;
  return outside + (inner < 0 ? inner : 0.0) - r;
}

/// Whether rounded box [outer] covers rounded box [inner]: every corner
/// circle of [inner] lies inside it, and with them, [outer] being convex,
/// all of [inner].
@internal
bool encloses(RRect outer, RRect inner) {
  final boxes = OutlineBoxes([outer, inner]);
  for (final (sx, sy) in const [
    (-1.0, -1.0),
    (1.0, -1.0),
    (-1.0, 1.0),
    (1.0, 1.0),
  ]) {
    final r = boxes.cornerOf(1, right: sx > 0, bottom: sy > 0);
    final x = boxes.centerX(1) + sx * (boxes.halfX(1) - r);
    final y = boxes.centerY(1) + sy * (boxes.halfY(1) - r);
    if (boxes.distance(0, x, y) > -r) return false;
  }
  return true;
}

/// Asserts that [shape]'s corners are circular, which [OutlineBoxes] requires.
@internal
void assertCircularCorners(RRect shape) {
  assert(
    shape.tlRadiusX == shape.tlRadiusY &&
        shape.trRadiusX == shape.trRadiusY &&
        shape.blRadiusX == shape.blRadiusY &&
        shape.brRadiusX == shape.brRadiusY,
    'Glass distance fields require circular corners.',
  );
}
