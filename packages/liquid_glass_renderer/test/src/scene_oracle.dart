import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_field.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_shape.dart'
    show PathShapeBody;
import 'package:liquid_glass_renderer/src/painting/rounded_superellipse_parameters.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';
import 'package:liquid_glass_renderer/src/painting/shape_row.dart';
import 'package:liquid_glass_renderer/src/painting/squircle_corners.dart';
import 'package:liquid_glass_renderer/src/rendering/shape_set.dart';

import 'path_outlines.dart';

/// A shape as a test places it: a box of [width] x [height] in its own
/// units with corners of [radius] ([bottomRadius] at the bottom of a pair),
/// mapped into buffer pixels by [basis] `(xx, xy, yx, yy)` around
/// ([centerX], [centerY]). A path is the outline [field] measured in the box,
/// and a squircle with left corners unlike its right ones has [corners]. A clip
/// leaves of it what lies in [cut], in buffer pixels.
final class OracleShape {
  OracleShape({
    required this.type,
    required this.width,
    required this.height,
    required this.centerX,
    required this.centerY,
    this.radius = 0,
    this.bottomRadius = 0,
    this.basis = (1, 0, 0, 1),
    this.blend = 0,
    this.startsGroup = true,
    this.field,
    this.corners,
    this.cut,
  }) : assert(
         (type == RawShapeType.path) == (field != null) &&
             (type == RawShapeType.squircleCorners) == (corners != null),
         'A path is drawn from its field, a lopsided squircle from its '
         'corners, and nothing else is.',
       );

  /// A path whose outline in the box [pathOf] gives.
  OracleShape.path(
    Path Function(Size size) pathOf, {
    required double width,
    required double height,
    required double centerX,
    required double centerY,
    (double, double, double, double) basis = (1, 0, 0, 1),
    double blend = 0,
    bool startsGroup = true,
  }) : this(
         type: RawShapeType.path,
         width: width,
         height: height,
         centerX: centerX,
         centerY: centerY,
         basis: basis,
         blend: blend,
         startsGroup: startsGroup,
         field: _fieldOf(pathOf, Size(width, height)),
       );

  static final Map<(Object, Size), LiquidGlassField> _fields = {};

  static LiquidGlassField _fieldOf(
    Path Function(Size size) pathOf,
    Size size,
  ) => _fields[(pathOf, size)] ??= measuredField(
    pathOf(size),
    step: PathShapeBody.stepIn(size) * 2,
  )!;

  final LiquidGlassField? field;

  final BorderRadius? corners;

  late final SquircleCorners? _quadrants = switch (corners) {
    final corners? => SquircleCorners.of(corners, Size(width, height)),
    null => null,
  };

  final RRect? cut;

  final RawShapeType type;
  final double width;
  final double height;
  final double radius;
  final double bottomRadius;
  final double centerX;
  final double centerY;
  final (double, double, double, double) basis;
  final double blend;
  final bool startsGroup;

  late final (double, double, double, double) inverse = () {
    final (a, b, c, d) = basis;
    final determinant = a * d - b * c;
    return (
      d / determinant,
      -b / determinant,
      -c / determinant,
      a / determinant,
    );
  }();

  late final double distanceScale = leastSingularValue(
    basis.$1,
    basis.$2,
    basis.$3,
    basis.$4,
  );

  late final SquirclePairParameters _pair = roundedSuperellipsePairParameters(
    Size(width, height),
    radius,
    bottomRadius,
  );

  late final List<double> _upper = type == RawShapeType.squirclePair
      ? _pair.top.floats
      : type == RawShapeType.path
      ? ShapeRow.pathFloatsOf(field!, Size(width, height), unitsPerPixel: 1)
      : type == RawShapeType.squircleCorners
      ? ShapeRow.cornersFloatsOf(Size(width, height), unitsPerPixel: 1)
      : roundedSuperellipseParameters(Size(width, height), radius).floats;

