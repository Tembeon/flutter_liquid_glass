import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:liquid_glass_renderer/src/painting/level_outline.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_shape.dart';
import 'package:liquid_glass_renderer/src/painting/rects.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';
import 'package:liquid_glass_renderer/src/painting/shape_distances.dart';
import 'package:liquid_glass_renderer/src/painting/shape_row.dart';
import 'package:vector_math/vector_math_64.dart' show Matrix4;

/// A [shape] at [size], its top left corner at the origin of coordinates that
/// [transform] takes to those of the shapes around it.
///
/// See also:
///
///  * [LiquidGlassFusion.of], which finds what such shapes run together into.
@immutable
final class LiquidGlassPlacedShape {
  /// Places [shape] at [size] by [transform], which only moves, scales and
  /// turns it within its plane.
  const LiquidGlassPlacedShape(
    this.shape, {
    required this.size,
    required this.transform,
  });

  /// The shape.
  final LiquidShape shape;

  /// The size it fills.
  final Size size;

  /// Where it lies.
  final Matrix4 transform;

  /// The box around the shape where it lies.
  Rect get bounds => MatrixUtils.transformRect(transform, _bounds);

  Rect get _bounds => switch (shape) {
    final LiquidPathShape path => path.bodyIn(size).bounds,
    _ => Offset.zero & size,
  };

