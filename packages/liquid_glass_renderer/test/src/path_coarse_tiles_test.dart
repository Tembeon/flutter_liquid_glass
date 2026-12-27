// A path among the shapes of a layer keeps its corners as fine as its field
// alone does: the tiles that fold take a texel a pixel, the others coarse ones.

import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_shape.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';
import 'package:liquid_glass_renderer/src/painting/shape_row.dart';
import 'package:liquid_glass_renderer/src/rendering/geometry_tiling.dart';
import 'package:liquid_glass_renderer/src/rendering/shape_set.dart';

import 'path_outlines.dart';

const _dpr = 3.0;
const _extent = 1100;
const _reach = GlassReach(inward: 24, outward: 2, coarseTexel: 4);

/// The texel of each tile a strip of [tiling] draws, by its row and column.
Map<(int, int), int> _texels(Tiling tiling) => {
  for (final run in tiling.runs)
    for (var i = 0; i < run.length; i++) (run.row, run.column + i): run.texel,
};

void main() {
  final folded = <String, int>{};
  final smooth = <String, int>{};

  for (final (name, outline) in [
    ('a star', starPath),
    ('a bubble', bubblePath),
    ('an oval', ovalPath),
    ('a cut box', cutPath),
  ]) {
    for (final (turn, size) in const [
      (0.0, Size(220, 180)),
      (0.5, Size(160, 230)),
      (2.1, Size(240, 240)),
    ]) {
      test('$name of ${size.width} by ${size.height} turned by $turn is as '
          'fine in the same tiles as its field', () {
        final field = LiquidPathShape(outline).bodyIn(size).field!;
        const middle = Offset(_extent / 2, _extent / 2);
        final (cos, sin) = (math.cos(turn), math.sin(turn));
        final alone = _texels(
          Tiling.field(
            BufferField(
              field,
              layerToBuffer: (
                cos * _dpr,
                -sin * _dpr,
                sin * _dpr,
                cos * _dpr,
                middle.dx - (cos * size.width - sin * size.height) * _dpr / 2,
                middle.dy - (sin * size.width + cos * size.height) * _dpr / 2,
              ),
            ),
            width: _extent,
            height: _extent,
            reach: _reach,
          ),
        );
        final half = size.longestSide * _dpr * 0.75;
        final among = _texels(
          Tiling.shapes(
            ShapeSet.rows(
              shapes: ShapeRow.floatsOf(
                type: RawShapeType.path,
                width: size.width * _dpr,
                height: size.height * _dpr,
                radius: 0,
                center: middle,
                inverse: (cos, sin, -sin, cos),
              ),
              boxes: [
                middle.dx - half,
                middle.dy - half,
                middle.dx + half,
                middle.dy + half,
              ],
              superellipses: ShapeRow.pathFloatsOf(
                field,
                size,
                unitsPerPixel: _dpr,
              ),
              fields: [field],
            ),
            width: _extent,
            height: _extent,
            reach: _reach,
          ),
        );
        final both = among.keys.where(alone.containsKey).toList();
        expect(both.length, greaterThan(60));
        // A tile whose edge lies on a node may count that node in one of them.
        final apart = both.where((tile) => among[tile] != alone[tile]);
        expect(apart.length, lessThanOrEqualTo(both.length * 0.02));
        final fine = both.where((tile) => among[tile] == 1).length;
        folded.update(name, (n) => n + fine, ifAbsent: () => fine);
        smooth.update(
          name,
          (n) => n + both.length - fine,
          ifAbsent: () => both.length - fine,
        );
      });
    }
  }

  test('corners fold and round sides do not', () {
    expect(folded['a star'], greaterThan(10));
    expect(smooth['a star'], greaterThan(10));
    expect(folded['an oval'], 0);
    expect(smooth['an oval'], greaterThan(100));
  });
}