  late final List<double> _lower = type == RawShapeType.squirclePair
      ? _pair.geometryBottomFloats
      : List.filled(ShapeRow.squircleFloats, 0);

  List<double> get row => ShapeRow.floatsOf(
    type: type,
    width: width,
    height: height,
    radius: radius,
    center: Offset(centerX, centerY),
    inverse: inverse,
    distanceScale: distanceScale,
    blend: blend,
    startsGroup: startsGroup,
  );

  /// The box around it in the buffer, as `_matteHalfExtents` gives it.
  late final List<double> box = () {
    final (a, b, c, d) = basis;
    final hw = width / 2;
    final hh = height / 2;
    double extent(double x, double y) => switch (type) {
      RawShapeType.ellipse => sqrt(pow(x * hw, 2) + pow(y * hh, 2)),
      RawShapeType.roundedRectangle => () {
        final r = min(radius, min(hw, hh));
        return x.abs() * (hw - r) +
            y.abs() * (hh - r) +
            r * sqrt(x * x + y * y);
      }(),
      _ => x.abs() * hw + y.abs() * hh,
    };
    if (field case final field?) {
      final bounds = field.edge.getBounds();
      final corners = [
        for (final x in [bounds.left - hw, bounds.right - hw])
          for (final y in [bounds.top - hh, bounds.bottom - hh])
            (centerX + a * x + b * y, centerY + c * x + d * y),
      ];
      final xs = corners.map((corner) => corner.$1);
      final ys = corners.map((corner) => corner.$2);
      return [xs.reduce(min), ys.reduce(min), xs.reduce(max), ys.reduce(max)];
    }
    final ex = extent(a, b);
    final ey = extent(c, d);
    return [centerX - ex, centerY - ey, centerX + ex, centerY + ey];
  }();

  /// This shape [by] buffer pixels from here, its cut [cutBy].
  OracleShape movedBy(Offset by, {Offset cutBy = Offset.zero}) =>
      _placed(by, cut?.shift(cutBy));

  /// This shape cut to [box].
  OracleShape cutTo(RRect box) => _placed(Offset.zero, box);

  OracleShape _placed(Offset by, RRect? cut) => OracleShape(
    type: type,
    width: width,
    height: height,
    radius: radius,
    bottomRadius: bottomRadius,
    centerX: centerX + by.dx,
    centerY: centerY + by.dy,
    basis: basis,
    blend: blend,
    startsGroup: startsGroup,
    field: field,
    corners: corners,
    cut: cut,
  );

  @override
  String toString() =>
      '${type.name} $width x $height r${corners ?? '$radius/$bottomRadius'} at '
      '($centerX, $centerY) $basis blend $blend${startsGroup ? ' starts' : ''}'
      '${cut == null ? '' : ' cut to $cut'}';
}

/// [shapes] as the renderer encodes them.
ShapeSet encodeOracle(List<OracleShape> shapes) => ShapeSet.rows(
  shapes: [for (final shape in shapes) ...shape.row],
  boxes: [for (final shape in shapes) ...shape.box],
  superellipses: [for (final shape in shapes) ...shape._upper],
  superellipsesLower: [for (final shape in shapes) ...shape._lower],
  fields: [for (final shape in shapes) shape.field],
  corners: [for (final shape in shapes) shape._quadrants],
  cuts: [for (final shape in shapes) shape.cut],
);

/// What the geometry of a scene is at a point: sdf.glsl's SceneSample.
typedef OracleSample = ({
  double distance,
  double nx,
  double ny,
  double ox,
  double oy,
  double slope,
});

const OracleSample _nothing = (
  distance: 1e9,
  nx: 0,
  ny: 0,
  ox: 0,
  oy: 0,
  slope: 0,
);

