import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:liquid_glass_renderer/painting.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';
import 'package:liquid_glass_renderer/src/painting/squircle_corners.dart';
import 'package:liquid_glass_renderer/src/painting/squircle_corners_field.dart';
import 'package:liquid_glass_renderer/src/rendering/full_glass.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_joins.dart';

/// The node image fake glass shades a field body from
/// (fake_glass_field_surface.frag): one texel per node of a
/// [LiquidGlassField] at its top left, the outer nodes repeated past them.
/// Its alpha holds the share of the glass a draw from it has.
final class FakeGlassFieldImage {
  /// Creates a holder whose images measure whole multiples of [grain]: 1 on
  /// Impeller. Skia on the web draws every image on one canvas, and resizing
  /// it for the grid of each frame of a body that grows takes more than
  /// drawing on it (measured in Chromium: half of the image's time).
  FakeGlassFieldImage({int? grain})
    : _grain = grain ?? (FullGlass.shaderFilters ? 1 : 64);

  final int _grain;
  Float32List? _samples;
  Float32List? _shares;
  int _cols = 0;
  int _rows = 0;
  ui.Image? _image;

  /// The node image of [field], for a draw of as much of the glass as
  /// [shares] gives at each node, or of all of it.
  ui.Image of(LiquidGlassField field, {Float32List? shares}) {
    final held = _image;
    if (held != null &&
        identical(_samples, field.samples) &&
        identical(_shares, shares) &&
        _cols == field.columns &&
        _rows == field.rows) {
      return held;
    }
    held?.dispose();
    _samples = field.samples;
    _shares = shares;
    _cols = field.columns;
    _rows = field.rows;
    return _image = _drawNodes([
      (
        colors: _nodeColors(_fieldColors(field), shares),
        columns: field.columns,
        rows: field.rows,
      ),
    ], grain: _grain);
  }

  /// Releases the image it holds.
  void dispose() {
    _image?.dispose();
    _image = null;
    _samples = null;
    _shares = null;
  }
}

/// What fake glass draws one shape from that its surface shader does not know:
/// a field of the shape and the node image of it.
final class FakeGlassShapeNodes {
  final FakeGlassFieldImage _image = FakeGlassFieldImage();
  SquircleCorners? _corners;
  LiquidGlassField? _measured;

  /// Of a shape that [field] was measured of.
  ({LiquidGlassField field, ui.Image nodes}) ofField(LiquidGlassField field) =>
      (field: field, nodes: _image.of(field));

  /// Of a squircle with [corners], measured where they are not those it was
  /// asked for last.
  ({LiquidGlassField field, ui.Image nodes}) ofCorners(
    SquircleCorners corners,
  ) {
    if (_corners != corners) _measured = null;
    _corners = corners;
    return ofField(_measured ??= corners.measuredField());
  }

  /// Releases what it holds.
  void dispose() {
    _image.dispose();
    _corners = null;
    _measured = null;
  }
}

/// Where the nodes of a field lie: in `image`, from its row `top` down.
typedef FakeGlassNodes = ({ui.Image image, int top});

/// The nodes fake glass shades one look of a [GlassJoin] from: as much of the
/// glass as wears it, and as much as its face has to cover for that once the
/// looks painted after it lie over it.
typedef FakeGlassJoinNodes = ({FakeGlassNodes face, FakeGlassNodes edges});

/// The nodes of every [GlassJoin] a layer draws, below one another in one
/// image: shapes that move against each other have theirs drawn every frame,
/// and an image costs the GPU a pass of its own however small it is.
final class FakeGlassJoinImages {
  // More rows than this start another image: a GPU takes one of 4096 at least.
  static const _mostRows = 4096;

  final int _grain = FullGlass.shaderFilters ? 1 : 64;
  List<ui.Image> _images = const [];
  List<Float32List> _samples = const [];
  List<List<double>> _coverages = const [];
  List<List<FakeGlassJoinNodes>> _nodes = const [];

