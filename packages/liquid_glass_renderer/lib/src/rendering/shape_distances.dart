import 'dart:math' as math;
import 'dart:typed_data';

import 'package:liquid_glass_renderer/src/painting/liquid_glass_field.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';
import 'package:liquid_glass_renderer/src/rendering/shape_set.dart';
import 'package:meta/meta.dart';

/// The shapes of a [ShapeSet] as `gpu/sdf.glsl` measures them, for glass that
/// draws from no geometry atlas: the signed distance to one shape, and the
/// smooth union of a blend group.
///
/// `shape_distances_test.dart` holds it to the shader's law.
///
/// A sample is left in the fields: thousands are taken in a frame, and none
/// allocates.
@internal
final class ShapeDistances {
  /// The shapes of [set].
  ShapeDistances(ShapeSet set)
    : _rows = [for (var i = 0; i < set.count; i++) _Row(set, i)];

  final List<_Row> _rows;

  /// The distance of the last sample, negative inside.
  double distance = 0;

  /// The distance's gradient with corners rounded as the glass turns its
  /// light at them (`SceneSample.opticalNormal`).
  double opticalX = 0;

  /// See [opticalX].
  double opticalY = 0;

  double _nx = 0;
  double _ny = 0;
  double _slope = 0;

  /// The distance from ([x], [y]) to shape [shape].
  double distanceTo(int shape, double x, double y) {
    final row = _rows[shape];
    final dx = x - row.centerX;
    final dy = y - row.centerY;
    final lx = row.xx * dx + row.xy * dy;
    final ly = row.yx * dx + row.yy * dy;
    if (row.field != null) {
      _samplePath(row, lx, ly);
      return distance;
    }
    return _localDistance(row, lx, ly) * row.scale;
  }

  /// Samples the smooth union by [blend] of [members], shapes of one blend
  /// group in paint order, at ([x], [y]).
  ///
  /// With [shares], leaves in it from [sharesAt] how much of the glass there
  /// is each member's, as `smoothUnionSample` mixes their looks.
  void sampleUnion(
    List<int> members,
    double x,
    double y,
    double blend, {
    Float64List? shares,
    int sharesAt = 0,
  }) {
    _sample(_rows[members.first], x, y);
    shares?[sharesAt] = 1;
    for (var m = 1; m < members.length; m++) {
      final row = _rows[members[m]];
      shares?[sharesAt + m] = 0;
      if (row.liesPast(x, y, distance + blend)) continue;
      final ad = distance;
      final anx = _nx;
      final any = _ny;
      final aox = opticalX;
      final aoy = opticalY;
      final aSlope = _slope;
      _sample(row, x, y);
      final bd = distance;
      if (blend <= 0) {
        if (ad <= bd) {
          distance = ad;
          _nx = anx;
          _ny = any;
          opticalX = aox;
          opticalY = aoy;
          _slope = aSlope;
        } else if (shares != null) {
          shares.fillRange(sharesAt, sharesAt + m, 0);
          shares[sharesAt + m] = 1;
        }
        continue;
      }
      final cosine = (anx * _nx + any * _ny) / math.max(aSlope * _slope, 1e-8);
      final angular = blend * _clamp01(0.5 * (1 - cosine));
      final e = math.max(angular - (ad - bd).abs(), 0);
      distance =
          math.min(ad, bd) - e * e * smoothUnionDepth / math.max(angular, 1e-4);
      final w = _clamp01(0.5 + (bd - ad) / (2 * math.max(angular, 1e-4)));
      _nx += (anx - _nx) * w;
      _ny += (any - _ny) * w;
      opticalX += (aox - opticalX) * w;
      opticalY += (aoy - opticalY) * w;
      _slope += (aSlope - _slope) * w;
      if (shares == null) continue;
      final kept = _clamp01(0.5 + (bd - ad) / (2 * blend));
      for (var n = 0; n < m; n++) {
        shares[sharesAt + n] *= kept;
      }
      shares[sharesAt + m] = 1 - kept;
    }
  }