  ShapeRow? _rowIn(double blend, {required bool first}) {
    final basis = shapeBasisOf(
      (point) => MatrixUtils.transformPoint(transform, point),
    );
    if (basis == null || size.isEmpty) return null;
    final body = switch (shape) {
      final LiquidPathShape path => path.bodyIn(size),
      _ => null,
    };
    final field = body?.fieldFusing(blend);
    if (body != null && field == null) return null;
    return ShapeRow.of(
      shape,
      size: size,
      center: MatrixUtils.transformPoint(transform, size.center(Offset.zero)),
      basis: basis,
      devicePixelRatio: 1,
      blend: blend,
      startsGroup: first,
      measured: field == null ? null : (field: field, bounds: body!.bounds),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LiquidGlassPlacedShape &&
      other.shape == shape &&
      other.size == size &&
      other.transform == transform;

  @override
  int get hashCode => Object.hash(shape, size, transform);

  @override
  String toString() => 'LiquidGlassPlacedShape($shape, $size, $transform)';
}

/// The body several shapes run together into, as glass of a
/// `LiquidGlassBlendGroup` draws them: its outline, and how much of it is each
/// shape's.
///
/// For a widget library that paints such a body itself, as `LiquidShape` and
/// `LiquidGlassSilhouette` are for one shape's.
@immutable
final class LiquidGlassFusion {
  LiquidGlassFusion._(this.members, this._distances, this._blend, this._bounds);

  /// The bodies [shapes] form, given in the order they are painted, where they
  /// come closer to each other than [blend]. A shape that stands clear of all
  /// the others is in none.
  static List<LiquidGlassFusion> of(
    List<LiquidGlassPlacedShape> shapes, {
    required double blend,
  }) {
    if (blend <= 0 || shapes.length < 2) return const [];
    final rows = <ShapeRow>[];
    final places = <int>[];
    for (final (place, shape) in shapes.indexed) {
      final row = shape._rowIn(blend, first: rows.isEmpty);
      if (row == null) continue;
      rows.add(row);
      places.add(place);
    }
    final boxes = [for (final row in rows) _boxOf(row)];
    final bodies = <List<int>>[];
    for (var i = 0; i < rows.length; i++) {
      final near = boxes[i].inflate(blend);
      final met = [
        for (final body in bodies)
          if (body.any((other) => meets(near, boxes[other]))) body,
      ];
      bodies
        ..removeWhere(met.contains)
        ..add([for (final body in met) ...body, i]..sort());
    }
    return [
      for (final body in bodies)
        if (body.length > 1)
          LiquidGlassFusion._(
            [for (final row in body) places[row]],
            ShapeDistances([for (final row in body) rows[row]]),
            blend,
            [for (final row in body) boxes[row]].reduce(
              (all, box) => all.expandToInclude(box),
            ),
          ),
    ];
  }

  static Rect _boxOf(ShapeRow row) {
    final [left, top, right, bottom] = row.box;
    return Rect.fromLTRB(left, top, right, bottom);
  }

  /// The shapes that form it, by their places in the list [of] was given.
  final List<int> members;

  /// The outline of the body, in the coordinates its shapes were placed in.
  ///
  /// It is traced as it is first read, which takes most of the time a fusion
  /// does: finding which shapes run together takes little.
  late final Path outline = _outlineOf(_distances, members, _blend, _bounds);

  final ShapeDistances _distances;
  final double _blend;
  final Rect _bounds;

  // How far apart the nodes lie an outline runs between, in logical pixels: it
  // then lies within a tenth of one from where the shapes put it. A body so
  // large that it would take more of them than this has them further apart, as
  // it is traced anew in every frame its shapes move against each other.
  static const double _step = 2;
  static const double _nodes = 20000;

  // The nodes of a block that is asked first whether the edge crosses it.
  static const int _block = 4;

  static Path _outlineOf(
    ShapeDistances distances,
    List<int> members,
    double blend,
    Rect bounds,
  ) {
    final all = [for (var i = 0; i < members.length; i++) i];
    // What fusing adds past the shapes at most, where all of them meet.
    var swell = 0.0;
    for (var i = 1; i < members.length; i++) {
      final bite = blend - swell;
      swell += bite * bite * smoothUnionDepth / blend;
    }
    final area = bounds.inflate(swell);
    final step = math.max(_step, math.sqrt(area.width * area.height / _nodes));
    final columns = (area.width / step).ceil() + 5;
    final rows = (area.height / step).ceil() + 5;
    final origin = area.topLeft - Offset(2 * step, 2 * step);
    final values = Float64List(columns * rows);
    // Half a block's diagonal, and the way to the nodes beside it, which the
    // edge would be drawn between: no shape's distance changes faster.
    final slack = (_block * math.sqrt1_2 + 1) * step;
    for (var top = 0; top < rows; top += _block) {
      final bottom = math.min(top + _block, rows);
      for (var left = 0; left < columns; left += _block) {
        final right = math.min(left + _block, columns);
        final x = origin.dx + (left + _block / 2) * step;
        final y = origin.dy + (top + _block / 2) * step;
        var near = double.infinity;
        for (final shape in all) {
          near = math.min(near, distances.distanceTo(shape, x, y));
        }
        final clear = near > slack + swell || near < -slack;
        for (var row = top; row < bottom; row++) {
          for (var column = left; column < right; column++) {
            if (!clear) {
              distances.sampleUnion(
                all,
                origin.dx + column * step,
                origin.dy + row * step,
                blend,
              );
            }
            values[row * columns + column] = clear ? near : distances.distance;
          }
        }
      }
    }
    return levelOutline(
      values,
      columns: columns,
      rows: rows,
      origin: origin,
      step: step,
    );
  }

  /// Paints the ground of the body, and everything around it, in [colors], one
  /// for each of its [members]: each where the glass is that shape's, mixed
  /// where it is of several.
  ///
  /// It is painted by [blendMode] over what [canvas] holds, so that a layer
  /// that holds the body, its rim or its shadow takes its colors with
  /// [BlendMode.srcIn].
  void paintColors(
    Canvas canvas,
    List<Color> colors, {
    BlendMode blendMode = BlendMode.srcOver,
  }) {
    assert(
      colors.length == members.length,
      'A fusion of ${members.length} shapes takes as many colors, not '
      '${colors.length}.',
    );
    final (:positions, :shares, :indices) = _shares;
    final nodes = positions.length ~/ 2;
    final painted = Int32List(nodes);
    for (var node = 0; node < nodes; node++) {
      var a = 0.0;
      var r = 0.0;
      var g = 0.0;
      var b = 0.0;
      for (final (i, color) in colors.indexed) {
        final share = shares[node * colors.length + i] * color.a;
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

  // The shares give way to each other over twice the blend, in a straight line
  // between two parallel edges.
  static const double _nodesInBlend = 8;
  static const int _mostColored = 4000;

  // The outer nodes stand for all that lies past them.
  static const double _beyond = 1000;

  late final ({Float32List positions, Float64List shares, Uint16List indices})
  _shares = () {
    final area = _bounds.inflate(_blend);
    final step = math.max(
      math.max(_blend / _nodesInBlend, _step),
      math.sqrt(area.width * area.height / _mostColored),
    );
    final columns = (area.width / step).ceil() + 1;
    final rows = (area.height / step).ceil() + 1;
    final all = [for (var i = 0; i < members.length; i++) i];
    final positions = Float32List(columns * rows * 2);
    final shares = Float64List(columns * rows * all.length);
    double past(int at, int count) => at == 0
        ? -_beyond
        : at == count - 1
        ? _beyond
        : 0;
    for (var row = 0, node = 0; row < rows; row++) {
      final y = area.top + row * step;
      for (var column = 0; column < columns; column++, node++) {
        final x = area.left + column * step;
        _distances.sampleUnion(
          all,
          x,
          y,
          _blend,
          shares: shares,
          sharesAt: node * all.length,
        );
        positions[node * 2] = x + past(column, columns);
        positions[node * 2 + 1] = y + past(row, rows);
      }
    }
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
    return (positions: positions, shares: shares, indices: indices);
  }();
}
