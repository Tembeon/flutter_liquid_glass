import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';

/// The signed distance field of one glass body whose outline its owner has
/// already fused, sampled on a square grid.
///
/// Give it to `LiquidGlassLayer.field` when the shapes of a layer form one
/// body that no blend of their outlines describes: a menu that grows out of
/// its button and stays joined to it by a neck, or any outline a widget
/// computes itself. [LiquidGlassField.fromPath] computes the field of any
/// path. The layer then shades the body the field describes and casts its
/// shadows once, by the body's [edge]: those of the first of its shapes
/// that casts any. Its shapes still supply the appearance, the content
/// clips and the bounds of the glass, which must contain the body.
///
/// Every node holds four values in [samples]: the signed distance (negative
/// inside), its gradient along x and y, and the half minor extent of the
/// part of the body the node belongs to (half the thickness the bevel and
/// the refraction fit). The distance and the extent are in logical pixels
/// of the layer. The gradient is the distance's own, not normalized: where
/// its length drops below 1, as where a smooth union joins two parts, the
/// refraction weakens as it does where blended shapes join. Node (i, j)
/// sits at [origin] + (i, j) * [step] in the layer's coordinates. The grid
/// must cover the body with a margin of at least two nodes and hold at
/// least two nodes along each axis.
///
/// The layer interpolates the four nodes around a pixel bilinearly, so the
/// distance and the normal stay continuous. A layer shades a field again
/// only when a field that is not equal arrives, and uploads [samples] again
/// when a different list arrives: reuse a list or an [edge] only while its
/// contents are the same.
@immutable
final class LiquidGlassField {
  /// Creates a field from its samples.
  const LiquidGlassField({
    required this.samples,
    required this.columns,
    required this.rows,
    required this.origin,
    required this.step,
    required this.edge,
  }) : assert(columns >= 2 && rows >= 2, 'A field needs two nodes per axis.'),
       assert(step > 0, 'A field needs a positive step.');

  /// The field of the body whose [edge] is [path], in the coordinates of the
  /// path: any closed outline, with as many contours and holes as its fill
  /// type gives it. Contours that overlap form one body: the parts of them
  /// inside the fill are no edge of it.
  ///
  /// Nodes lie [step] logical pixels apart; 2 follows corners of a few
  /// pixels' radius, and a larger step costs less and rounds sharp corners
  /// more. [thickness] is the thickness of the glass the bevel and the
  /// refraction fit, the same over the whole body; it defaults to the
  /// widest the body is across its narrowest direction (twice the radius of
  /// the largest circle that fits in it).
  ///
  /// The cost grows with the body's area over the square of [step] and with
  /// the length of its edge: about 2 ms in a debug build for a rounded body of
  /// 300 by 200 at a step of 2, and about 20 for the first field the app
  /// computes. Compute a field when its path changes and keep it, not once a
  /// frame; for an outline that animates, a coarser step or a field the
  /// owner computes from its own description of the body is cheaper.
  ///
  /// Throws an [ArgumentError] for a path that encloses nothing.
  factory LiquidGlassField.fromPath(
    Path path, {
    double step = 2,
    double? thickness,
  }) {
    if (!(step > 0)) throw ArgumentError.value(step, 'step', 'not positive');
    return measuredField(path, step: step, thickness: thickness) ??
        (throw ArgumentError.value(path, 'path', 'encloses nothing'));
  }

  // How far, in logical pixels, a straight piece may pass the points of the
  // edge it stands for.
  static const double _straight = 0.01;