  // getShapeSampleFromArray.
  void _sample(_Row row, double x, double y) {
    final dx = x - row.centerX;
    final dy = y - row.centerY;
    final lx = row.xx * dx + row.xy * dy;
    var ly = row.yx * dx + row.yy * dy;
    if (row.field != null) {
      _samplePath(row, lx, ly);
      return;
    }
    distance = _localDistance(row, lx, ly) * row.scale;
    var halfHeight = row.halfHeight;
    var radius = row.radius;
    if (row.type == RawShapeType.squirclePair) {
      ly -= 0.5 * (row.above - row.below);
      final other = ly > 0 ? row.above + ly : row.below - ly;
      if (other * row.scale <= -distance + 1e-4) {
        _turn(row, 0, ly > 0 ? -1 : 1);
        _nx = opticalX;
        _ny = opticalY;
        _slope = math.sqrt(_nx * _nx + _ny * _ny);
        return;
      }
      halfHeight = ly > 0 ? row.below : row.above;
      radius = ly > 0 ? row.bottomRadius : row.radius;
    }
    if (row.type == RawShapeType.ellipse) {
      final gx = (lx + 1e-4) / math.max(row.halfWidth * row.halfWidth, 1e-4);
      final gy = (ly + 1e-4) / math.max(halfHeight * halfHeight, 1e-4);
      final length = math.max(math.sqrt(gx * gx + gy * gy), 1e-30);
      _turn(row, gx / length, gy / length);
      _nx = opticalX;
      _ny = opticalY;
    } else {
      _corner(row, lx, ly, halfHeight, radius);
      _nx = opticalX;
      _ny = opticalY;
      _corner(row, lx, ly, halfHeight, radius * opticalCornerRadiusScale);
    }
    _slope = math.sqrt(_nx * _nx + _ny * _ny);
  }

  // The gradient of a rounded box, left in the optical one.
  void _corner(
    _Row row,
    double x,
    double y,
    double halfHeight,
    double radius,
  ) {
    final reach = math.min(radius, math.min(row.halfWidth, halfHeight));
    final qx = x.abs() - row.halfWidth + reach;
    final qy = y.abs() - halfHeight + reach;
    final sx = x < 0 ? -1.0 : 1.0;
    final sy = y < 0 ? -1.0 : 1.0;
    if (qx > 0 && qy > 0) {
      final length = math.sqrt(qx * qx + qy * qy);
      _turn(row, sx * qx / length, sy * qy / length);
    } else if (qx > qy) {
      _turn(row, sx, 0);
    } else {
      _turn(row, 0, sy);
    }
  }

  // A gradient of the shape's own axes in the set's, left in the optical one.
  void _turn(_Row row, double gx, double gy) {
    opticalX = (row.xx * gx + row.yx * gy) * row.scale;
    opticalY = (row.xy * gx + row.yy * gy) * row.scale;
  }

  // getPathSample.
  void _samplePath(_Row row, double lx, double ly) {
    final field = row.field!;
    final column = lx * row.nodesPerUnit + row.centerColumn;
    final line = ly * row.nodesPerUnit + row.centerRow;
    final inColumn = column.clamp(0.0, field.columns - 1.0);
    final inLine = line.clamp(0.0, field.rows - 1.0);
    var (away, gx, gy, _) = field.atNode(inColumn, inLine);
    away *= row.unitsPerPixel;
    final pastX = (column - inColumn) / row.nodesPerUnit;
    final pastY = (line - inLine) / row.nodesPerUnit;
    if (pastX != 0 || pastY != 0) {
      final toEdge = away / math.max(math.sqrt(gx * gx + gy * gy), 1e-4);
      final fromX = pastX + gx * toEdge;
      final fromY = pastY + gy * toEdge;
      away = math.sqrt(fromX * fromX + fromY * fromY);
      gx = fromX / math.max(away, 1e-4);
      gy = fromY / math.max(away, 1e-4);
    }
    distance = away * row.scale;
    _turn(row, gx, gy);
    _nx = opticalX;
    _ny = opticalY;
    _slope =
        math.sqrt(_nx * _nx + _ny * _ny) /
        math.max(math.sqrt(gx * gx + gy * gy), 1e-4);
  }

  // getShapeDistance, before the shape's scale.
  static double _localDistance(_Row row, double x, double y) {
    switch (row.type) {
      case RawShapeType.ellipse:
        return _ellipse(x, y, row.halfWidth, row.halfHeight);
      case RawShapeType.roundedRectangle:
        return _roundedBox(x, y, row.halfWidth, row.halfHeight, row.radius);
      case RawShapeType.squirclePair:
        final fromSplit = y - 0.5 * (row.above - row.below);
        return fromSplit > 0
            ? math.max(
                _squircle(
                  x,
                  fromSplit,
                  row.halfWidth,
                  row.below,
                  row.bottomRadius,
                  row.lower,
                ),
                -(row.above + fromSplit),
              )
            : math.max(
                _squircle(
                  x,
                  fromSplit,
                  row.halfWidth,
                  row.above,
                  row.radius,
                  row.upper,
                ),
                -(row.below - fromSplit),
              );
      case RawShapeType.squircle:
      case RawShapeType.path:
        return _squircle(
          x,
          y,
          row.halfWidth,
          row.halfHeight,
          row.radius,
          row.upper,
        );
    }
  }

  static double _roundedBox(
    double x,
    double y,
    double halfWidth,
    double halfHeight,
    double radius,
  ) {
    final r = math.min(radius, math.min(halfWidth, halfHeight));
    final qx = x.abs() - halfWidth + r;
    final qy = y.abs() - halfHeight + r;
    if (qx > 0 && qy > 0) return math.sqrt(qx * qx + qy * qy) - r;
    return math.max(qx, qy) - r;
  }