/// sdf.glsl's scene of [shapes] at buffer point ([x], [y]) in double
/// precision, with every shape evaluated: nothing is left out because a box
/// or a tile's list says that it changes nothing. [members] restricts it to
/// some shapes, each with whether it starts its group.
OracleSample sceneAt(
  List<OracleShape> shapes,
  double x,
  double y, {
  List<(int, bool)>? members,
}) {
  final chain =
      members ??
      [for (var i = 0; i < shapes.length; i++) (i, shapes[i].startsGroup)];
  var result = _nothing;
  var group = _nothing;
  for (final (i, starts) in chain) {
    final sample = shapeAt(shapes[i], x, y);
    if (starts) {
      result = group.distance < result.distance ? group : result;
      group = sample;
    } else {
      group = _union(group, sample, shapes[i].blend);
    }
  }
  return group.distance < result.distance ? group : result;
}

OracleSample _union(OracleSample a, OracleSample b, double k) {
  if (k <= 0) return a.distance <= b.distance ? a : b;
  final cosine = (a.nx * b.nx + a.ny * b.ny) / max(a.slope * b.slope, 1e-8);
  final blend = k * (0.5 * (1 - cosine)).clamp(0.0, 1.0);
  final e = max(blend - (a.distance - b.distance).abs(), 0);
  final distance =
      min(a.distance, b.distance) - e * e * smoothUnionDepth / max(blend, 1e-4);
  final w = (0.5 + (b.distance - a.distance) / (2 * max(blend, 1e-4))).clamp(
    0.0,
    1.0,
  );
  double mix(double b, double a) => b + (a - b) * w;
  return (
    distance: distance,
    nx: mix(b.nx, a.nx),
    ny: mix(b.ny, a.ny),
    ox: mix(b.ox, a.ox),
    oy: mix(b.oy, a.oy),
    slope: mix(b.slope, a.slope),
  );
}

/// One shape's sample: getShapeSampleFromArray.
OracleSample shapeAt(OracleShape shape, double x, double y) {
  final whole = _wholeAt(shape, x, y);
  if (shape.cut?.contains(Offset(x, y)) ?? true) return whole;
  final (distance: _, :nx, :ny, :ox, :oy, :slope) = whole;
  return (distance: 1e9, nx: nx, ny: ny, ox: ox, oy: oy, slope: slope);
}

OracleSample _wholeAt(OracleShape shape, double x, double y) {
  if (shape.field != null) return _pathAt(shape, x, y);
  if (shape._quadrants != null) return _cornersAt(shape, x, y);
  final (xx, xy, yx, yy) = shape.inverse;
  final dx = x - shape.centerX;
  final dy = y - shape.centerY;
  final lx = xx * dx + xy * dy;
  var ly = yx * dx + yy * dy;
  final scale = shape.distanceScale;
  var height = shape.height;
  var radius = shape.radius;
  var type = shape.type;
  var data = shape._upper;
  var axisX = data[8];
  double? other;
  var otherDown = 0.0;
  if (type == RawShapeType.squirclePair) {
    final above = shape._upper[9];
    final below = shape._lower[9];
    axisX = shape.width / 2;
    ly -= 0.5 * (above - below);
    type = RawShapeType.squircle;
    if (ly > 0) {
      height = 2 * below;
      radius = shape._lower[8];
      data = shape._lower;
      other = above + ly;
      otherDown = -1;
    } else {
      height = 2 * above;
      other = below - ly;
      otherDown = 1;
    }
  }
  var local = switch (type) {
    RawShapeType.ellipse => _ellipse(lx, ly, shape.width / 2, height / 2),
    RawShapeType.roundedRectangle => _roundedBox(
      lx,
      ly,
      shape.width / 2,
      height / 2,
      radius,
    ),
    _ => _squircle(lx, ly, shape.width / 2, height / 2, radius, data, axisX),
  };
  if (other != null) local = max(local, -other);
  final distance = local * scale;
  final (ex, ey, ox, oy) = _gradients(
    type,
    lx,
    ly,
    shape.width / 2,
    height / 2,
    radius,
  );
  (double, double) toScene(double gx, double gy) =>
      ((xx * gx + yx * gy) * scale, (xy * gx + yy * gy) * scale);
  if (other != null && other * scale <= -distance + 1e-4) {
    final (nx, ny) = toScene(0, otherDown);
    return (
      distance: distance,
      nx: nx,
      ny: ny,
      ox: nx,
      oy: ny,
      slope: sqrt(nx * nx + ny * ny),
    );
  }
  final (nx, ny) = toScene(ex, ey);
  final (sx, sy) = toScene(ox, oy);
  return (
    distance: distance,
    nx: nx,
    ny: ny,
    ox: sx,
    oy: sy,
    slope: sqrt(nx * nx + ny * ny),
  );
}

