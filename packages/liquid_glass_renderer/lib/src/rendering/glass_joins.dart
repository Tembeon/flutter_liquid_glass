import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/src/painting/color_mesh.dart';
import 'package:liquid_glass_renderer/src/painting/level_outline.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_field.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_shape.dart';
import 'package:liquid_glass_renderer/src/painting/rects.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';
import 'package:liquid_glass_renderer/src/painting/shape_distances.dart';
import 'package:liquid_glass_renderer/src/rendering/appearance.dart';
import 'package:liquid_glass_renderer/src/rendering/frame_shapes.dart';
import 'package:liquid_glass_renderer/src/rendering/render_liquid_glass_geometry.dart';
import 'package:liquid_glass_renderer/src/rendering/shape_cut.dart';
import 'package:liquid_glass_renderer/src/rendering/shape_set.dart';

export 'package:liquid_glass_renderer/painting.dart'
    show LiquidGlassFusion, LiquidGlassPlacedShape;

/// Where shapes of one blend group run together, for glass that draws each
/// shape by itself: in [rect] the shapes of [members] are one body, which
/// [field] measures, and everywhere else each of them is as it is alone.
///
/// Fake glass draws from no geometry atlas, and a shape alone costs it least
/// where the shader works its outline out. So it samples only what no shape
/// can draw: the neck between two that are close, and what they share where
/// they overlap.
@internal
final class GlassJoin {
  GlassJoin._({
    required this.members,
    required this.rect,
    required this.field,
    required this.looks,
    required this._mixes,
  });

  /// The shapes that meet here, by their places in [FrameShapes.drawn].
  final List<int> members;

  /// What the join draws, in the layer's coordinates.
  final Rect rect;

  /// The body the shapes form, over [rect] and a margin around it. Its edge
  /// closes in that margin.
  final LiquidGlassField field;

  /// The looks of the shapes that meet, each once.
  final List<JoinLook> looks;

  // Across how much of the glass, in logical pixels, its looks mix.
  final double _mixes;

  /// The outline of what [worn], some of its [looks], draw of the body [grown]
  /// past its edge, over the [field] and so past [rect].
  ///
  /// Each look draws its [JoinLook.cell], and two that lie side by side both
  /// draw where they meet. With [apart] no ground is of two of them.
  ///
  /// The field holds the grown edge as far as the join was found for glass that
  /// draws so far out ([GlassJoins.update]).
  Path outlineOf(
    Iterable<JoinLook> worn, {
    double grown = 0,
    bool apart = false,
  }) {
    final whole = worn.length == looks.length;
    if (grown == 0 && whole) return field.edge;
    final outline = Path();
    if (worn.isEmpty) return outline;
    if (grown == 0 && !apart) {
      for (final look in worn) {
        outline.addPath(look.cell, Offset.zero);
      }
      return outline;
    }
    final LiquidGlassField(:samples, :columns, :rows, :origin, :step) = field;
    final levels = Float64List(columns * rows);
    for (var node = 0; node < levels.length; node++) {
      levels[node] = samples[node * 4] - grown;
    }
    Path trace(Float64List values) => levelOutline(
      values,
      columns: columns,
      rows: rows,
      origin: origin,
      step: step,
    );
    if (whole) return trace(levels);
    final shares = [for (final look in looks) look.shares!];
    for (final look in worn) {
      outline.addPath(
        trace(
          _cellOf(looks.indexOf(look), shares, levels, _mixes, apart: apart),
        ),
        Offset.zero,
      );
    }
    return outline;
  }

  /// Paints what lies in the body with the colors of its [looks], mixed where
  /// the glass is of several.
  void paintColors(Canvas canvas, List<Color> colors) {
    final LiquidGlassField(:columns, :rows, :origin, :step) = field;
    final positions = Float32List(columns * rows * 2);
    for (var node = 0; node < columns * rows; node++) {
      positions[node * 2] = origin.dx + node % columns * step;
      positions[node * 2 + 1] = origin.dy + node ~/ columns * step;
    }
    paintColorMesh(
      canvas,
      positions: positions,
      indices: gridTriangles(columns, rows),
      colors: colors,
      shareOf: (node, look) => looks[look].shares?[node] ?? 1,
    );
  }

  GlassJoin _moved(Offset by, int places) {
    if (by == Offset.zero && places == 0) return this;
    final edge = field.edge.shift(by);
    return GlassJoin._(
      members: [for (final member in members) member + places],
      rect: rect.shift(by),
      field: LiquidGlassField(
        samples: field.samples,
        columns: field.columns,
        rows: field.rows,
        origin: field.origin + by,
        step: field.step,
        edge: edge,
      ),
      looks: [
        for (final look in looks)
          JoinLook._(
            [for (final member in look.members) member + places],
            shares: look.shares,
            cell: look.shares == null ? edge : look.cell.shift(by),
          ),
      ],
      mixes: _mixes,
    );
  }
}

