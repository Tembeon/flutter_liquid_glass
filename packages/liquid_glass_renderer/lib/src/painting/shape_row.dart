import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:liquid_glass_renderer/src/painting/drawn_shape.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_field.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_shape.dart';
import 'package:liquid_glass_renderer/src/painting/rounded_superellipse_parameters.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';
import 'package:liquid_glass_renderer/src/painting/shape_texels.dart';
import 'package:liquid_glass_renderer/src/painting/squircle_corners.dart';

/// How a shape's own axes map into its layer: the images of its unit axes
/// and their determinant.
@internal
typedef ShapeBasis = ({Offset axisX, Offset axisY, double determinant});

/// The basis of a shape that [toLayer] takes into its layer, or null where it
/// leaves nothing of the shape to draw.
@internal
ShapeBasis? shapeBasisOf(Offset Function(Offset point) toLayer) {
  final origin = toLayer(Offset.zero);
  final axisX = toLayer(const Offset(1, 0)) - origin;
  final axisY = toLayer(const Offset(0, 1)) - origin;
  final determinant = axisX.dx * axisY.dy - axisY.dx * axisX.dy;
  if (!determinant.isFinite || determinant.abs() < 1e-8) return null;
  return (axisX: axisX, axisY: axisY, determinant: determinant);
}

/// One shape as the geometry shaders read it, in device pixels of the matte:
/// what a `ShapeSet` holds a row of for each of its shapes.
@internal
@immutable
final class ShapeRow {
  /// The row whose lanes are [shape], [superellipse] and [superellipseLower],
  /// in the box [box], of a path measured by [field] or of [corners].
  const ShapeRow({
    required this.shape,
    required this.superellipse,
    required this.superellipseLower,
    required this.box,
    required this.field,
    required this.corners,
  });

  /// [outline] at [size] in logical pixels, its axes mapped by [basis] and its
  /// center to [center] in the matte's.
  ///
  /// A path is [measured], at a size a hair off [size] at most; one that is
  /// not counts as its box, and so does any shape that lies in a texture where
  /// a draw reads [noTexture].
  factory ShapeRow.of(
    LiquidShape outline, {
    required Size size,
    required Offset center,
    required ShapeBasis basis,
    required double devicePixelRatio,
    required double blend,
    required bool startsGroup,
    ({LiquidGlassField field, Rect bounds})? measured,
    bool noTexture = false,
  }) {
    assert(!noTexture || measured == null, 'A measured path is a texture.');
    final dpr = devicePixelRatio;
    final (:axisX, :axisY, :determinant) = basis;
    final none = List<double>.filled(squircleFloats, 0);
    var superellipseLower = none;
    final List<double> superellipse;
    final corners = switch (outline) {
      LiquidRoundedSuperellipse(:final borderRadius)
          when outline.isLopsided && !noTexture =>
        SquircleCorners.of(borderRadius, size),
      _ => null,
    };
    if (measured != null) {
      superellipse = pathFloatsOf(measured.field, size, unitsPerPixel: dpr);
    } else if (corners != null) {
      superellipse = _cornersFloats(size, unitsPerPixel: dpr);
    } else if (outline.isPair) {
      final halves = roundedSuperellipsePairParameters(
        size,
        outline.cornerRadius,
        outline.bottomCornerRadius,
        scale: dpr,
      );
      superellipse = halves.top.floats;
      superellipseLower = halves.geometryBottomFloats;
    } else {
      superellipse = roundedSuperellipseParameters(
        size,
        outline.cornerRadius,
        scale: dpr,
      ).floats;
    }
    final type =
        outline.rawType.isTexture && measured == null && corners == null
        ? RawShapeType.roundedRectangle
        : outline.rawType;
    final radius = outline.cornerRadius * dpr;
    final middle = center * dpr;
    // A path may draw past its box, or short of it.
    final body = measured?.bounds ?? Offset.zero & size;
    final half = _halfExtents(type, body.size * dpr / 2, radius, axisX, axisY);
    final off = (body.center - size.center(Offset.zero)) * dpr;
    final bodyMiddle = middle + axisX * off.dx + axisY * off.dy;
    return ShapeRow(
      shape: floatsOf(
        type: type,
        width: size.width * dpr,
        height: size.height * dpr,
        radius: radius,
        inverse: (
          axisY.dy / determinant,
          -axisY.dx / determinant,
          -axisX.dy / determinant,
          axisX.dx / determinant,
        ),
        center: middle,
        distanceScale: leastSingularValue(
          axisX.dx,
          axisY.dx,
          axisX.dy,
          axisY.dy,
        ),
        blend: blend * dpr,
        startsGroup: startsGroup,
      ),
      superellipse: superellipse,
      superellipseLower: superellipseLower,
      box: [
        bodyMiddle.dx - half.width,
        bodyMiddle.dy - half.height,
        bodyMiddle.dx + half.width,
        bodyMiddle.dy + half.height,
      ],
      field: measured?.field,
      corners: corners,
    );
  }

