import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

/// The outline of a box with circular corners as columns that run from it
/// toward the box's middle, so that a triangle mesh (`Vertices.raw`) shades
/// or bends what lies near the outline on rings at fixed depths: twelve
/// columns to a corner and one every 8 logical pixels of a straight edge.
///
/// `LiquidGlassBentContent` bends its picture on them where it parts no
/// colors, and a widget library shades the rim of a lens on them with no blur
/// and no layer.
///
/// A mesh is walked ring by ring: [moveTo] a depth, then read [x] and [y] of
/// each column. A lens that grows makes its mesh anew each frame, so the
/// columns are plain numbers, and no point is boxed on the way.
final class LiquidGlassOutlineRings {
  /// The columns of a box of [size] at the origin with corners of [radius],
  /// at most half its shorter side, clockwise from the left end of the top
  /// left corner, on the ring of depth 0.
  factory LiquidGlassOutlineRings(Size size, double radius) {
    final w = size.width;
    final h = size.height;
    final centers = [
      Offset(radius, radius),
      Offset(w - radius, radius),
      Offset(w - radius, h - radius),
      Offset(radius, h - radius),
    ];
    // The straight edge after each corner, clockwise from the top left's, and
    // how many pieces it is cut into.
    final edges = [
      for (var k = 0; k < 4; k++)
        (
          from: centers[k] + _normals[k * _corner + _perCorner] * radius,
          to:
              centers[(k + 1) % 4] +
              _normals[k * _corner + _perCorner] * radius,
        ),
    ];
    final pieces = [
      for (final (:from, :to) in edges)
        ((to - from).distance / _edgeStep).ceil(),
    ];
    final rings = LiquidGlassOutlineRings._(
      radius,
      pieces.fold(4 * _corner, (sum, count) => sum + math.max(count - 1, 0)),
    );
    var column = 0;
    void add(Offset edge, Offset normal, Offset miter) {
      rings._edgeX[column] = edge.dx;
      rings._edgeY[column] = edge.dy;
      rings.normalX[column] = normal.dx;
      rings.normalY[column] = normal.dy;
      rings._miterX[column] = miter.dx;
      rings._miterY[column] = miter.dy;
      column++;
    }

    for (var k = 0; k < 4; k++) {
      final diagonal = _diagonals[k];
      for (var i = 0; i < _corner; i++) {
        final normal = _normals[k * _corner + i];
        add(centers[k] + normal * radius, normal, diagonal);
      }
      final normal = _normals[k * _corner + _perCorner];
      final (:from, :to) = edges[k];
      for (var i = 1; i < pieces[k]; i++) {
        final t = i / pieces[k];
        add(
          Offset.lerp(from, to, t)!,
          normal,
          Offset.lerp(diagonal, _diagonals[k + 1], t)!,
        );
      }
    }
    return rings..moveTo(0);
  }

  LiquidGlassOutlineRings._(this.radius, this.columns)
    : x = Float64List(columns),
      y = Float64List(columns),
      normalX = Float64List(columns),
      normalY = Float64List(columns),
      _edgeX = Float64List(columns),
      _edgeY = Float64List(columns),
      _miterX = Float64List(columns),
      _miterY = Float64List(columns);

  static const int _perCorner = 12;
  static const int _corner = _perCorner + 1;
  static const double _edgeStep = 8;

  // The outward normals of the columns around each corner, both its ends
  // among them.
  static final List<Offset> _normals = [
    for (var k = 0; k < 4; k++)
      for (var i = 0; i <= _perCorner; i++)
        Offset.fromDirection(
          math.pi + k * math.pi / 2 + i * math.pi / 2 / _perCorner,
        ),
  ];

  // The outward diagonal of corner k, as long as it is deep per unit of
  // depth along each edge, and the first corner's again after the last's.
  static final List<Offset> _diagonals = [
    for (var k = 0; k <= 4; k++)
      Offset.fromDirection(math.pi * 5 / 4 + k * math.pi / 2) * math.sqrt2,
  ];

  /// The radius of the corners.
  final double radius;

  /// How many columns there are: the points of one ring.
  final int columns;

  /// Where each column crosses the ring of the last [moveTo], in the box's
  /// own coordinates. The next [moveTo] writes over it.
  final Float64List x;

  /// See [x].
  final Float64List y;

  /// The outward normal of the outline where each column crosses it, one for
  /// every ring.
  final Float64List normalX;

  /// See [normalX].
  final Float64List normalY;

  // Where each column crosses the outline, and the way a ring deeper than the
  // corners' centers is drawn back along it.
  final Float64List _edgeX;
  final Float64List _edgeY;
  final Float64List _miterX;
  final Float64List _miterY;

  /// Writes the ring [depth] inside the outline into [x] and [y]: negative
  /// outside it and at most half the box's shorter side.
  void moveTo(double depth) {
    // Deeper than the corners' centers a ring is the box drawn in by the
    // depth, whose corners lie on the diagonals.
    final along = math.min(depth, radius);
    final past = math.max<double>(depth - radius, 0);
    final LiquidGlassOutlineRings(:x, :y, :normalX, :normalY) = this;
    for (var c = 0; c < columns; c++) {
      x[c] = _edgeX[c] - normalX[c] * along - _miterX[c] * past;
      y[c] = _edgeY[c] - normalY[c] * along - _miterY[c] * past;
    }
  }

  /// The triangles between [rings] rings whose points follow each other,
  /// ring by ring and [columns] to a ring.
  ///
  /// They depend on the two counts alone, which hold while a lens grows by
  /// less than a column: read them, and write nothing into them.
  Uint16List indices(int rings) {
    for (final last in _lastIndices) {
      if (last.columns == columns && last.rings == rings) return last.indices;
    }
    final indices = _indicesOf(columns, rings);
    _lastIndices[_nextIndices] = (
      columns: columns,
      rings: rings,
      indices: indices,
    );
    _nextIndices = (_nextIndices + 1) % _lastIndices.length;
    return indices;
  }

  // The triangles of the last few meshes: a lens draws a ring, an inner shade
  // and its bent content in turn.
  static final _lastIndices = List.filled(
    4,
    (columns: 0, rings: 0, indices: Uint16List(0)),
  );
  static int _nextIndices = 0;

  static Uint16List _indicesOf(int columns, int rings) {
    final indices = Uint16List(columns * (rings - 1) * 6);
    var next = 0;
    for (var ring = 0; ring < rings - 1; ring++) {
      for (var c = 0; c < columns; c++) {
        final a = ring * columns + c;
        final b = ring * columns + (c + 1) % columns;
        indices[next++] = a;
        indices[next++] = b;
        indices[next++] = b + columns;
        indices[next++] = a;
        indices[next++] = b + columns;
        indices[next++] = a + columns;
      }
    }
    return indices;
  }
}
