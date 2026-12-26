part of 'geometry_tiling.dart';

/// The bounds [_ShapeBounds] gives for a path, whose outline is a field: its
/// distance over a tile lies between those of the nodes over it, as it is
/// bilinear between them, and past the grid it goes on from there (sdf.glsl,
/// getPathSample).
final class _PathBounds {
  _PathBounds._({
    required this.field,
    required this.columnX,
    required this.columnY,
    required this.columnAt,
    required this.rowX,
    required this.rowY,
    required this.rowAt,
    required this.scale,
    required this.cell,
    required this.apron,
    required this.slack,
    required this.coarseTexel,
  });

  /// Path [i] of [shapes], as [_ShapeBounds.of] takes its shape; its texels
  /// are [coarseTexel] pixels a side where they are coarse.
  factory _PathBounds.of(
    ShapeSet shapes,
    int i, {
    required int cell,
    required double apron,
    required double slack,
    required double coarseTexel,
  }) {
    double lane(ShapeLane lane) => shapes.at(i, lane);
    final nodes = shapes.pathAt(i, PathLane.nodesPerUnit);
    final columnX = lane(ShapeLane.inverseXX) * nodes;
    final columnY = lane(ShapeLane.inverseXY) * nodes;
    final rowX = lane(ShapeLane.inverseYX) * nodes;
    final rowY = lane(ShapeLane.inverseYY) * nodes;
    final centerX = lane(ShapeLane.centerX);
    final centerY = lane(ShapeLane.centerY);
    return _PathBounds._(
      field: shapes.fields[i]!,
      columnX: columnX,
      columnY: columnY,
      columnAt:
          shapes.pathAt(i, PathLane.centerColumn) -
          columnX * centerX -
          columnY * centerY,
      rowX: rowX,
      rowY: rowY,
      rowAt:
          shapes.pathAt(i, PathLane.centerRow) -
          rowX * centerX -
          rowY * centerY,
      scale:
          shapes.pathAt(i, PathLane.unitsPerPixel) *
          lane(ShapeLane.distanceScale),
      cell: cell,
      apron: apron,
      slack: slack,
      coarseTexel: coarseTexel,
    );
  }

  final LiquidGlassField field;

  // Where the buffer's point (x, y) lies on the grid, node (i, j) at (i, j):
  // (columnX x + columnY y + columnAt, rowX x + rowY y + rowAt).
  final double columnX;
  final double columnY;
  final double columnAt;
  final double rowX;
  final double rowY;
  final double rowAt;

  // Buffer pixels per unit of the field's distances.
  final double scale;

  final int cell;
  final double apron;
  final double slack;
  final double coarseTexel;

  int _columns = 0;
  Float64List _lower = _ShapeBounds._none;
  Float64List _upper = _ShapeBounds._none;

  /// Readies the bounds for a buffer of [columns] x [rows] tiles.
  void prepare(int columns, int rows) {
    _columns = columns;
    _lower = Float64List(columns * rows)
      ..fillRange(0, columns * rows, double.nan);
    _upper = Float64List(columns * rows);
  }

  /// Half the box about the center of path [i] of [shapes] that holds its
  /// outline, in the shape's own units.
  (double, double) halfBoxAround(
    ShapeSet shapes,
    int i,
    LiquidGlassField field,
  ) {
    final nodes = shapes.pathAt(i, PathLane.nodesPerUnit);
    double half(double center, int count) =>
        max(center, count - 1 - center) / nodes;
    return (
      half(shapes.pathAt(i, PathLane.centerColumn), field.columns),
      half(shapes.pathAt(i, PathLane.centerRow), field.rows),
    );
  }

  double lowerOverTile(int column, int row) {
    final tile = row * _columns + column;
    if (_lower[tile].isNaN) _bound(tile, column, row);
    return _lower[tile];
  }

  double upperOverTile(int column, int row) {
    final tile = row * _columns + column;
    if (_lower[tile].isNaN) _bound(tile, column, row);
    return _upper[tile];
  }

  @pragma('vm:unsafe:no-bounds-checks')
  void _bound(int tile, int column, int row) {
    final LiquidGlassField(:samples, columns: across, rows: down, :step) =
        field;
    final x = (column + 0.5) * cell;
    final y = (row + 0.5) * cell;
    final half = cell / 2 + apron;
    final spanX = (columnX.abs() + columnY.abs()) * half;
    final spanY = (rowX.abs() + rowY.abs()) * half;
    final gx = columnX * x + columnY * y + columnAt;
    final gy = rowX * x + rowY * y + rowAt;
    final lastColumn = across - 1;
    final lastRow = down - 1;
    final i0 = (gx - spanX).floor().clamp(0, lastColumn);
    final i1 = (gx + spanX).ceil().clamp(0, lastColumn);
    final j0 = (gy - spanY).floor().clamp(0, lastRow);
    final j1 = (gy + spanY).ceil().clamp(0, lastRow);
    var lowest = double.infinity;
    var highest = double.negativeInfinity;
    for (var j = j0; j <= j1; j++) {
      final to = (j * across + i1) * 4;
      for (var at = (j * across + i0) * 4; at <= to; at += 4) {
        final distance = samples[at];
        if (distance < lowest) lowest = distance;
        if (distance > highest) highest = distance;
      }
    }
    // Past the grid a point lies the way out of it farther from the edge than
    // the grid's nearest point, which lies outside the body and between it and
    // the edge: by no less than the two at a right angle, by no more than
    // their sum.
    double least(double at, double span, int last) =>
        _ShapeBounds._positive(max(at - span - last, -at - span));
    double most(double at, double span, int last) =>
        _ShapeBounds._positive(max(at + span - last, span - at));
    final nearX = least(gx, spanX, lastColumn) * step;
    final nearY = least(gy, spanY, lastRow) * step;
    if (nearX > 0 || nearY > 0) {
      lowest = sqrt(lowest * lowest + nearX * nearX + nearY * nearY);
    }
    final farX = most(gx, spanX, lastColumn) * step;
    final farY = most(gy, spanY, lastRow) * step;
    if (farX > 0 || farY > 0) highest += sqrt(farX * farX + farY * farY);
    _lower[tile] = lowest * scale - slack;
    _upper[tile] = highest * scale + slack;
  }

