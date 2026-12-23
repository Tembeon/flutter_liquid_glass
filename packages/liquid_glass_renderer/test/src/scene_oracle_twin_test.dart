// Run with `flutter test --enable-impeller`: the shaders' own code runs on the
// GPU of the host.
//
// The tests of the tiling hold what it leaves out to the scene that
// scene_oracle.dart works out in Dart. They say something of the glass drawn
// only while that scene is the geometry shader's.

import 'dart:math';
import 'dart:ui' show ImageFilter;

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';

import 'scene_oracle.dart';
import 'shader_probe.dart';

const _width = 300.0;
const _height = 240.0;

void main() {
  for (final count in const [1, 4, geometryMaxShapesPerDraw]) {
    test('the oracle finds the scene of $count shapes the geometry shader '
        'finds', () async {
      final random = Random(count);
      var normals = 0;
      final types = <RawShapeType>{};
      for (var n = 0; n < (count == 1 ? 96 : 48); n++) {
        final shapes = randomOracleScene(
          random,
          count: count,
          width: _width,
          height: _height,
        );
        types.addAll(shapes.map((shape) => shape.type));
        final points = [
          for (var i = 0; i < 400; i++)
            (
              (random.nextDouble() * _width).roundToDouble() + 0.5,
              (random.nextDouble() * _height).roundToDouble() + 0.5,
            ),
        ];
        final set = encodeOracle(shapes);
        final shader = await probeShader(
          'realScene(arg(0).xy)',
          source: realSceneSource(count),
          inputs: [
            for (final (x, y) in points) [x, y, 0],
          ],
          uniforms: {
            'uShapeData': set.shapes,
            'uRseData': [...set.superellipses, ...set.superellipsesLower],
            // The oracle leaves no shape out for its box; which the pass may
            // is geometry_oracle_test.dart's to hold.
            'uShapeBounds': [
              for (var i = 0; i < count; i++) ...const [-1e6, -1e6, 1e6, 1e6],
            ],
            'uShapeLens': List.filled(count * 4, 0),
          },
        );
        for (final (i, (x, y)) in points.indexed) {
          final oracle = sceneAt(shapes, x, y);
          final [distance, nx, ny] = shader[i];
          final reason = 'at $x, $y of $shapes';
          // Deep inside a large shape 32 bits are worth less than at an edge,
          // where the glass is drawn from the distance.
          expect(
            distance,
            closeTo(oracle.distance, 0.05 + oracle.distance.abs() / 1000),
            reason: reason,
          );
          // Where a normal jumps or turns within a tenth of a pixel, 32 bits
          // may fall on either side.
          final jumps = [(-0.05, 0.0), (0.05, 0.0), (0.0, -0.05), (0.0, 0.05)]
              .map((by) => sceneAt(shapes, x + by.$1, y + by.$2))
              .any(
                (near) =>
                    max(
                      (near.ox - oracle.ox).abs(),
                      (near.oy - oracle.oy).abs(),
                    ) >
                    0.005,
              );
          if (jumps) continue;
          normals++;
          expect(nx, closeTo(oracle.ox, 0.01), reason: reason);
          expect(ny, closeTo(oracle.oy, 0.01), reason: reason);
        }
      }
      expect(normals, greaterThan(15000));
      expect(types, hasLength(RawShapeType.values.length));
    }, skip: !ImageFilter.isShaderFilterSupported);
  }
}
