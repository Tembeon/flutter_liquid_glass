// Run with `flutter test --enable-impeller`: the shaders' own code runs on the
// GPU of the host.
//
// Fake glass works a shape out in fake_glass_surface.frag, which Skia and the
// web compile too, and real glass in gpu/sdf.glsl. Both draw one outline, and
// light it by the edge a point lies nearest to.

import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';
import 'package:liquid_glass_renderer/src/rendering/rounded_superellipse_parameters.dart';
import 'package:liquid_glass_renderer/src/rendering/shape_set.dart';

import 'shader_probe.dart';

const _fake =
    'vec4 fakeShape(vec2 p) {\n'
    '    float distance = shapeDistance(p);\n'
    '    return vec4(distance, shapeNormal(p, distance), 0.0);\n'
    '}\n';

const _real = '''
#define MAX_SHAPES 1
#define GEOMETRY_UNIFORMS_GLSL
#define SHAPE_ALONE
#include "shader_constants.glsl"
uniform vec4 uShapeData[SHAPE_ROW_VEC4S];
uniform vec4 uRseData[2 * SQUIRCLE_ROW_VEC4S];
vec4 uShapeBounds[1];
#include "gpu/sdf.glsl"
vec4 realShape(vec2 p) {
    SceneSample shape = getShapeSampleFromArray(0, p, false);
    return vec4(shape.distance, shape.opticalNormal, 0);
}
''';

final _noSquircle = List<double>.filled(SquircleLane.values.length, 0);

// The distance and the normal fake glass and real glass give each of [points]
// from the center of a shape of [type] and [size] whose corners have the
// radius [top], a pair's bottom ones [bottom].
Future<List<({double fake, double real, Offset fakeNormal, Offset realNormal})>>
_shapes(
  RawShapeType type,
  Size size,
  List<Offset> points, {
  required double top,
  required double bottom,
}) async {
  final pair = type == RawShapeType.squirclePair
      ? roundedSuperellipsePairParameters(size, top, bottom)
      : null;
  final upper = pair?.top ?? roundedSuperellipseParameters(size, top);
  final radius = pair?.topRadius ?? top;
  final inputs = [
    for (final point in points) [point.dx, point.dy, 0.0],
  ];
  final fake = await probeShader(
    'fakeShape(arg(0).xy).xyz',
    source: '${functionsOf('fake_glass_surface.frag')}$_fake',
    inputs: inputs,
    uniforms: {
      'uSize': [size.width, size.height],
      'uRse': [...upper.floats, ...pair?.bottom.floats ?? _noSquircle],
      'uFake': laneBlock(FakeSurfaceLane.values, {
        for (final lane in FakeSurfaceLane.values)
          lane: switch (lane) {
            FakeSurfaceLane.shapeType => [type.shaderIndex],
            FakeSurfaceLane.cornerRadius => [radius],
            FakeSurfaceLane.bottomRadius => [pair?.bottomRadius ?? -1],
            _ => List<double>.filled(lane.width, 0),
          },
      }),
    },
  );
  final real = await probeShader(
    'realShape(arg(0).xy).xyz',
    source: _real,
    inputs: inputs,
    uniforms: {
      'uShapeData': ShapeSet.row(
        type: type,
        width: size.width,
        height: size.height,
        radius: radius,
        center: Offset.zero,
      ),
      'uRseData': [
        ...upper.floats,
        ...pair?.geometryBottomFloats ?? _noSquircle,
      ],
    },
  );
  return [
    for (var i = 0; i < points.length; i++)
      (
        fake: fake[i][0],
        real: real[i][0],
        fakeNormal: Offset(fake[i][1], fake[i][2]),
        realNormal: Offset(real[i][1], real[i][2]),
      ),
  ];
}

void main() {
  for (final type in RawShapeType.values) {
    test('fake glass has the outline and the normals of real glass: a '
        '${type.name}', () async {
      final random = Random(type.index);
      double between(double low, double high) =>
          low + random.nextDouble() * (high - low);
      for (var n = 0; n < 12; n++) {
        final size = Size(between(20, 220), between(20, 140));
        final top = n == 0 ? 0.0 : between(0, size.shortestSide / 2);
        final bottom = between(0, size.shortestSide * 0.7);
        final points = [
          for (var i = 0; i < 2000; i++)
            Offset(
              between(-0.5, 0.5) * (size.width + 4),
              between(-0.5, 0.5) * (size.height + 4),
            ),
        ];
        final shapes = await _shapes(
          type,
          size,
          points,
          top: top,
          bottom: bottom,
        );
        for (final (i, at) in shapes.indexed) {
          final reason =
              '$size, radius $top, bottom $bottom, at ${points[i]}: $at';
          // Near the edge, where the picture shows a distance: deeper, fake
          // glass takes the box a superellipse lies in and an oval's first
          // order.
          if (at.real.abs() < 2) {
            expect(at.fake, closeTo(at.real, 0.6), reason: reason);
          }
          // The middle has no nearest edge.
          if (-at.real > 0.45 * size.shortestSide) continue;
          expect(
            (at.fakeNormal - at.realNormal).distance,
            lessThan(0.06),
            reason: reason,
          );
        }
      }
    }, skip: !ImageFilter.isShaderFilterSupported);
  }
}