/// getCornersSample.
OracleSample _cornersAt(OracleShape shape, double x, double y) {
  final (xx, xy, yx, yy) = shape.inverse;
  final dx = x - shape.centerX;
  final dy = y - shape.centerY;
  final lx = xx * dx + xy * dy;
  final ly = yx * dx + yy * dy;
  final pastX = lx.abs() - shape.width / 2;
  final pastY = ly.abs() - shape.height / 2;
  final sideX = lx < 0 ? -1.0 : 1.0;
  final sideY = ly < 0 ? -1.0 : 1.0;
  var distance = max(pastX, pastY);
  var faces = pastX > pastY
      ? (sideX, 0.0, sideX, 0.0)
      : (0.0, sideY, 0.0, sideY);
  for (final quadrant in shape._quadrants!.quadrants) {
    if (quadrant.isEmpty) continue;
    final px = lx - quadrant.center.dx;
    final py = ly - quadrant.center.dy;
    if (px * quadrant.wayX < 0 || py * quadrant.wayY < 0) continue;
    final Size(width: hw, height: hh) = quadrant.reach;
    final data = quadrant.squircle.floats;
    final own = _squircle(px, py, hw, hh, quadrant.radius, data, data[8]);
    if (own < distance - 1e-4) continue;
    distance = own;
    faces = _gradients(
      RawShapeType.squircle,
      px,
      py,
      hw,
      hh,
      quadrant.radius,
    );
  }
  final scale = shape.distanceScale;
  final (ex, ey, ox, oy) = faces;
  final nx = (xx * ex + yx * ey) * scale;
  final ny = (xy * ex + yy * ey) * scale;
  return (
    distance: distance * scale,
    nx: nx,
    ny: ny,
    ox: (xx * ox + yx * oy) * scale,
    oy: (xy * ox + yy * oy) * scale,
    slope: sqrt(nx * nx + ny * ny),
  );
}

/// getPathSample.
OracleSample _pathAt(OracleShape shape, double x, double y) {
  final (xx, xy, yx, yy) = shape.inverse;
  final field = shape.field!;
  final LiquidGlassField(:origin, :step, :columns, :rows) = field;
  final dx = x - shape.centerX;
  final dy = y - shape.centerY;
  final column = (xx * dx + xy * dy + shape.width / 2 - origin.dx) / step;
  final row = (yx * dx + yy * dy + shape.height / 2 - origin.dy) / step;
  final inColumn = column.clamp(0.0, columns - 1.0);
  final inRow = row.clamp(0.0, rows - 1.0);
  var (distance, gx, gy, _) = field.atNode(inColumn, inRow);
  final pastX = (column - inColumn) * step;
  final pastY = (row - inRow) * step;
  if (pastX != 0 || pastY != 0) {
    final length = sqrt(gx * gx + gy * gy);
    final fromX = pastX + gx / length * distance;
    final fromY = pastY + gy / length * distance;
    distance = sqrt(fromX * fromX + fromY * fromY);
    gx = fromX / distance;
    gy = fromY / distance;
  }
  final scale = shape.distanceScale;
  final nx = (xx * gx + yx * gy) * scale;
  final ny = (xy * gx + yy * gy) * scale;
  return (
    distance: distance * scale,
    nx: nx,
    ny: ny,
    ox: nx,
    oy: ny,
    slope: sqrt(nx * nx + ny * ny) / max(sqrt(gx * gx + gy * gy), 1e-4),
  );
}