  // [pieces] with each run of joined ones that is straight to within
  // [_straight] as one: a side is one piece and not one a pixel, and every
  // node is measured to as many fewer.
  //
  // From the start of a run every point on it leaves the directions a line
  // may take that passes it within [_straight]; the run goes on while the
  // next point lies in what they all leave, and beyond them.
  static Float64List _straightened(List<double> pieces) {
    final joined = Float64List(pieces.length);
    var count = 0;
    var start = 0;
    while (start < pieces.length) {
      final ax = pieces[start];
      final ay = pieces[start + 1];
      var end = start;
      // The first and the last direction left, as vectors; none while every
      // direction is.
      var lowX = 0.0;
      var lowY = 0.0;
      var highX = 0.0;
      var highY = 0.0;
      var bounded = false;
      var farthest = 0.0;
      while (end + 4 < pieces.length &&
          pieces[end + 4] == pieces[end + 2] &&
          pieces[end + 5] == pieces[end + 3]) {
        // The point the run would now pass on its way to the next.
        final px = pieces[end + 2] - ax;
        final py = pieces[end + 3] - ay;
        final squared = px * px + py * py;
        if (squared > farthest) farthest = squared;
        if (squared > _straight * _straight) {
          final along = math.sqrt(squared - _straight * _straight);
          final fromX = px * along + py * _straight;
          final fromY = py * along - px * _straight;
          final toX = px * along - py * _straight;
          final toY = py * along + px * _straight;
          if (!bounded || lowX * fromY - lowY * fromX > 0) {
            lowX = fromX;
            lowY = fromY;
          }
          if (!bounded || highX * toY - highY * toX < 0) {
            highX = toX;
            highY = toY;
          }
          bounded = true;
        }
        final bx = pieces[end + 6] - ax;
        final by = pieces[end + 7] - ay;
        final length = bx * bx + by * by;
        if (length <= 0 || length < farthest) break;
        if (bounded &&
            (lowX * by - lowY * bx < 0 ||
                highX * by - highY * bx > 0 ||
                lowX * bx + lowY * by <= 0)) {
          break;
        }
        end += 4;
      }
      joined
        ..[count++] = ax
        ..[count++] = ay
        ..[count++] = pieces[end + 2]
        ..[count++] = pieces[end + 3];
      start = end + 4;
    }
    return Float64List.sublistView(joined, 0, count);
  }

  // How many nodes along each axis [LiquidGlassField.fromPath] measures
  // together.
  static const int _block = 6;

  // The squared distance from (x, y) to the piece of [edge] at [s].
  @pragma('vm:prefer-inline')
  static double _squaredDistance(Float64List edge, int s, double x, double y) {
    final ax = edge[s];
    final ay = edge[s + 1];
    final bx = edge[s + 2] - ax;
    final by = edge[s + 3] - ay;
    final px = x - ax;
    final py = y - ay;
    final along = bx * bx + by * by;
    final on = px * bx + py * by;
    final t = on <= 0
        ? 0.0
        : on >= along
        ? 1.0
        : on / along;
    final dx = px - bx * t;
    final dy = py - by * t;
    return dx * dx + dy * dy;
  }

  /// Four values per node, row-major: at least `columns * rows * 4`.
  final Float32List samples;

  /// The number of nodes along x.
  final int columns;

  /// The number of nodes along y.
  final int rows;

  /// The position of node (0, 0) in the layer's logical coordinates.
  final Offset origin;

  /// The distance between neighboring nodes, in logical pixels.
  final double step;

  /// The body's edge, in the layer's logical coordinates like the nodes:
  /// the outline the samples measure, as a path.
  ///
  /// The samples are what the glass shader reads; a canvas cannot draw
  /// them, so the layer casts the body's shadows and clips fake glass by
  /// this path. The two describe one body, and whoever builds a field
  /// keeps them in step ([LiquidGlassField.fromPath] does).
  final Path edge;

  /// How much rounder a corner the glass's own shapes turn their normals on
  /// than their outline has, fitted to iOS 27's card corners. An owner that
  /// fuses rounded boxes into a field turns its gradient by the same, so
  /// the body turns its light at a corner where the shape drawn alone does.
  static const double opticalCornerScale = opticalCornerRadiusScale;

  /// Fields are equal when they share one sample list, one edge and the same
  /// grid.
  @override
  bool operator ==(Object other) =>
      other is LiquidGlassField &&
      identical(other.samples, samples) &&
      identical(other.edge, edge) &&
      other.columns == columns &&
      other.rows == rows &&
      other.origin == origin &&
      other.step == step;

  @override
  int get hashCode => Object.hash(
    identityHashCode(samples),
    identityHashCode(edge),
    columns,
    rows,
    origin,
    step,
  );

  @override
  String toString() =>
      'LiquidGlassField($columns x $rows nodes, origin: $origin, step: $step)';
}

