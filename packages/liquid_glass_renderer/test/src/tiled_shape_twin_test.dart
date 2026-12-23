// Run with `flutter test --enable-impeller`: the shaders' own code runs on the
// GPU of the host.
//
// The tiler bounds each shape's distance over a tile by laws of its own
// (_ShapeBounds) and draws a tile it finds past the reach as a constant. The
// distance is the geometry shader's, which takes more shapes than the tiler's
// tests spell out again.

import 'dart:math';
import 'dart:ui' show ImageFilter;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';
import 'package:liquid_glass_renderer/src/rendering/geometry_tiling.dart';
import 'package:liquid_glass_renderer/src/rendering/rounded_superellipse_parameters.dart';
import 'package:liquid_glass_renderer/src/rendering/shape_set.dart';

import 'shader_probe.dart';

const _width = 480;
const _height = 360;

ShapeSet _randomShape(RawShapeType type, Random random) {
  double between(double low, double high) =>
      low + random.nextDouble() * (high - low);
  final size = Size(between(30, 440), between(30, 320));
  final top = between(0, size.shortestSide / 2);
  final bottom = between(0, size.shortestSide * 0.7);
  final pair = type == RawShapeType.squirclePair
      ? roundedSuperellipsePairParameters(size, top, bottom)
      : null;
  final turned = random.nextBool();
  final angle = turned ? between(0, pi) : 0.0;
  final (stretchX, stretchY) = random.nextBool()
      ? (between(0.6, 1.4), between(0.6, 1.4))
      : (1.0, 1.0);
  // From the shape's own axes, stretched, then turned.
  final (xx, xy) = (stretchX * cos(angle), -stretchY * sin(angle));
  final (yx, yy) = (stretchX * sin(angle), stretchY * cos(angle));
  final determinant = xx * yy - xy * yx;
  final center = Offset(
    between(0.3, 0.7) * _width,
    between(0.3, 0.7) * _height,
  );
  final extent = Offset(
    xx.abs() * size.width / 2 + xy.abs() * size.height / 2,
    yx.abs() * size.width / 2 + yy.abs() * size.height / 2,
  );
  return ShapeSet.rows(
    shapes: ShapeSet.row(
      type: type,
      width: size.width,
      height: size.height,
      // As a frame encodes it: a pair's as it was asked for.
      radius: type == RawShapeType.ellipse ? 0 : top,
      center: center,
      inverse: (
        yy / determinant,
        -xy / determinant,
        -yx / determinant,
        xx / determinant,
      ),
      distanceScale: leastSingularValue(xx, xy, yx, yy),
    ),
    superellipses:
        (pair?.top ?? roundedSuperellipseParameters(size, top)).floats,
    superellipsesLower: pair?.geometryBottomFloats,
    boxes: [
      center.dx - extent.dx,
      center.dy - extent.dy,
      center.dx + extent.dx,
      center.dy + extent.dy,
    ],
  );
}

void main() {
  for (final type in RawShapeType.values) {
    test('the shader finds a ${type.name} past the reach wherever the tiler '
        'draws a constant tile', () async {
      final random = Random(type.index);
      final seen = {for (final kind in TileKind.values) kind: 0};
      for (var n = 0; n < 24; n++) {
        final shape = _randomShape(type, random);
        final reach = GlassReach(
          inward: [6.0, 24.0, 60.0][n % 3],
          outward: [0.5, 2.0, 12.0][n % 3],
        );
        final tiling = Tiling.shapes(
          shape,
          width: _width,
          height: _height,
          reach: reach,
        );
        // Both ends and the middle of each tile's rows and columns.
        final points = <(TileKind, Offset)>[];
        for (var row = 0; row < tiling.rows; row++) {
          for (var column = 0; column < tiling.columns; column++) {
            final kind = tiling.kindAt(column, row);
            seen[kind] = seen[kind]! + 1;
            if (kind == TileKind.ring) continue;
            for (final x in const [0.5, 8.5, 15.5]) {
              for (final y in const [0.5, 8.5, 15.5]) {
                points.add((
                  kind,
                  Offset(column * Tiling.size + x, row * Tiling.size + y),
                ));
              }
            }
          }
        }
        final shader = await probeShader(
          'realShape(arg(0).xy)',
          source: realShapeSource,
          inputs: [
            for (final (_, point) in points) [point.dx, point.dy, 0],
          ],
          uniforms: {
            'uShapeData': shape.shapes,
            'uRseData': [...shape.superellipses, ...shape.superellipsesLower],
          },
        );
        for (final (i, (kind, point)) in points.indexed) {
          expect(
            shader[i][0],
            kind == TileKind.outside
                ? greaterThanOrEqualTo(reach.outward)
                : lessThanOrEqualTo(-reach.inward),
            reason: '${kind.name} at $point of ${shape.shapes}',
          );
        }
      }
      expect(seen.values, everyElement(greaterThan(100)));
    }, skip: !ImageFilter.isShaderFilterSupported);
  }
}
