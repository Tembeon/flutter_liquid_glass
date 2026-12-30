import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui' show BlendMode, Canvas, Color, Paint, VertexMode;

import 'package:meta/meta.dart';

/// The triangles of a grid of [columns] by [rows] nodes, numbered row by row.
@internal
Uint16List gridTriangles(int columns, int rows) {
  assert(columns * rows <= 1 << 16, 'More nodes than an index can name.');
  final indices = Uint16List((columns - 1) * (rows - 1) * 6);
  for (var row = 0, at = 0; row < rows - 1; row++) {
    for (var column = 0; column < columns - 1; column++, at += 6) {
      final node = row * columns + column;
      indices
        ..[at] = node
        ..[at + 1] = node + 1
        ..[at + 2] = node + columns
        ..[at + 3] = node + 1
        ..[at + 4] = node + columns
        ..[at + 5] = node + columns + 1;
    }
  }
  return indices;
}

/// Paints a mesh whose nodes lie at [positions], x before y, between the
/// triangles [indices] name: at each node [colors] mixed as glass mixes its
/// looks, by how much of it is each one's ([shareOf]).
@internal
void paintColorMesh(
  Canvas canvas, {
  required Float32List positions,
  required Uint16List indices,
  required List<Color> colors,
  required double Function(int node, int color) shareOf,
  BlendMode blendMode = BlendMode.srcOver,
}) {
  final nodes = positions.length ~/ 2;
  final painted = Int32List(nodes);
  for (var node = 0; node < nodes; node++) {
    var a = 0.0;
    var r = 0.0;
    var g = 0.0;
    var b = 0.0;
    for (final (i, color) in colors.indexed) {
      final share = shareOf(node, i) * color.a;
      a += share;
      r += share * color.r;
      g += share * color.g;
      b += share * color.b;
    }
    painted[node] = a <= 0
        ? 0
        : Color.from(
            alpha: a,
            red: r / a,
            green: g / a,
            blue: b / a,
          ).toARGB32();
  }
  final vertices = ui.Vertices.raw(
    VertexMode.triangles,
    positions,
    colors: painted,
    indices: indices,
  );
  canvas.drawVertices(
    vertices,
    BlendMode.dst,
    Paint()..blendMode = blendMode,
  );
  vertices.dispose();
}