  /// The floats of [shape].
  static final int shapeFloats = ShapeLane.values.length;

  /// The floats of [superellipse] and [superellipseLower].
  static final int squircleFloats = SquircleLane.values.length;

  /// The [shape] of a [type] [width] by [height] with corners of
  /// [radius] at [center], in device pixels of the matte, read through
  /// [inverse] (the matte-to-shape basis, row by row), its distances scaled
  /// by [distanceScale]. [blend] is its blend group's radius; the shape
  /// starts that group where [startsGroup].
  static List<double> floatsOf({
    required RawShapeType type,
    required double width,
    required double height,
    required double radius,
    required Offset center,
    (double, double, double, double) inverse = (1, 0, 0, 1),
    double distanceScale = 1,
    double blend = 0,
    bool startsGroup = true,
  }) {
    final (xx, xy, yx, yy) = inverse;
    return laneRow(ShapeLane.values, {
      ShapeLane.type: type.shaderIndex,
      ShapeLane.width: width,
      ShapeLane.height: height,
      ShapeLane.radius: radius,
      ShapeLane.inverseXX: xx,
      ShapeLane.inverseXY: xy,
      ShapeLane.inverseYX: yx,
      ShapeLane.inverseYY: yy,
      ShapeLane.centerX: center.dx,
      ShapeLane.centerY: center.dy,
      ShapeLane.distanceScale: distanceScale,
      ShapeLane.blendMarker: startsGroup ? -(blend + 1) : blend,
    });
  }

  /// A path's [superellipse]: how the axes of its box of [size],
  /// [unitsPerPixel] of their units a logical pixel, cross the grid of
  /// [field]. Where the field lies in a texture its page fills in.
  static List<double> pathFloatsOf(
    LiquidGlassField field,
    Size size, {
    required double unitsPerPixel,
  }) => laneRow(PathLane.values, {
    PathLane.nodesPerUnit: 1 / (field.step * unitsPerPixel),
    PathLane.centerColumn: (size.width / 2 - field.origin.dx) / field.step,
    PathLane.centerRow: (size.height / 2 - field.origin.dy) / field.step,
    PathLane.unitsPerPixel: unitsPerPixel,
    PathLane.columns: field.columns.toDouble(),
    PathLane.rows: field.rows.toDouble(),
    PathLane.textureX: 0,
    PathLane.textureY: 0,
    PathLane.halfThickness: halfThicknessOf(field) * unitsPerPixel,
    PathLane.texelWidth: 0,
    PathLane.texelHeight: 0,
    PathLane.spare: 0,
  });