(double, double, double, double) _gradients(
  RawShapeType type,
  double x,
  double y,
  double hw,
  double hh,
  double radius,
) {
  (double, double) unit(double x, double y) {
    final length = sqrt(x * x + y * y);
    return length == 0 ? (0, 0) : (x / length, y / length);
  }

  if (type == RawShapeType.ellipse) {
    final (gx, gy) = unit(
      (x + 1e-4) / max(hw * hw, 1e-4),
      (y + 1e-4) / max(hh * hh, 1e-4),
    );
    return (gx, gy, gx, gy);
  }
  final sx = x < 0 ? -1.0 : 1.0;
  final sy = y < 0 ? -1.0 : 1.0;
  (double, double) corner(double r) {
    final reach = min(r, min(hw, hh));
    final qx = x.abs() - hw + reach;
    final qy = y.abs() - hh + reach;
    if (qx > 0 && qy > 0) {
      final (ux, uy) = unit(qx, qy);
      return (sx * ux, sy * uy);
    }
    return qx > qy ? (sx, 0) : (0, sy);
  }

  final (ex, ey) = corner(radius);
  final (ox, oy) = corner(radius * opticalCornerRadiusScale);
  return (ex, ey, ox, oy);
}

double _roundedBox(double x, double y, double hw, double hh, double radius) {
  final r = min(radius, min(hw, hh));
  final qx = x.abs() - hw + r;
  final qy = y.abs() - hh + r;
  return min(max(qx, qy), 0) +
      sqrt(pow(max(qx, 0), 2) + pow(max(qy, 0), 2)) -
      r;
}

double _ellipse(double x, double y, double hw, double hh) {
  final rx = max(hw, 1e-4);
  final ry = max(hh, 1e-4);
  if (rx == ry) return sqrt(x * x + y * y) - rx;
  final px = x.abs();
  final py = y.abs();
  final fx = (rx * rx - ry * ry) / rx;
  final fy = (ry * ry - rx * rx) / ry;
  var tx = sqrt1_2;
  var ty = sqrt1_2;
  for (var i = 0; i < 4; i++) {
    final cx = fx * tx * tx * tx;
    final cy = fy * ty * ty * ty;
    final reach =
        sqrt(pow(rx * tx - cx, 2) + pow(ry * ty - cy, 2)) /
        max(sqrt(pow(px - cx, 2) + pow(py - cy, 2)), 1e-6);
    tx = ((cx + (px - cx) * reach) / rx).clamp(0.0, 1.0);
    ty = ((cy + (py - cy) * reach) / ry).clamp(0.0, 1.0);
    final length = max(sqrt(tx * tx + ty * ty), 1e-6);
    tx /= length;
    ty /= length;
  }
  final distance = sqrt(pow(px - rx * tx, 2) + pow(py - ry * ty, 2));
  return pow(px / rx, 2) + pow(py / ry, 2) > 1 ? distance : -distance;
}