/// A look some of the shapes of a [GlassJoin] wear.
@internal
final class JoinLook {
  JoinLook._(this.members, {required this.shares, required this.cell});

  /// The shapes that wear it, by their places in [FrameShapes.drawn].
  final List<int> members;

  /// How much of the glass at each node of the join's field wears it, or null
  /// where all of it does.
  final Float32List? shares;

  /// The part of the body where most of the glass wears it, and half a pixel
  /// more.
  final Path cell;
}

/// The [GlassJoin]s of the shapes a layer draws, kept while the shapes of a
/// group hold still or move as one.
@internal
final class GlassJoins {
  Map<RenderLiquidGlassGeometry, _Group> _groups = const {};

  /// Every join of the shapes [update] was last given.
  List<GlassJoin> get all => _all;
  List<GlassJoin> _all = const [];

  /// Groups sampled for joins since this was last cleared: neither held still
  /// nor moved as one.
  @visibleForTesting
  static int debugSampled = 0;

  /// Finds the joins of [drawn], whose glass draws [outset] past its edge.
  void update(List<FrameShape> drawn, {required double outset}) {
    final groups = <RenderLiquidGlassGeometry, _Group>{};
    final all = <GlassJoin>[];
    for (var first = 0; first < drawn.length;) {
      final committed = drawn[first].committed;
      var end = first + 1;
      while (end < drawn.length && identical(drawn[end].committed, committed)) {
        end++;
      }
      if (committed.source.isContainer && end - first > 1) {
        final shapes = drawn.sublist(first, end);
        final held = _groups[committed.source];
        final group =
            held?.follow(shapes, first: first, outset: outset) ??
            _Group.of(shapes, first: first, outset: outset);
        groups[committed.source] = group;
        all.addAll(group.joins);
      }
      first = end;
    }
    _groups = groups;
    _all = all;
  }

  /// Forgets every join.
  void clear() {
    _groups = const {};
    _all = const [];
  }
}

typedef _Outline = ({
  LiquidShape shape,
  Size size,
  Matrix4 toLayer,
  RRect? cut,
  int look,
});

// The joins of one blend group, as [_sampled] where its shapes lay then and
// as [joins] where they lie now.
final class _Group {
  _Group._(
    this._outlines,
    this._blend,
    this._outset,
    this._first,
    this._sampled, {
    List<GlassJoin>? joins,
  }) : joins = joins ?? _sampled;

  factory _Group.of(
    List<FrameShape> shapes, {
    required int first,
    required double outset,
  }) {
    if (!kReleaseMode) GlassJoins.debugSampled++;
    final blend = shapes.first.committed.cache.blend;
    final outlines = _outlinesOf(shapes);
    return _Group._(
      outlines,
      blend,
      outset,
      first,
      _joinsOf(shapes, outlines, first: first, blend: blend, outset: outset),
    );
  }

  final List<_Outline> _outlines;
  final double _blend;
  final double _outset;
  final int _first;
  final List<GlassJoin> _sampled;
  final List<GlassJoin> joins;

  // This group where [shapes] are its own, moved as one, else null.
  _Group? follow(
    List<FrameShape> shapes, {
    required int first,
    required double outset,
  }) {
    if (shapes.length != _outlines.length ||
        shapes.first.committed.cache.blend != _blend ||
        outset != _outset) {
      return null;
    }
    Offset? by;
    for (final (i, now) in _outlinesOf(shapes).indexed) {
      final was = _outlines[i];
      if (now.shape != was.shape ||
          now.size != was.size ||
          now.look != was.look) {
        return null;
      }
      final a = was.toLayer.storage;
      final b = now.toLayer.storage;
      for (var at = 0; at < 16; at++) {
        if (at != 12 && at != 13 && a[at] != b[at]) return null;
      }
      final moved = Offset(b[12] - a[12], b[13] - a[13]);
      by ??= moved;
      final off = moved - by;
      if (off.dx.abs() > moveSlack || off.dy.abs() > moveSlack) return null;
      if (!isShapeCutMoved(now.cut, was.cut, by)) return null;
    }
    return _Group._(
      _outlines,
      _blend,
      _outset,
      _first,
      _sampled,
      joins: [for (final join in _sampled) join._moved(by!, first - _first)],
    );
  }
}