/// The box around what [path] draws, or a little more: at most half the way
/// between two of the points looked at, about two pixels of a body 150 across.
///
/// [Path.getBounds] counts the points that pull a curve, which may lie far
/// outside of it: a heart of two curves has them a third of its width to
/// either side, and glass measured and drawn there costs as much as glass that
/// shows. Where the outline itself touches those bounds, as a polygon, an oval
/// or a rounded box does, the answer is theirs to the bit.
@internal
Rect outlineBounds(Path path) {
  final bounds = path.getBounds();
  if (!bounds.isFinite || bounds.isEmpty) return bounds;
  Rect? around;
  for (final contour in path.computeMetrics()) {
    final length = contour.length;
    if (length <= 0) continue;
    var (left, top) = (double.infinity, double.infinity);
    var (right, bottom) = (double.negativeInfinity, double.negativeInfinity);
    for (var k = 0; k <= _boundsPoints; k++) {
      final at = contour
          .getTangentForOffset(length * k / _boundsPoints)!
          .position;
      left = math.min(left, at.dx);
      top = math.min(top, at.dy);
      right = math.max(right, at.dx);
      bottom = math.max(bottom, at.dy);
    }
    // No point of the contour is farther from one of these, along it, than
    // half the way between two. The side that closes an open one lies between
    // its ends.
    final reached = Rect.fromLTRB(
      left,
      top,
      right,
      bottom,
    ).inflate(length / _boundsPoints / 2);
    around = around?.expandToInclude(reached) ?? reached;
  }
  return around?.intersect(bounds) ?? bounds;
}

// How many points of a contour are looked at for its bounds.
//
// NEAR, ours: not measured.
const int _boundsPoints = 128;

/// The nodes a measured field has around the bounds of its path, at least.
@internal
const int measuredFieldMargin = 3;

