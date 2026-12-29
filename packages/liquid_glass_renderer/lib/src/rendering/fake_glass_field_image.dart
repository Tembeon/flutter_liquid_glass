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
    return _image = _drawNodes(
      field,
      shares,
      width: _whole(field.columns),
      height: _whole(field.rows),
    );
  }

  int _whole(int nodes) => (nodes / _grain).ceil() * _grain;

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

/// The node images fake glass shades a [GlassJoin] from, two a look: as much
/// of the glass as wears it, and as much as its face has to cover for that
/// once the looks painted after it lie over it.
final class FakeGlassJoinImages {
  final List<FakeGlassFieldImage> _edges = [];
  final List<FakeGlassFieldImage> _faces = [];
  GlassJoin? _join;
  List<double> _coverages = const [];
  List<Float32List?> _faceShares = const [];

  /// The images of the looks of [join], in their order, whose faces cover
  /// what lies under them by [coverages].
  List<({ui.Image face, ui.Image edges})> of(
    GlassJoin join,
    List<double> coverages,
  ) {
    final looks = join.looks;
    if (!identical(_join?.field.samples, join.field.samples) ||
        !listEquals(_coverages, coverages)) {
      _faceShares = _sharesOfFaces(join, coverages);
      _coverages = coverages;
    }
    _join = join;
    _fit(_edges, looks.length);
    _fit(_faces, looks.length);
    return [
      for (final (i, JoinLook(:shares)) in looks.indexed)
        () {
          final edges = _edges[i].of(join.field, shares: shares);
          final face = _faceShares[i];
          return (
            face: identical(face, shares)
                ? edges
                : _faces[i].of(join.field, shares: face),
            edges: edges,
          );
        }(),
    ];
  }

  static void _fit(List<FakeGlassFieldImage> images, int count) {
    while (images.length > count) {
      images.removeLast().dispose();
    }
    while (images.length < count) {
      images.add(FakeGlassFieldImage());
    }
  }

  /// Releases the images it holds.
  void dispose() {
    _fit(_edges, 0);
    _fit(_faces, 0);
    _join = null;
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

ui.Image _drawNodes(
  LiquidGlassField field,
  Float32List? shares, {
  required int width,
  required int height,
}) {
  final LiquidGlassField(:samples, columns: cols, :rows) = field;
  final colors = _nodeColors(samples, shares, cols, rows);
  // A ring of vertices half a texel outside the image repeats the outer
  // nodes, across what the image is larger than the field by, so every
  // texel's center lies inside the mesh, a node's on its own vertex,
  // whichever edges the rasterizer counts as inside.
  final across = cols + 2;
  final down = rows + 2;
  final bandRows = _indexedVertices ~/ across;
  assert(bandRows >= 2, 'A field $cols nodes wide is too wide to draw.');
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final paint = ui.Paint()..blendMode = ui.BlendMode.src;
  for (var top = 0; top < down - 1; top += bandRows - 1) {
    final bottom = math.min(top + bandRows - 1, down - 1);
    final count = (bottom - top + 1) * across;
    final positions = Float32List(count * 2);
    final vertexColors = Int32List(count);
    for (var b = top; b <= bottom; b++) {
      final node = (b - 1).clamp(0, rows - 1) * cols;
      for (var a = 0; a < across; a++) {
        final at = (b - top) * across + a;
        positions[at * 2] = (a > cols ? width + 1 : a) - 0.5;
        positions[at * 2 + 1] = (b > rows ? height + 1 : b) - 0.5;
        vertexColors[at] = colors[node + (a - 1).clamp(0, cols - 1)];
      }
    }
    final indices = Uint16List((bottom - top) * (across - 1) * 6);
    var at = 0;
    for (var b = 0; b < bottom - top; b++) {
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
  final picture = recorder.endRecording();
  final image = picture.toImageSync(width, height);
  picture.dispose();
  return image;
}

// Each node's distance, and the direction of the field's own gradient,
// which an owner turns near a corner as real glass reads it.
Int32List _nodeColors(
  Float32List samples,
  Float32List? shares,
  int cols,
  int rows,
) {
  int channel(double value) => (value.clamp(0.0, 1.0) * 255).round();
  int shareLevel(double share) =>
      (fakeFieldShareFloor + share * (255 - fakeFieldShareFloor)).round();
  const span = fakeFieldInside + fakeFieldOutside;
  final colors = Int32List(cols * rows);
  for (var node = 0; node < cols * rows; node++) {
    final at = node * 4;
    final gx = samples[at + 1];
    final gy = samples[at + 2];
    final length = math.sqrt(gx * gx + gy * gy);
    final (nx, ny) = length > 1e-9 ? (gx / length, gy / length) : (0.0, 0.0);
    colors[node] =
        (shares == null ? 255 : shareLevel(shares[node])) << 24 |
        channel((samples[at] + fakeFieldInside) / span) << 16 |
        channel(nx * 0.5 + 0.5) << 8 |
        channel(ny * 0.5 + 0.5);
  }
  return colors;
}