  // The [superellipse] of a shape whose quadrants lie in a texture: a row of
  // [PathLane]s, of which it needs none that cross a grid.
  static List<double> _cornersFloats(
    Size size, {
    required double unitsPerPixel,
  }) => laneRow(PathLane.values, {
    for (final lane in PathLane.values) lane: 0,
    PathLane.unitsPerPixel: unitsPerPixel,
    PathLane.columns: SquircleCorners.texelsAQuadrant.toDouble(),
    PathLane.rows: SquircleCorners.quadrantCount.toDouble(),
    PathLane.halfThickness: size.shortestSide / 2 * unitsPerPixel,
  });

  /// Half the thickness of the body [field] measures, the same at every node of
  /// a path's field.
  static double halfThicknessOf(LiquidGlassField field) => field.samples[3];

  /// The [ShapeLane]s.
  final List<double> shape;

  /// The [SquircleLane]s of the superellipse, or of a pair's top half; the
  /// [PathLane]s of a path and of [corners].
  final List<double> superellipse;

  /// The [SquircleLane]s of a pair's bottom half, zeros for every other shape.
  final List<double> superellipseLower;

  /// The box around the shape in the matte: left, top, right and bottom.
  final List<double> box;

  /// The outline of a path, in its own coordinates; null for any other shape.
  final LiquidGlassField? field;

  /// The quadrants of a squircle whose left corners differ from its right ones,
  /// in its own coordinates; null for any other shape.
  final SquircleCorners? corners;

  /// What the geometry pass reads of the shape from a texture, null for one the
  /// row tells of alone.
  ShapeTexels? get texels => field?.texels ?? corners?.texels;

  /// [lane] of the shape.
  double at(ShapeLane lane) => shape[lane.index];

  /// [lane] of the superellipse, or with [lower] of a pair's bottom half.
  double squircleAt(SquircleLane lane, {bool lower = false}) =>
      (lower ? superellipseLower : superellipse)[lane.index];

  /// [lane] of a path.
  double pathAt(PathLane lane) => superellipse[lane.index];

  /// The radius of a pair's bottom corners, which its lower row holds in place
  /// of the top octant's semi-axis (`pairBottomRadius` in sdf.glsl).
  double get pairBottomRadius => squircleAt(SquircleLane.topAxis, lower: true);
}

// Half-extents along the matte axes of a shape with local half-size
// [halfSize] mapped by the affine basis ([axisX], [axisY]). The geometry
// shader culls with these boxes instead of mapping every pixel into each
// shape's local space. Ellipses and rounded rectangles are exact;
// continuous corners extend further into the corner than a circular arc of
// the same radius, so they use their box.
Size _halfExtents(
  RawShapeType type,
  Size halfSize,
  double cornerRadius,
  Offset axisX,
  Offset axisY,
) {
  double extent(double x, double y) {
    switch (type) {
      case RawShapeType.ellipse:
        return sqrt(pow(x * halfSize.width, 2) + pow(y * halfSize.height, 2));
      case RawShapeType.roundedRectangle:
        final radius = min(cornerRadius, halfSize.shortestSide);
        return x.abs() * (halfSize.width - radius) +
            y.abs() * (halfSize.height - radius) +
            radius * sqrt(x * x + y * y);
      case RawShapeType.squircle:
      case RawShapeType.squirclePair:
      case RawShapeType.squircleCorners:
      case RawShapeType.path:
        return x.abs() * halfSize.width + y.abs() * halfSize.height;
    }
  }

  return Size(extent(axisX.dx, axisY.dx), extent(axisX.dy, axisY.dy));
}

/// The smaller singular value of the 2 x 2 matrix `[[xx, xy], [yx, yy]]`:
/// the least a unit distance can shrink to under it.
@internal
double leastSingularValue(double xx, double xy, double yx, double yy) {
  final determinant = xx * yy - xy * yx;
  final trace = xx * xx + xy * xy + yx * yx + yy * yy;
  final spread = sqrt(max(0, trace * trace - 4 * determinant * determinant));
  return sqrt(max(0, (trace - spread) / 2));
}