  /// Whether the distance folds too tightly over tile [column], [row] for
  /// coarse texels, as [Tiling._fieldKinds] finds it for a field.
  bool foldsOverTile(int column, int row) {
    if (field.step * scale < coarseTexel) return true;
    // A block folds where one of its tiles does.
    final tiles = cell ~/ Tiling.size;
    for (var y = 0; y < tiles; y++) {
      for (var x = 0; x < tiles; x++) {
        if (_turns(
          column * cell + (x + 0.5) * Tiling.size,
          row * cell + (y + 0.5) * Tiling.size,
        )) {
          return true;
        }
      }
    }
    return false;
  }

  // Whether the gradients of the nodes over the tile around ([x], [y]) turn
  // against one another.
  bool _turns(double x, double y) {
    final LiquidGlassField(columns: across, rows: down) = field;
    final half = Tiling.size / 2 + apron + slack;
    final spanX = (columnX.abs() + columnY.abs()) * half;
    final spanY = (rowX.abs() + rowY.abs()) * half;
    final gx = columnX * x + columnY * y + columnAt;
    final gy = rowX * x + rowY * y + rowAt;
    final i0 = (gx - spanX).floor().clamp(0, across - 1);
    final i1 = (gx + spanX).ceil().clamp(0, across - 1);
    final j0 = (gy - spanY).floor().clamp(0, down - 1);
    final j1 = (gy + spanY).ceil().clamp(0, down - 1);
    return _gradients.turnsOver(i0, j0, i1, j1);
  }

  late final _GradientSums _gradients = _GradientSums.of(field);
}

/// The gradients of a field summed from node (0, 0) on, so that the sum over
/// any rectangle of nodes takes four reads. Glass that moves asks this of the
/// same field for every tile of its edge in every frame.
final class _GradientSums {
  _GradientSums._(this._sums, this._across);

  factory _GradientSums.of(LiquidGlassField field) =>
      _of[field] ??= _GradientSums._summed(field);

  @pragma('vm:unsafe:no-bounds-checks')
  factory _GradientSums._summed(LiquidGlassField field) {
    final LiquidGlassField(:samples, :columns, :rows) = field;
    final across = columns + 1;
    // x, y and the length, each the sum of the nodes above and to the left.
    final sums = Float64List(across * (rows + 1) * 3);
    var node = 0;
    for (var row = 0; row < rows; row++) {
      var x = 0.0;
      var y = 0.0;
      var length = 0.0;
      var at = ((row + 1) * across + 1) * 3;
      var above = (row * across + 1) * 3;
      for (var column = 0; column < columns; column++) {
        final nx = samples[node + 1];
        final ny = samples[node + 2];
        x += nx;
        y += ny;
        length += sqrt(nx * nx + ny * ny);
        sums[at] = sums[above] + x;
        sums[at + 1] = sums[above + 1] + y;
        sums[at + 2] = sums[above + 2] + length;
        node += 4;
        at += 3;
        above += 3;
      }
    }
    return _GradientSums._(sums, across);
  }

  static final Expando<_GradientSums> _of = Expando();

  final Float64List _sums;
  final int _across;

  // Whether the gradients of the nodes from ([i0], [j0]) to ([i1], [j1]) turn
  // against one another.
  @pragma('vm:unsafe:no-bounds-checks')
  bool turnsOver(int i0, int j0, int i1, int j1) {
    final a = (j0 * _across + i0) * 3;
    final b = (j0 * _across + i1 + 1) * 3;
    final c = ((j1 + 1) * _across + i0) * 3;
    final d = ((j1 + 1) * _across + i1 + 1) * 3;
    final sums = _sums;
    final x = sums[d] - sums[b] - sums[c] + sums[a];
    final y = sums[d + 1] - sums[b + 1] - sums[c + 1] + sums[a + 1];
    final length = sums[d + 2] - sums[b + 2] - sums[c + 2] + sums[a + 2];
    const agreement = Tiling._fieldAgreement * Tiling._fieldAgreement;
    return x * x + y * y < agreement * length * length;
  }
}