  /// The nodes of the looks of each of [joins], in their order, whose faces
  /// cover what lies under them by [coverages].
  List<List<FakeGlassJoinNodes>> of(
    List<GlassJoin> joins,
    List<List<double>> coverages,
  ) {
    if (_holds(joins, coverages)) return _nodes;
    dispose();
    final sheets = <List<_Nodes>>[];
    final places = <({int sheet, int top})>[];
    var top = 0;
    int place(_Nodes nodes) {
      if (sheets.isEmpty || top + nodes.rows > _mostRows) {
        sheets.add([]);
        top = 0;
      }
      sheets.last.add(nodes);
      places.add((sheet: sheets.length - 1, top: top));
      top += nodes.rows + _between;
      return places.length - 1;
    }

    final looks = [
      for (final (i, join) in joins.indexed)
        () {
          final GlassJoin(:field, :looks) = join;
          final colors = _fieldColors(field);
          int placeOf(Float32List? shares) => place((
            colors: _nodeColors(colors, shares),
            columns: field.columns,
            rows: field.rows,
          ));
          final faces = _sharesOfFaces(join, coverages[i]);
          return [
            for (final (at, JoinLook(:shares)) in looks.indexed)
              () {
                final edges = placeOf(shares);
                final face = identical(faces[at], shares)
                    ? edges
                    : placeOf(faces[at]);
                return (face: face, edges: edges);
              }(),
          ];
        }(),
    ];
    _images = [for (final sheet in sheets) _drawNodes(sheet, grain: _grain)];
    _samples = [for (final join in joins) join.field.samples];
    _coverages = coverages;
    FakeGlassNodes nodesAt(int place) =>
        (image: _images[places[place].sheet], top: places[place].top);
    return _nodes = [
      for (final join in looks)
        [
          for (final (:face, :edges) in join)
            (face: nodesAt(face), edges: nodesAt(edges)),
        ],
    ];
  }

  // A join that moved has the samples it had.
  bool _holds(List<GlassJoin> joins, List<List<double>> coverages) {
    if (joins.length != _samples.length) return false;
    for (final (i, join) in joins.indexed) {
      if (!identical(join.field.samples, _samples[i]) ||
          !listEquals(coverages[i], _coverages[i])) {
        return false;
      }
    }
    return true;
  }

  /// Releases the images it holds.
  void dispose() {
    for (final image in _images) {
      image.dispose();
    }
    _images = const [];
    _samples = const [];
    _coverages = const [];
    _nodes = const [];
  }
}

// How much each look of [join] paints of its face: a later one covers what
// is under it by its share times its coverage, so an earlier one is painted
// stronger by as much, and each shows by the share it has.
List<Float32List?> _sharesOfFaces(GlassJoin join, List<double> coverages) {
  final looks = join.looks;
  final faces = List<Float32List?>.filled(looks.length, null);
  Float64List? left;
  for (var i = looks.length - 1; i >= 0; i--) {
    final shares = looks[i].shares;
    if (shares == null) continue;
    final under = left;
    if (under == null) {
      faces[i] = shares;
    } else {
      final face = faces[i] = Float32List(shares.length);
      for (var node = 0; node < face.length; node++) {
        if (under[node] <= 1e-6) continue;
        face[node] = math.min(shares[node] / under[node], 1);
      }
    }
    if (coverages[i] <= 0) continue;
    left ??= Float64List(shares.length)..fillRange(0, shares.length, 1);
    for (var node = 0; node < shares.length; node++) {
      left[node] -= coverages[i] * shares[node];
    }
  }
  return faces;
}

// Vertices one Uint16 index list reaches.
const _indexedVertices = 1 << 16;

// The colors of a field's nodes, row by row.
typedef _Nodes = ({Int32List colors, int columns, int rows});

// Between the nodes of two fields in one image: the half a texel each is drawn
// past its own ends in the middle of it.
const _between = 1;

// An image of [sheet], one below the other, that measures whole multiples of
// [grain].
ui.Image _drawNodes(List<_Nodes> sheet, {required int grain}) {
  int whole(int nodes) => (nodes / grain).ceil() * grain;
  final width = whole(
    [for (final nodes in sheet) nodes.columns].reduce(math.max),
  );
  final height = whole(
    sheet.fold(-_between, (rows, nodes) => rows + nodes.rows + _between),
  );
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  var top = 0;
  for (final (i, nodes) in sheet.indexed) {
    _drawMesh(
      canvas,
      nodes,
      top: top,
      width: width,
      height: i == sheet.length - 1 ? height - top : nodes.rows,
    );
    top += nodes.rows + _between;
  }
  final picture = recorder.endRecording();
  final image = picture.toImageSync(width, height);
  picture.dispose();
  return image;
}