/// [LiquidGlassField.fromPath] of [path], or null where it encloses nothing,
/// with [margin] nodes around it.
@internal
LiquidGlassField? measuredField(
  Path path, {
  required double step,
  double? thickness,
  int margin = measuredFieldMargin,
}) {
  final bounds = outlineBounds(path);
  if (!bounds.isFinite || bounds.isEmpty) return null;
  // The edge as short straight pieces, x0 y0 x1 y1 each.
  final spacing = math.min(step / 2, 1);
  final pieces = <double>[];
  for (final contour in path.computeMetrics()) {
    final length = contour.length;
    if (length <= 0) continue;
    final count = math.max(2, (length / spacing).ceil());
    var from = contour.getTangentForOffset(0)!.position;
    final first = from;
    for (var k = 1; k <= count; k++) {
      final to = contour.getTangentForOffset(length * k / count)!.position;
      pieces
        ..add(from.dx)
        ..add(from.dy)
        ..add(to.dx)
        ..add(to.dy);
      from = to;
    }
    // A contour left open is filled as if closed, by a side in pieces as short
    // as the others: a part of it may run through the fill.
    final back = (first - from).distance;
    if (back > 0) {
      final last = from;
      final count = (back / spacing).ceil();
      for (var k = 1; k <= count; k++) {
        final to = k == count ? first : Offset.lerp(last, first, k / count)!;
        pieces
          ..add(from.dx)
          ..add(from.dy)
          ..add(to.dx)
          ..add(to.dy);
        from = to;
      }
    }
  }
  // Where contours overlap, a piece of one runs through the fill of the
  // other: it is no edge of the body, and measured to it the glass would
  // show a rim along it. A piece is an edge only where the fill differs
  // on its two sides.
  final probe = math.min(step / 4, 0.5);
  final fill = _Fill(
    pieces,
    bounds,
    evenOdd: path.fillType == PathFillType.evenOdd,
  );
  final outline = <double>[];
  for (var s = 0; s < pieces.length; s += 4) {
    final dx = pieces[s + 2] - pieces[s];
    final dy = pieces[s + 3] - pieces[s + 1];
    final length = math.sqrt(dx * dx + dy * dy);
    if (length <= 0) continue;
    final middle = Offset(
      (pieces[s] + pieces[s + 2]) / 2,
      (pieces[s + 1] + pieces[s + 3]) / 2,
    );
    final across = Offset(-dy, dx) / length * probe;
    var edge =
        fill.holds(middle.dx + across.dx, middle.dy + across.dy) !=
        fill.holds(middle.dx - across.dx, middle.dy - across.dy);
    // A spike or a slit thinner than the probe looks alike on both sides of
    // its edges: a finer probe tells it from a piece within the fill, finer
    // than a piece follows a curve.
    for (final part in const [1 / 8, 1 / 64]) {
      if (edge) break;
      edge =
          path.contains(middle + across * part) !=
          path.contains(middle - across * part);
    }
    if (edge) outline.addAll(pieces.getRange(s, s + 4));
  }
  if (outline.isEmpty) return null;
  final edge = LiquidGlassField._straightened(outline);
  final origin = Offset(
    (bounds.left / step).floorToDouble() * step - margin * step,
    (bounds.top / step).floorToDouble() * step - margin * step,
  );
  final cols = ((bounds.right - origin.dx) / step).ceil() + margin + 1;
  final rows = ((bounds.bottom - origin.dy) / step).ceil() + margin + 1;
  final distance = Float64List(cols * rows);
  final inside = fill.nodes(origin, step, cols, rows);
  var deepest = 0.0;
  // A piece is nearest to a node of a block only if it is no farther from
  // the block's center than the center's nearest piece is, by the block's
  // width.
  final count = edge.length ~/ 4;
  final away = Float64List(count);
  final near = Int32List(count);
  for (var top = 0; top < rows; top += LiquidGlassField._block) {
    final bottom = math.min(top + LiquidGlassField._block, rows);
    for (var left = 0; left < cols; left += LiquidGlassField._block) {
      final right = math.min(left + LiquidGlassField._block, cols);
      final center = Offset(
        origin.dx + (left + right - 1) / 2 * step,
        origin.dy + (top + bottom - 1) / 2 * step,
      );
      final reach = Offset(
        (right - left - 1) / 2 * step,
        (bottom - top - 1) / 2 * step,
      ).distance;
      var closest = double.infinity;
      for (var k = 0; k < count; k++) {
        final d = LiquidGlassField._squaredDistance(
          edge,
          k * 4,
          center.dx,
          center.dy,
        );
        away[k] = d;
        if (d < closest) closest = d;
      }
      final farthest = math.sqrt(closest) + 2 * reach + step / 16;
      final limit = farthest * farthest;
      var nears = 0;
      for (var k = 0; k < count; k++) {
        if (away[k] <= limit) near[nears++] = k * 4;
      }
      for (var j = top; j < bottom; j++) {
        final y = origin.dy + j * step;
        for (var i = left; i < right; i++) {
          final x = origin.dx + i * step;
          var nearest = double.infinity;
          for (var n = 0; n < nears; n++) {
            final d = LiquidGlassField._squaredDistance(edge, near[n], x, y);
            if (d < nearest) nearest = d;
          }
          final d = math.sqrt(nearest);
          final node = j * cols + i;
          if (inside[node] == 0) {
            distance[node] = d;
            continue;
          }
          if (d > deepest) deepest = d;
          distance[node] = -d;
        }
      }
    }
  }
  // A body thinner than a step may hold no node, or some that lie on its edge
  // but for the rounding: the grid tells its thickness to half a step.
  deepest = math.max(deepest, math.min(step, bounds.shortestSide) / 2);
  final half = (thickness ?? deepest * 2) / 2;
  final samples = Float32List(cols * rows * 4);
  for (var j = 0; j < rows; j++) {
    final up = math.max(j - 1, 0);
    final down = math.min(j + 1, rows - 1);
    for (var i = 0; i < cols; i++) {
      final left = math.max(i - 1, 0);
      final right = math.min(i + 1, cols - 1);
      final at = (j * cols + i) * 4;
      samples[at] = distance[j * cols + i];
      samples[at + 1] =
          (distance[j * cols + right] - distance[j * cols + left]) /
          ((right - left) * step);
      samples[at + 2] =
          (distance[down * cols + i] - distance[up * cols + i]) /
          ((down - up) * step);
      samples[at + 3] = half;
    }
  }
  return LiquidGlassField(
    samples: samples,
    columns: cols,
    rows: rows,
    origin: origin,
    step: step,
    edge: path,
  );
}

// What the closed contours of [_pieces], x0 y0 x1 y1 each, fill.
//
// A path answers the same (Path.contains) by walking all of itself for each
// point: asked for every piece and node, that took most of the measuring of an
// outline of many points, as one part of the way between two others is.
final class _Fill {
  _Fill(this._pieces, Rect bounds, {required this._evenOdd})
    : _top = bounds.top,
      _tall = math.max(1, bounds.height / math.max(1, _pieces.length ~/ 4)) {
    // The pieces that cross each row of ground, one row after another.
    final count = (bounds.height / _tall).floor() + 1;
    final starts = _starts = Int32List(count + 1);
    int rowOf(double y) => ((y - _top) / _tall).floor().clamp(0, count - 1);
    void each(void Function(int row, int piece) visit) {
      for (var s = 0; s < _pieces.length; s += 4) {
        // A level piece crosses no line, and a side of them is one row.
        if (_pieces[s + 1] == _pieces[s + 3]) continue;
        final a = rowOf(_pieces[s + 1]);
        final b = rowOf(_pieces[s + 3]);
        for (var row = math.min(a, b); row <= math.max(a, b); row++) {
          visit(row, s);
        }
      }
    }

    each((row, _) => starts[row + 1]++);
    for (var row = 0; row < count; row++) {
      starts[row + 1] += starts[row];
    }
    final next = Int32List.sublistView(Int32List.fromList(starts), 0, count);
    final crossing = _crossing = Int32List(starts[count]);
    each((row, piece) => crossing[next[row]++] = piece);
  }