double _squircle(
  double x,
  double y,
  double hw,
  double hh,
  double radius,
  List<double> data,
  double topAxis,
) {
  if (radius <= 1e-4) return max(x.abs() - hw, y.abs() - hh);
  final fx = x.abs();
  final fy = y.abs();
  final c = topAxis - data[9];
  final top = fy + c > fx;
  final ox = top ? fx : fy;
  final oy = top ? fy + c : fx - c;
  final degree = top ? data[0] : data[1];
  final axis = top ? topAxis : data[9];
  final cosSpan = 1 - (top ? data[2] : data[3]);
  final centerX = top ? data[4] : data[6];
  final centerY = top ? data[5] : data[7];
  final circle = top ? data[10] : data[11];
  final rx = ox - centerX;
  final ry = oy - centerY;
  final length = sqrt(rx * rx + ry * ry);
  if ((rx + ry) * sqrt1_2 > length * cosSpan) return length - circle;
  if (degree < 2) return max(ox.abs() - axis, oy.abs() - axis);
  if (degree == 2) return sqrt(ox * ox + oy * oy) - axis;
  final side = ox / max(axis, 1e-4);
  final sideN = pow(side, degree).toDouble();
  final slope = sideN / max(side, 1e-3);
  if (slope < 0.02) {
    return (oy - axis + axis * sideN / degree) * (1 - 0.5 * slope * slope);
  }
  return _superellipse(ox / max(axis, 1e-4), oy / max(axis, 1e-4), degree) *
      axis;
}

double _superellipse(double x, double y, double degree) {
  var px = x.abs();
  var py = y.abs();
  if (py > px) (px, py) = (py, px);
  final n = 2 / degree;
  var xa = 0.0;
  var xb = pi / 4;
  for (var i = 0; i < 6; i++) {
    final at = 0.5 * (xa + xb);
    final c = cos(at);
    final s = sin(at);
    final cn = pow(c, n);
    final sn = pow(s, n);
    if ((px - cn) * cn * s * s - (py - sn) * sn * c * c < 0) {
      xa = at;
    } else {
      xb = at;
    }
  }
  final qax = pow(cos(xa), n).toDouble();
  final qay = pow(sin(xa), n).toDouble();
  final bax = pow(cos(xb), n) - qax;
  final bay = pow(sin(xb), n) - qay;
  final pax = px - qax;
  final pay = py - qay;
  final h = ((pax * bax + pay * bay) / max(bax * bax + bay * bay, 1e-6)).clamp(
    0.0,
    1.0,
  );
  final gx = pax - bax * h;
  final gy = pay - bay * h;
  return sqrt(gx * gx + gy * gy) * (pax * bay - pay * bax).sign;
}