  static double _ellipse(double x, double y, double width, double height) {
    final rx = math.max(width, 1e-4);
    final ry = math.max(height, 1e-4);
    if (rx == ry) return math.sqrt(x * x + y * y) - rx;
    final px = x.abs();
    final py = y.abs();
    final fx = (rx * rx - ry * ry) / rx;
    final fy = (ry * ry - rx * rx) / ry;
    var tx = math.sqrt1_2;
    var ty = math.sqrt1_2;
    for (var i = 0; i < 4; i++) {
      final cx = fx * tx * tx * tx;
      final cy = fy * ty * ty * ty;
      final toX = px - cx;
      final toY = py - cy;
      final edgeX = rx * tx - cx;
      final edgeY = ry * ty - cy;
      final reach =
          math.sqrt(edgeX * edgeX + edgeY * edgeY) /
          math.max(math.sqrt(toX * toX + toY * toY), 1e-6);
      tx = _clamp01((cx + toX * reach) / rx);
      ty = _clamp01((cy + toY * reach) / ry);
      final length = math.max(math.sqrt(tx * tx + ty * ty), 1e-6);
      tx /= length;
      ty /= length;
    }
    final dx = px - rx * tx;
    final dy = py - ry * ty;
    final away = math.sqrt(dx * dx + dy * dy);
    final ux = px / rx;
    final uy = py / ry;
    return ux * ux + uy * uy > 1 ? away : -away;
  }

  static double _squircle(
    double x,
    double y,
    double halfWidth,
    double halfHeight,
    double radius,
    _Squircle curve,
  ) {
    if (radius <= 1e-4) {
      return math.max(x.abs() - halfWidth, y.abs() - halfHeight);
    }
    final foldedX = x.abs();
    final foldedY = y.abs();
    final shift = curve.top.axis - curve.right.axis;
    final inTop = foldedY + shift > foldedX;
    final octant = inTop ? curve.top : curve.right;
    final along = inTop ? foldedX : foldedY;
    final up = inTop ? foldedY + shift : foldedX - shift;
    final axis = octant.axis;
    final rx = along - octant.centerX;
    final ry = up - octant.centerY;
    final length = math.sqrt(rx * rx + ry * ry);
    if ((rx + ry) * math.sqrt1_2 > length * octant.cosSpan) {
      return length - octant.radius;
    }
    final degree = octant.degree;
    if (degree < 2) return math.max(along.abs() - axis, up.abs() - axis);
    if (degree == 2) return math.sqrt(along * along + up * up) - axis;
    final side = along / math.max(axis, 1e-4);
    final sideN = side <= 0 ? 0.0 : math.exp(degree * math.log(side));
    final slope = sideN / math.max(side, 1e-3);
    if (slope < 0.02) {
      return (up - axis + axis * sideN / degree) * (1 - 0.5 * slope * slope);
    }
    return _superellipse(
          along / math.max(axis, 1e-4),
          up / math.max(axis, 1e-4),
          octant.curve,
        ) *
        axis;
  }

  static double _superellipse(double x, double y, Float64List curve) {
    var px = x.abs();
    var py = y.abs();
    if (py > px) (px, py) = (py, px);
    var from = 0;
    var to = _Octant.turns;
    for (var i = 0; i < 6; i++) {
      final at = (from + to) >> 1;
      final c = curve[at * 4];
      final s = curve[at * 4 + 1];
      final cn = curve[at * 4 + 2];
      final sn = curve[at * 4 + 3];
      if ((px - cn) * cn * s * s - (py - sn) * sn * c * c < 0) {
        from = at;
      } else {
        to = at;
      }
    }
    final ax = curve[from * 4 + 2];
    final ay = curve[from * 4 + 3];
    final bx = curve[to * 4 + 2] - ax;
    final by = curve[to * 4 + 3] - ay;
    final qx = px - ax;
    final qy = py - ay;
    final h = _clamp01(
      (qx * bx + qy * by) / math.max(bx * bx + by * by, 1e-6),
    );
    final gx = qx - bx * h;
    final gy = qy - by * h;
    final away = math.sqrt(gx * gx + gy * gy);
    return qx * by - qy * bx < 0 ? -away : away;
  }

  @pragma('vm:prefer-inline')
  static double _clamp01(double value) => value < 0
      ? 0
      : value > 1
      ? 1
      : value;
}

