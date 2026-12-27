import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:meta/meta.dart';

/// The outline of what is negative in [values], [columns] by [rows] nodes of
/// a square grid from [origin], [step] apart: marching squares, smoothed by
/// the quadratic B-spline through the crossings.
///
/// The outer nodes count as outside, so every contour closes within the grid.
/// Contours run clockwise around what they enclose, as those of Flutter's own
/// shapes do, and the other way around a hole: added to a path of such shapes
/// that fills by winding, the outline joins them.
@internal
Path levelOutline(
  Float64List values, {
  required int columns,
  required int rows,
  required Offset origin,
  required double step,
}) {
  final across = columns - 1;
  // The grid edges the outline crosses, those along the rows first, and the
  // edge it goes on to from each.
  final levels = rows * across;
  final next = Int32List(levels + (rows - 1) * columns)
    ..fillRange(0, levels + (rows - 1) * columns, -1);
  bool inside(int column, int row) =>
      column > 0 &&
      row > 0 &&
      column < across &&
      row < rows - 1 &&
      values[row * columns + column] < 0;
  for (var row = 0; row < rows - 1; row++) {
    for (var column = 0; column < across; column++) {
      final corners =
          (inside(column, row) ? 8 : 0) |
          (inside(column + 1, row) ? 4 : 0) |
          (inside(column + 1, row + 1) ? 2 : 0) |
          (inside(column, row + 1) ? 1 : 0);
      if (corners == 0 || corners == 15) continue;
      final node = row * columns + column;
      final joined =
          (corners == 5 || corners == 10) &&
          values[node] +
                  values[node + 1] +
                  values[node + columns] +
                  values[node + columns + 1] <
              0;
      int edge(int side) => switch (side) {
        0 => row * across + column,
        1 => levels + node + 1,
        2 => (row + 1) * across + column,
        _ => levels + node,
      };
      final sides = _sides[joined ? corners + 11 : corners];
      for (var pair = 0; pair < sides.length; pair += 2) {
        next[edge(sides[pair])] = edge(sides[pair + 1]);
      }
    }
  }
  final path = Path()..fillType = PathFillType.evenOdd;
  final contour = <Offset>[];
  for (var from = 0; from < next.length; from++) {
    if (next[from] < 0) continue;
    contour.clear();
    var at = from;
    while (next[at] >= 0) {
      final level = at < levels;
      final column = level ? at % across : (at - levels) % columns;
      final row = level ? at ~/ across : (at - levels) ~/ columns;
      final a = inside(column, row);
      final node = row * columns + column;
      final start = values[node];
      final end = values[level ? node + 1 : node + columns];
      // A node at the rim of the grid is outside whatever it holds.
      final share = (start < 0) == (end < 0)
          ? (a ? 1.0 : 0.0)
          : start / (start - end);
      _add(
        contour,
        origin +
            Offset(
                  column + (level ? share : 0),
                  row + (level ? 0 : share),
                ) *
                step,
      );
      final to = next[at];
      next[at] = -1;
      at = to;
    }
    _close(path, contour, step);
  }
  return path;
}

// The sides of a cell, 0 the top and on clockwise, an outline goes in and out
// by, what is inside to its right, by the corners that are: 8 the top left
// and on clockwise. Past them the two saddles, 5 and 10, whose middle is
// inside too.
const _sides = <List<int>>[
  [], [3, 2], [2, 1], [3, 1], [1, 0], [1, 0, 3, 2], [2, 0], [3, 0], //
  [0, 3], [0, 2], [0, 3, 2, 1], [0, 1], [1, 3], [1, 2], [2, 3], [],
  [3, 0, 1, 2], [], [], [], [], [0, 1, 2, 3],
];

// How far a point may lie off the line its neighbors make and be left out.
const double _straight = 0.01;

// Adds [point] to [contour], in place of the last one where the line runs
// straight on through that.
void _add(List<Offset> contour, Offset point) {
  if (contour.length >= 2) {
    final from = contour[contour.length - 2];
    final along = point - from;
    final last = contour.last - from;
    final off = along.dx * last.dy - along.dy * last.dx;
    if (off * off <= _straight * _straight * along.distanceSquared) {
      contour.removeLast();
    }
  }
  contour.add(point);
}

// Adds [contour] to [path] as the quadratic B-spline of its points, straight
// between two that lie further than [step] apart.
void _close(Path path, List<Offset> contour, double step) {
  if (contour.length < 3) return;
  Offset toward(Offset from, Offset to) {
    final way = to - from;
    return from + way * math.min(0.5, step / 2 / way.distance);
  }

  final start = toward(contour.first, contour.last);
  path.moveTo(start.dx, start.dy);
  var at = start;
  for (var i = 0; i < contour.length; i++) {
    final turn = contour[i];
    final from = toward(turn, contour[i == 0 ? contour.length - 1 : i - 1]);
    final to = toward(turn, contour[(i + 1) % contour.length]);
    if (from != at) path.lineTo(from.dx, from.dy);
    path.quadraticBezierTo(turn.dx, turn.dy, to.dx, to.dy);
    at = to;
  }
  path.close();
}