// The outlines of [shapes], each with the first of them that wears its look.
List<_Outline> _outlinesOf(List<FrameShape> shapes) {
  final looks = <WornAppearance, int>{};
  return [
    for (final (i, FrameShape(:shape, :toLayer, :cut)) in shapes.indexed)
      (
        shape: shape.shape,
        size: shape.renderObject.paintSize,
        toLayer: toLayer,
        cut: cut,
        look: looks.putIfAbsent(shape.appearance, () => i),
      ),
  ];
}

typedef _Meeting = ({Rect rect, List<int> members});

List<GlassJoin> _joinsOf(
  List<FrameShape> shapes,
  List<_Outline> outlines, {
  required int first,
  required double blend,
  required double outset,
}) {
  final boxes = [for (final shape in shapes) shape.boundsInLayer];
  ShapeDistances? distances;
  final meetings = <_Meeting>[];
  for (var a = 0; a < shapes.length; a++) {
    for (var b = a + 1; b < shapes.length; b++) {
      if (!meets(boxes[a].inflate(math.max(blend, outset)), boxes[b])) continue;
      distances ??= ShapeDistances(
        ShapeSet.encode(shapes, devicePixelRatio: 1).rows,
      );
      final rect = _meetingOf(
        distances,
        a,
        b,
        boxes[a],
        boxes[b],
        blend: blend,
        outset: outset,
        mixed: outlines[a].look != outlines[b].look,
      );
      if (rect != null) _add(meetings, (rect: rect, members: [a, b]));
    }
  }
  // A shape cut off runs together with none: there each draws by itself.
  Rect shown(Rect rect, List<int> members) => [
    for (final member in members) ?outlines[member].cut?.outerRect,
  ].fold(rect, (rect, cut) => rect.intersect(cut));

  return [
    for (final (rect: whole, :members) in meetings)
      if (shown(whole, members) case final rect when !rect.isEmpty)
        _joinOf(
          distances!,
          outlines,
          rect,
          members,
          first: first,
          blend: blend,
          half: [
            for (final member in members) shapes[member].restingShortSide / 2,
          ].reduce(math.min),
        ),
  ];
}

// Joins [meeting] to those of [meetings] it shares any ground with.
void _add(List<_Meeting> meetings, _Meeting meeting) {
  var (:rect, :members) = meeting;
  for (var i = meetings.length - 1; i >= 0; i--) {
    if (!meets(meetings[i].rect, rect)) continue;
    final other = meetings.removeAt(i);
    rect = rect.expandToInclude(other.rect);
    members = {...members, ...other.members}.toList()..sort();
    i = meetings.length;
  }
  meetings.add((rect: rect, members: members));
}

// How far apart the points lie at which two shapes are asked whether they
// meet, and how many are asked about at most.
const double _probe = 8;
const int _probes = 1024;

// What fusing adds to a shape and no one sees, in logical pixels.
const double _unseen = 0.02;

// The box around where shapes [a] and [b] are not drawn as each is alone:
// where their union takes both in, where both draw, and, where they are
// [mixed] of two looks, wherever the body has some of both.
Rect? _meetingOf(
  ShapeDistances distances,
  int a,
  int b,
  Rect boxA,
  Rect boxB, {
  required double blend,
  required double outset,
  required bool mixed,
}) {
  final reach = outset + blend * smoothUnionDepth;
  final ground = boxA
      .inflate(reach + blend)
      .intersect(boxB.inflate(reach + blend));
  if (ground.isEmpty) return null;
  final step = math.max(
    _probe,
    math.sqrt(ground.width * ground.height / _probes),
  );
  // Neither distance changes faster than the way between two points.
  final slack = step * math.sqrt1_2;
  // How far apart the distances may be for the union to take both in follows
  // how the shapes turn there, and is seldom the whole blend. Asked of the
  // union itself, the box is about half as large; a blend of a few probes
  // leaves no strip between them that it fuses.
  final asked = !mixed && blend >= 2 * step;
  final pair = [a, b];
  final columns = (ground.width / step).ceil();
  final rows = (ground.height / step).ceil();
  var (left, top, right, bottom) = (columns, rows, -1, -1);
  for (var row = 0; row < rows; row++) {
    final y = ground.top + (row + 0.5) * step;
    for (var column = 0; column < columns; column++) {
      final x = ground.left + (column + 0.5) * step;
      final toA = distances.distanceTo(a, x, y);
      final toB = distances.distanceTo(b, x, y);
      final near = math.min(toA, toB) - slack;
      final far = math.max(toA, toB) - slack;
      var around = 0;
      if (far >= outset) {
        if (near >= reach || far - near >= blend + 2 * slack) continue;
        if (asked) {
          distances.sampleUnion(pair, x, y, blend);
          if (near + slack - distances.distance < _unseen) continue;
          around = 1;
        }
      }
      left = math.min(left, column - around);
      top = math.min(top, row - around);
      right = math.max(right, column + around);
      bottom = math.max(bottom, row + around);
    }
  }
  if (right < 0) return null;
  return Rect.fromLTRB(
    ground.left + left * step,
    ground.top + top * step,
    ground.left + (right + 1) * step,
    ground.top + (bottom + 1) * step,
  ).intersect(ground);
}