// A shape of a set, its row unpacked once.
final class _Row {
  _Row(ShapeSet set, int index)
    : type = RawShapeType.values.firstWhere(
        (type) => type.shaderIndex == set.at(index, ShapeLane.type),
      ),
      halfWidth = set.at(index, ShapeLane.width) / 2,
      halfHeight = set.at(index, ShapeLane.height) / 2,
      radius = set.at(index, ShapeLane.radius),
      xx = set.at(index, ShapeLane.inverseXX),
      xy = set.at(index, ShapeLane.inverseXY),
      yx = set.at(index, ShapeLane.inverseYX),
      yy = set.at(index, ShapeLane.inverseYY),
      centerX = set.at(index, ShapeLane.centerX),
      centerY = set.at(index, ShapeLane.centerY),
      scale = set.at(index, ShapeLane.distanceScale),
      left = set.boxes[index * 4],
      top = set.boxes[index * 4 + 1],
      right = set.boxes[index * 4 + 2],
      bottom = set.boxes[index * 4 + 3],
      field = set.fields[index],
      nodesPerUnit = set.pathAt(index, PathLane.nodesPerUnit),
      centerColumn = set.pathAt(index, PathLane.centerColumn),
      centerRow = set.pathAt(index, PathLane.centerRow),
      unitsPerPixel = set.pathAt(index, PathLane.unitsPerPixel),
      bottomRadius = set.pairBottomRadiusAt(index),
      above = set.squircleAt(index, SquircleLane.rightAxis),
      below = set.squircleAt(index, SquircleLane.rightAxis, lower: true),
      upper = _Squircle(set, index),
      lower = _Squircle(set, index, lower: true);

  final RawShapeType type;
  final double halfWidth;
  final double halfHeight;
  final double radius;
  final double xx;
  final double xy;
  final double yx;
  final double yy;
  final double centerX;
  final double centerY;
  final double scale;

  final double left;
  final double top;
  final double right;
  final double bottom;

  final LiquidGlassField? field;
  final double nodesPerUnit;
  final double centerColumn;
  final double centerRow;
  final double unitsPerPixel;

  final double bottomRadius;
  final double above;
  final double below;
  final _Squircle upper;
  final _Squircle lower;

  // cannotAffectGroup.
  bool liesPast(double x, double y, double reach) {
    final outX = math.max(math.max(left - x, x - right), 0);
    final outY = math.max(math.max(top - y, y - bottom), 0);
    final squared = outX * outX + outY * outY;
    return reach <= 0 ? squared > 0 : squared >= reach * reach;
  }
}

final class _Squircle {
  _Squircle(ShapeSet set, int index, {bool lower = false})
    : top = _Octant(
        // The bottom row of a pair holds its radius there.
        axis: lower
            ? set.at(index, ShapeLane.width) / 2
            : set.squircleAt(index, SquircleLane.topAxis),
        degree: set.squircleAt(index, SquircleLane.topDegree, lower: lower),
        span: set.squircleAt(index, SquircleLane.topSpan, lower: lower),
        centerX: set.squircleAt(index, SquircleLane.topCenterX, lower: lower),
        centerY: set.squircleAt(index, SquircleLane.topCenterY, lower: lower),
        radius: set.squircleAt(index, SquircleLane.topRadius, lower: lower),
      ),
      right = _Octant(
        axis: set.squircleAt(index, SquircleLane.rightAxis, lower: lower),
        degree: set.squircleAt(index, SquircleLane.rightDegree, lower: lower),
        span: set.squircleAt(index, SquircleLane.rightSpan, lower: lower),
        centerX: set.squircleAt(index, SquircleLane.rightCenterX, lower: lower),
        centerY: set.squircleAt(index, SquircleLane.rightCenterY, lower: lower),
        radius: set.squircleAt(index, SquircleLane.rightRadius, lower: lower),
      );

  final _Octant top;
  final _Octant right;
}

final class _Octant {
  _Octant({
    required this.axis,
    required this.degree,
    required double span,
    required this.centerX,
    required this.centerY,
    required this.radius,
  }) : cosSpan = 1 - span;

  final double axis;
  final double degree;
  final double cosSpan;
  final double centerX;
  final double centerY;
  final double radius;

  /// The turns an eighth of the curve is told apart by: six halvings.
  static const int turns = 64;

  /// The curve at each of its [turns]: the cosine and the sine, then its point
  /// there. The shader raises them anew at every pixel, which takes most of
  /// the time a sample has here.
  late final Float64List curve = _curve();

  Float64List _curve() {
    final curve = Float64List((turns + 1) * 4);
    final power = 2 / degree;
    for (var turn = 0; turn <= turns; turn++) {
      final angle = math.pi / 4 * turn / turns;
      final cosine = math.cos(angle);
      final sine = math.sin(angle);
      curve[turn * 4] = cosine;
      curve[turn * 4 + 1] = sine;
      curve[turn * 4 + 2] = math.pow(cosine, power).toDouble();
      curve[turn * 4 + 3] = math.pow(sine, power).toDouble();
    }
    return curve;
  }
}