/// A scene of [count] shapes over a [width] x [height] buffer, over every
/// kind of shape, size, corner and placement the renderer encodes: blend
/// groups, shapes smaller than a texel and larger than the buffer, sharp
/// and capsule corners, scales, turns, mirrors and skews. With [paths], every
/// other shape or so is a path instead, and with [corners] a squircle with four
/// corners of its own.
List<OracleShape> randomOracleScene(
  Random random, {
  required int count,
  required double width,
  required double height,
  double largest = 240,
  bool paths = false,
  bool corners = false,
}) {
  double between(double a, double b) => a + (b - a) * random.nextDouble();
  final shapes = <OracleShape>[];
  var blend = 0.0;
  var groupX = 0.0;
  var groupY = 0.0;
  for (var i = 0; i < count; i++) {
    final startsGroup = i == 0 || random.nextDouble() < 0.35;
    if (startsGroup) {
      blend = switch (random.nextInt(4)) {
        0 => 0,
        1 => between(0, 6),
        _ => between(6, 90),
      };
      groupX = between(-40, width + 40);
      groupY = between(-40, height + 40);
    }
    double side() => switch (random.nextInt(8)) {
      0 => between(0.05, 4),
      1 => between(largest, largest * 4),
      _ => between(4, largest),
    };
    final w = side();
    final h = random.nextInt(4) == 0 ? w : side();
    final shorter = min(w, h) / 2;
    double corner() => switch (random.nextInt(4)) {
      0 => 0,
      1 => shorter,
      2 => shorter * between(1, 3),
      _ => between(0, shorter),
    };
    final scaleX = random.nextInt(3) == 0 ? between(0.3, 2.2) : 1.0;
    final scaleY = switch (random.nextInt(3)) {
      0 => between(0.3, 2.2),
      1 => scaleX,
      _ => 1.0,
    };
    final angle = random.nextInt(3) == 0 ? between(0, 2 * pi) : 0.0;
    final skew = random.nextInt(6) == 0 ? between(-0.6, 0.6) : 0.0;
    final mirrored = random.nextInt(6) == 0 ? -1.0 : 1.0;
    final c = cos(angle);
    final s = sin(angle);
    // Turned, skewed, then scaled along its own axes.
    final basis = (
      scaleX * mirrored * c,
      scaleY * (c * skew - s),
      scaleX * mirrored * s,
      scaleY * (s * skew + c),
    );
    final apart = random.nextInt(5) == 0 ? 0.0 : largest;
    final whole = random.nextInt(4) == 0;
    double place(double at) => whole ? (at * 2).roundToDouble() / 2 : at;
    if (paths && random.nextBool()) {
      // Of a few sizes, so that few outlines are measured.
      double sized(double side) =>
          (side.clamp(8, largest) / 24).ceilToDouble() * 24;
      shapes.add(
        OracleShape.path(
          _outlines[random.nextInt(_outlines.length)],
          width: sized(w),
          height: sized(h),
          centerX: place(groupX + between(-0.5, 0.5) * apart),
          centerY: place(groupY + between(-0.5, 0.5) * apart),
          basis: basis,
          blend: blend,
          startsGroup: startsGroup,
        ),
      );
      continue;
    }
    if (corners && random.nextBool()) {
      Radius circle() => Radius.circular(corner());
      shapes.add(
        OracleShape(
          type: RawShapeType.squircleCorners,
          width: w,
          height: h,
          corners: BorderRadius.only(
            topLeft: circle(),
            topRight: circle(),
            bottomLeft: circle(),
            bottomRight: circle(),
          ),
          centerX: place(groupX + between(-0.5, 0.5) * apart),
          centerY: place(groupY + between(-0.5, 0.5) * apart),
          basis: basis,
          blend: blend,
          startsGroup: startsGroup,
        ),
      );
      continue;
    }
    shapes.add(
      OracleShape(
        type: _boxes[random.nextInt(_boxes.length)],
        width: w,
        height: h,
        radius: corner(),
        bottomRadius: corner(),
        centerX: place(groupX + between(-0.5, 0.5) * apart),
        centerY: place(groupY + between(-0.5, 0.5) * apart),
        basis: basis,
        blend: blend,
        startsGroup: startsGroup,
      ),
    );
  }
  return shapes;
}

/// [shapes], most of them cut to one of a few boxes of a buffer of [width] by
/// [height] pixels: as rows are to the list they lie in.
List<OracleShape> cutAtRandom(
  Random random,
  List<OracleShape> shapes, {
  required double width,
  required double height,
}) {
  double between(double a, double b) => a + (b - a) * random.nextDouble();
  final boxes = [
    for (var i = 0; i < 3; i++)
      () {
        final whole = random.nextBool();
        double at(double at) => whole ? at.roundToDouble() : at;
        final box = Rect.fromLTWH(
          at(between(-20, width / 2)),
          at(between(-20, height / 2)),
          at(between(1, width)),
          at(between(1, height)),
        );
        Radius corner() => random.nextBool()
            ? Radius.zero
            : Radius.circular(between(0, box.shortestSide / 2));
        return RRect.fromRectAndCorners(
          box,
          topLeft: corner(),
          topRight: corner(),
          bottomLeft: corner(),
          bottomRight: corner(),
        );
      }(),
  ];
  return [
    for (final shape in shapes)
      if (random.nextInt(4) == 0)
        shape
      else
        shape.cutTo(boxes[random.nextInt(boxes.length)]),
  ];
}

const _boxes = [
  RawShapeType.squircle,
  RawShapeType.ellipse,
  RawShapeType.roundedRectangle,
  RawShapeType.squirclePair,
];

const _outlines = [starPath, ovalPath, ringPath, cutPath];