// Draws [nodes] over [width] and [height] from the row [top] down.
void _drawMesh(
  ui.Canvas canvas,
  _Nodes nodes, {
  required int top,
  required int width,
  required int height,
}) {
  final (:colors, columns: cols, :rows) = nodes;
  // A ring of vertices half a texel outside the image repeats the outer
  // nodes, across what the image is larger than the field by, so every
  // texel's center lies inside the mesh, a node's on its own vertex,
  // whichever edges the rasterizer counts as inside.
  final across = cols + 2;
  final down = rows + 2;
  final bandRows = _indexedVertices ~/ across;
  assert(bandRows >= 2, 'A field $cols nodes wide is too wide to draw.');
  final paint = ui.Paint()..blendMode = ui.BlendMode.src;
  for (var first = 0; first < down - 1; first += bandRows - 1) {
    final last = math.min(first + bandRows - 1, down - 1);
    final count = (last - first + 1) * across;
    final positions = Float32List(count * 2);
    final vertexColors = Int32List(count);
    for (var b = first; b <= last; b++) {
      final node = (b - 1).clamp(0, rows - 1) * cols;
      for (var a = 0; a < across; a++) {
        final at = (b - first) * across + a;
        positions[at * 2] = (a > cols ? width + 1 : a) - 0.5;
        positions[at * 2 + 1] = top + (b > rows ? height + 1 : b) - 0.5;
        vertexColors[at] = colors[node + (a - 1).clamp(0, cols - 1)];
      }
    }
    final indices = Uint16List((last - first) * (across - 1) * 6);
    var at = 0;
    for (var b = 0; b < last - first; b++) {
      for (var a = 0; a < across - 1; a++) {
        final corner = b * across + a;
        indices
          ..[at++] = corner
          ..[at++] = corner + 1
          ..[at++] = corner + across
          ..[at++] = corner + 1
          ..[at++] = corner + across + 1
          ..[at++] = corner + across;
      }
    }
    final vertices = ui.Vertices.raw(
      ui.VertexMode.triangles,
      positions,
      colors: vertexColors,
      indices: indices,
    );
    // The vertices' own colors: the paint's color is the source of the
    // blend, the vertices' the destination.
    canvas.drawVertices(vertices, ui.BlendMode.dst, paint);
    vertices.dispose();
  }
}

// Each node's distance, and the direction of the field's own gradient,
// which an owner turns near a corner as real glass reads it, with no alpha.
Int32List _fieldColors(LiquidGlassField field) {
  final LiquidGlassField(:samples, :columns, :rows) = field;
  int channel(double value) => (value.clamp(0.0, 1.0) * 255).round();
  const span = fakeFieldInside + fakeFieldOutside;
  final colors = Int32List(columns * rows);
  for (var node = 0; node < colors.length; node++) {
    final at = node * 4;
    final gx = samples[at + 1];
    final gy = samples[at + 2];
    final length = math.sqrt(gx * gx + gy * gy);
    final (nx, ny) = length > 1e-9 ? (gx / length, gy / length) : (0.0, 0.0);
    colors[node] =
        channel((samples[at] + fakeFieldInside) / span) << 16 |
        channel(nx * 0.5 + 0.5) << 8 |
        channel(ny * 0.5 + 0.5);
  }
  return colors;
}

// [colors] with the share of the glass each node has as its alpha.
Int32List _nodeColors(Int32List colors, Float32List? shares) {
  final nodes = Int32List(colors.length);
  for (var node = 0; node < nodes.length; node++) {
    final share = shares == null
        ? 255
        : (fakeFieldShareFloor + shares[node] * (255 - fakeFieldShareFloor))
              .round();
    nodes[node] = share << 24 | colors[node];
  }
  return nodes;
}