// The nodes a join's field has at most, and how far apart they lie in logical
// pixels where they are fewer: closer where a small blend leaves a crease, and
// in glass so small that its corners turn in a few of them. Shapes that move
// against each other are sampled anew every frame, so they are as few as keep
// the outline within a tenth of a pixel or so of where the shapes put it.
const double _nodes = 4000;
const double _step = 3;
const double _creasedStep = 2;
const double _creasing = 10;
const double _stepsInHalf = 8;

GlassJoin _joinOf(
  ShapeDistances distances,
  List<_Outline> outlines,
  Rect rect,
  List<int> members, {
  required int first,
  required double blend,
  required double half,
}) {
  final step = math.max(
    math.min(
      blend < _creasing ? _creasedStep : _step,
      math.max(half / _stepsInHalf, 0.1),
    ),
    math.sqrt(rect.width * rect.height / _nodes),
  );
  // The outline closes between the outer nodes and halfway from the next to
  // those after them, past what a rect grown to whole device pixels shows.
  final margin = (1.5 + 1 / step).ceil();
  final columns = (rect.width / step).ceil() + 1 + 2 * margin;
  final rows = (rect.height / step).ceil() + 1 + 2 * margin;
  final origin = rect.topLeft - Offset(margin * step, margin * step);

  final looks = <int, List<int>>{};
  for (final (at, member) in members.indexed) {
    (looks[outlines[member].look] ??= []).add(at);
  }
  final mixed = looks.length > 1;
  final each = mixed ? Float64List(members.length) : null;
  final shares = [
    if (mixed)
      for (final _ in looks.values) Float32List(columns * rows),
  ];

  final samples = Float32List(columns * rows * 4);
  final levels = Float64List(columns * rows);
  for (var row = 0, node = 0; row < rows; row++) {
    final y = origin.dy + row * step;
    for (var column = 0; column < columns; column++, node++) {
      distances.sampleUnion(
        members,
        origin.dx + column * step,
        y,
        blend,
        shares: each,
      );
      final at = node * 4;
      samples[at] = levels[node] = distances.distance;
      samples[at + 1] = distances.opticalX;
      samples[at + 2] = distances.opticalY;
      samples[at + 3] = half;
      if (each == null) continue;
      for (final (look, wearers) in looks.values.indexed) {
        var share = 0.0;
        for (final wearer in wearers) {
          share += each[wearer];
        }
        shares[look][node] = share;
      }
    }
  }
  Path outline(Float64List values) => levelOutline(
    values,
    columns: columns,
    rows: rows,
    origin: origin,
    step: step,
  );
  final edge = outline(levels);
  final mixes = math.max(blend, step);
  return GlassJoin._(
    members: [for (final member in members) member + first],
    rect: rect,
    field: LiquidGlassField(
      samples: samples,
      columns: columns,
      rows: rows,
      origin: origin,
      step: step,
      edge: edge,
    ),
    looks: [
      for (final (look, wearers) in looks.values.indexed)
        JoinLook._(
          [for (final wearer in wearers) members[wearer] + first],
          shares: mixed ? shares[look] : null,
          cell: mixed ? outline(_cellOf(look, shares, levels, mixes)) : edge,
        ),
    ],
    mixes: mixes,
  );
}

// How far each node lies outside the part of the body where [look] has the
// most of the glass, of the looks that have [shares] of it and give way to
// each other across [blend], and half a pixel more; [levels] is how far it lies
// outside the body. With [apart] it is that part alone, and where two have as
// much, over all of an edge they share it may be, the first has it.
Float64List _cellOf(
  int look,
  List<Float32List> shares,
  Float64List levels,
  double blend, {
  bool apart = false,
}) {
  final cell = Float64List.fromList(levels);
  for (var other = 0; other < shares.length; other++) {
    if (other == look) continue;
    final reach = apart && other < look ? -_even : (apart ? _even : 0.5);
    for (var node = 0; node < cell.length; node++) {
      final lead = shares[other][node] - shares[look][node];
      cell[node] = math.max(cell[node], lead * blend / 2 - reach);
    }
  }
  return cell;
}

// How much nearer than another shape, in logical pixels, one still counts as
// no nearer.
const double _even = 0.25;
