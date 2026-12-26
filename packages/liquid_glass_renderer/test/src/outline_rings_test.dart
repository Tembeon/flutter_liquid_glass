// The mesh of a lens's rim: its triangles are kept for the meshes that follow,
// as a lens grows by less than a column at a time.
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/painting.dart';

void main() {
  // The three corners of each triangle between two rings, by the columns
  // alone.
  void expectTriangles(LiquidGlassOutlineRings outline, int rings) {
    final indices = outline.indices(rings);
    final columns = outline.columns;
    expect(indices, hasLength(columns * (rings - 1) * 6));
    expect(indices.first, 0);
    expect(indices.last, (rings - 1) * columns + columns - 1);
    expect(indices.reduce((a, b) => a > b ? a : b), rings * columns - 1);
  }

  test('meshes of other sizes and depths in turn each get their own '
      'triangles', () {
    final small = LiquidGlassOutlineRings(const Size(60, 40), 20);
    final large = LiquidGlassOutlineRings(const Size(200, 70), 35);
    expect(small.columns, isNot(large.columns));
    for (var turn = 0; turn < 3; turn++) {
      for (final rings in [2, 9, 23]) {
        expectTriangles(small, rings);
        expectTriangles(large, rings);
      }
    }
  });

  test('a lens that grows by less than a column keeps its triangles', () {
    final before = LiquidGlassOutlineRings(const Size(100, 40), 20);
    final after = LiquidGlassOutlineRings(const Size(100.5, 40), 20);
    expect(after.columns, before.columns);
    expect(after.indices(12), same(before.indices(12)));
  });
}