  final List<double> _pieces;
  final bool _evenOdd;
  final double _top;
  final double _tall;
  late final Int32List _starts;
  late final Int32List _crossing;

  // How far apart two crossings of one line may come out that are the same: the
  // way out and back of a contour that encloses nothing. A point on it, as a
  // node of the grid may be, has both on one side of it.
  static const double _same = 1e-7;

  // Which way the piece at [s] crosses the line at [y], 0 for not at all, and
  // where.
  @pragma('vm:prefer-inline')
  static (int, double) _crosses(List<double> pieces, int s, double y) {
    final y0 = pieces[s + 1];
    final y1 = pieces[s + 3];
    if ((y0 <= y) == (y1 <= y)) return (0, 0);
    final x0 = pieces[s];
    return (
      y1 > y0 ? 1 : -1,
      x0 + (pieces[s + 2] - x0) * ((y - y0) / (y1 - y0)),
    );
  }

  /// Whether the point ([x], [y]) is filled.
  bool holds(double x, double y) {
    final row = ((y - _top) / _tall).floor();
    if (row < 0 || row >= _starts.length - 1) return false;
    var winding = 0;
    for (var at = _starts[row]; at < _starts[row + 1]; at++) {
      final (turn, on) = _crosses(_pieces, _crossing[at], y);
      if (turn != 0 && on < x + _same) winding += turn;
    }
    return _evenOdd ? winding.isOdd : winding != 0;
  }

  /// 1 for each node of a grid of [cols] by [rows] that is filled, else 0,
  /// row by row.
  Uint8List nodes(Offset origin, double step, int cols, int rows) {
    final inside = Uint8List(cols * rows);
    // The turns of the row's crossings, each at the first node past it.
    final turns = Int32List(cols + 1);
    for (var j = 0; j < rows; j++) {
      final y = origin.dy + j * step;
      final row = ((y - _top) / _tall).floor();
      if (row < 0 || row >= _starts.length - 1) continue;
      turns.fillRange(0, turns.length, 0);
      for (var at = _starts[row]; at < _starts[row + 1]; at++) {
        final (turn, on) = _crosses(_pieces, _crossing[at], y);
        if (turn == 0) continue;
        final past = ((on - _same - origin.dx) / step).floor() + 1;
        turns[past.clamp(0, cols)] += turn;
      }
      var winding = 0;
      for (var i = 0; i < cols; i++) {
        winding += turns[i];
        if (_evenOdd ? winding.isOdd : winding != 0) inside[j * cols + i] = 1;
      }
    }
    return inside;
  }
}

/// What lies between the nodes of a [LiquidGlassField].
@internal
extension ReadField on LiquidGlassField {
  /// The four values of a node at ([x], [y]) in the field's coordinates,
  /// between the nodes as the glass shader reads them.
  (double, double, double, double) at(double x, double y) =>
      atNode((x - origin.dx) / step, (y - origin.dy) / step);

  /// The same at column [x] and row [y] of the grid, or at its edge past it.
  (double, double, double, double) atNode(double x, double y) {
    final gx = x.clamp(0.0, columns - 1.0);
    final gy = y.clamp(0.0, rows - 1.0);
    final column = math.min(gx.floor(), columns - 2);
    final row = math.min(gy.floor(), rows - 2);
    final fx = gx - column;
    final fy = gy - row;
    final corner = (row * columns + column) * 4;
    final below = corner + columns * 4;
    double value(int i) {
      final upper =
          samples[corner + i] +
          (samples[corner + 4 + i] - samples[corner + i]) * fx;
      final lower =
          samples[below + i] +
          (samples[below + 4 + i] - samples[below + i]) * fx;
      return upper + (lower - upper) * fy;
    }

    return (value(0), value(1), value(2), value(3));
  }
}
