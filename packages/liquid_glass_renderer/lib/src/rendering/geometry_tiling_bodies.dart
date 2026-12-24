part of 'geometry_tiling.dart';

/// The body of one path shape in a tiling of several shapes: its own field
/// draws the strips of its runs.
@internal
@immutable
final class TiledBody {
  const TiledBody._(this.field, this.shape, this.firstRun, this.endRun);

  /// The outline.
  final BufferField field;

  /// Which of [Tiling.shapes] it is, whose look it wears.
  final int shape;

  /// The first of its runs among [Tiling.runs], and the one past its last.
  final int firstRun;

  /// See [firstRun].
  final int endRun;
}

/// A tile more than one thing reaches, a body and another or a body and the
/// other shapes, whose strip each draws a part of, in cells of `cell` texels,
/// each the nearest one's.
@internal
@immutable
final class SharedTile {
  const SharedTile._(this.run, this.shapesRun, this._owners);

  /// The side of a cell in texels.
  static const int cell = 2;

  static const int _side = AtlasLayout.blockSize ~/ cell;

  /// Its run among [Tiling.runs], one tile of one texel a pixel.
  final int run;

  /// The run of the shapes that are no path there, or -1 for none.
  final int shapesRun;

  // Per cell -1 for the shapes that are no path, else the place of the body.
  final Int16List _owners;

  /// The cells [owner] draws, -1 for the shapes that are no path or the place
  /// of a body, as rectangles of texels in the tile's strip.
  Iterable<(int x, int y, int width, int height)> cellsOf(int owner) sync* {
    for (var row = 0; row < _side; row++) {
      for (var column = 0; column < _side; column++) {
        if (_owners[row * _side + column] != owner) continue;
        final from = column;
        while (column + 1 < _side &&
            _owners[row * _side + column + 1] == owner) {
          column++;
        }
        yield (from * cell, row * cell, (column + 1 - from) * cell, cell);
      }
    }
  }
}

// The set of a run that evaluates no set of shapes ([TileRun.shapes]).
const int _noSet = -1;

Tiling _tileBodies(
  ShapeSet shapes,
  List<BufferField> bodies, {
  required int width,
  required int height,
  required GlassReach reach,
  ShapeLooks? looks,
}) {
  final columns = Tiling._tilesOver(width);
  final rows = Tiling._tilesOver(height);
  final others = shapes.count - bodies.length;
  final rest = others == 0
      ? null
      : Tiling.shapes(
          shapes.take(others),
          width: width,
          height: height,
          reach: reach,
          looks: looks,
        );
  final around = rest?.reach ?? reach;
  final runs = <TileRun>[...?rest?.runs];
  final deeps = <DeepTiles>[...?rest?.deeps];

  // Per tile what reaches it: nothing, the place of a body plus one, the
  // other shapes, or more than one of them.
  const none = 0;
  const shared = -1;
  const byShapes = -2;
  final reached = Int32List(columns * rows);
  final deepIn = Int32List(columns * rows);
  if (rest != null) {
    final kinds = rest.kinds;
    for (var tile = 0; tile < kinds.length; tile++) {
      if (kinds[tile] == TileKind.outside) continue;
      reached[tile] = byShapes;
      if (kinds[tile] == TileKind.deep) deepIn[tile] = byShapes;
    }
  }
  final tiled = <TiledBody>[];
  final spans = <(int, int, int, int)>[];
  for (final (place, body) in bodies.indexed) {
    final (left, top, right, bottom) = body._tileSpan(columns, rows);
    spans.add((left, top, right, bottom));
    final firstRun = runs.length;
    if (right > left && bottom > top) {
      final tiles = _TileGrid(right - left, bottom - top)..cutAll();
      Tiling._fieldKinds(body._from(left, top), tiles, around);
      if (looks != null) {
        tiles.looks.fillRange(
          0,
          tiles.columns * tiles.rows,
          looks.lookOf[others + place],
        );
      }
      for (var row = 0; row < tiles.rows; row++) {
        for (var column = 0; column < tiles.columns; column++) {
          final kind = tiles.kinds[row * tiles.columns + column];
          if (kind == _TileGrid.outside) continue;
          final tile = (top + row) * columns + left + column;
          reached[tile] = reached[tile] == none ? place + 1 : shared;
          if (kind == _TileGrid.deep) deepIn[tile] = place + 1;
        }
      }
      final (own, ownDeeps) = Tiling._runsOf(
        tiles,
        around,
        oneSet: true,
        deepsEndAtBlocks: false,
      );
      for (final run in own) {
        runs.add(
          TileRun(
            run.row + top,
            run.column + left,
            run.length,
            _noSet,
            run.texel,
            run.members,
            run.tall,
          ),
        );
      }
      for (final deep in ownDeeps) {
        deeps.add((
          column: deep.column + left,
          row: deep.row + top,
          columns: deep.columns,
          rows: deep.rows,
          look: deep.look,
        ));
      }
    }
    tiled.add(TiledBody._(body, others + place, firstRun, runs.length));
  }

  // Glass is as deep as the deepest over a tile, so one that is deep
  // throughout settles it; the others are shared out cell by cell.
  final settled = <DeepTiles>[];
  final sharedTiles = <SharedTile>[];
  Int32List? runAt;
  for (var row = 0; row < rows; row++) {
    for (var column = 0; column < columns; column++) {
      final tile = row * columns + column;
      if (reached[tile] != shared) continue;
      final deep = deepIn[tile];
      if (deep != 0 && around.interiorTexel == 0) {
        settled.add((
          column: column,
          row: row,
          columns: 1,
          rows: 1,
          look: looks == null
              ? 0
              : deep == byShapes
              ? rest!.deepLookAt(column, row)
              : looks.lookOf[others + deep - 1],
        ));
        continue;
      }
      runAt ??= _runOfTiles(rest, columns * rows);
      final shapesRun = runAt[tile];
      sharedTiles.add(
        SharedTile._(
          runs.length,
          shapesRun,
          _ownersOver(
            column,
            row,
            shapes: shapes,
            members: shapesRun < 0
                ? const []
                : rest!.shapeSets[runs[shapesRun].shapes],
            bodies: bodies,
            spans: spans,
          ),
        ),
      );
      runs.add(TileRun(row, column, 1, _noSet, 1));
    }
  }

  final tiling = Tiling._(
    reach: around,
    shapes: shapes,
    field: null,
    columns: columns,
    rows: rows,
    runs: List.unmodifiable(runs),
    deeps: List.unmodifiable(deeps),
    shapeSets: rest?.shapeSets ?? const [],
    droppedShapes: rest?.droppedShapes ?? 0,
    looks: looks,
    bodies: List.unmodifiable(tiled),
    sharedTiles: List.unmodifiable(sharedTiles),
    settled: List.unmodifiable(settled),
  );
  if (tiling.fits || around.inward <= 1) return tiling;
  return _tileBodies(
    shapes,
    bodies,
    width: width,
    height: height,
    reach: around._shallower,
    looks: looks,
  );
}

Int32List _runOfTiles(Tiling? tiling, int tiles) {
  final at = Int32List(tiles)..fillRange(0, tiles, -1);
  if (tiling == null) return at;
  for (final (i, run) in tiling.runs.indexed) {
    for (var row = run.row; row < run.row + run.tall; row++) {
      final from = row * tiling.columns + run.column;
      at.fillRange(from, from + run.length, i);
    }
  }
  return at;
}

// Which of the shapes that are no path, -1, and of the bodies lies nearest, or
// deepest, in each cell of the strip of tile [column], [row].
Int16List _ownersOver(
  int column,
  int row, {
  required ShapeSet shapes,
  required List<int> members,
  required List<BufferField> bodies,
  required List<(int, int, int, int)> spans,
}) {
  final near = [
    for (final (place, (left, top, right, bottom)) in spans.indexed)
      if (column >= left && column < right && row >= top && row < bottom) place,
  ];
  const side = SharedTile._side;
  final owners = Int16List(side * side);
  for (var j = 0; j < side; j++) {
    final y =
        row * Tiling.size - AtlasLayout.apron + (j + 0.5) * SharedTile.cell;
    for (var i = 0; i < side; i++) {
      final x =
          column * Tiling.size -
          AtlasLayout.apron +
          (i + 0.5) * SharedTile.cell;
      var owner = -1;
      var least = double.infinity;
      for (final member in members) {
        least = min(least, _nearnessOf(shapes, member, x, y));
      }
      for (final place in near) {
        final distance = bodies[place].distanceAt(x, y);
        if (distance < least) {
          least = distance;
          owner = place;
        }
      }
      owners[j * side + i] = owner;
    }
  }
  return owners;
}

// About how far (x, y) lies from shape [i], negative inside: a superellipse as
// the rounded rectangle of its corners, which it passes by a fiftieth of its
// radius at most, an ellipse to the first order, and no blend of a group. It
// only says which of two outlines is the nearer, never where one lies.
double _nearnessOf(ShapeSet shapes, int i, double x, double y) {
  double lane(ShapeLane lane) => shapes.at(i, lane);
  final dx = x - lane(ShapeLane.centerX);
  final dy = y - lane(ShapeLane.centerY);
  final px = lane(ShapeLane.inverseXX) * dx + lane(ShapeLane.inverseXY) * dy;
  final py = lane(ShapeLane.inverseYX) * dx + lane(ShapeLane.inverseYY) * dy;
  final halfWidth = lane(ShapeLane.width) / 2;
  final halfHeight = lane(ShapeLane.height) / 2;
  final scale = lane(ShapeLane.distanceScale);
  if (halfWidth <= 0 || halfHeight <= 0) return double.infinity;
  final type = lane(ShapeLane.type);
  if (type == RawShapeType.ellipse.shaderIndex) {
    final ux = px / halfWidth;
    final uy = py / halfHeight;
    final along = sqrt(ux * ux + uy * uy);
    if (along <= 0) return -min(halfWidth, halfHeight) * scale;
    final vx = ux / halfWidth;
    final vy = uy / halfHeight;
    return along * (along - 1) / sqrt(vx * vx + vy * vy) * scale;
  }
  final radius = type == RawShapeType.squirclePair.shaderIndex && py > 0
      ? shapes.pairBottomRadiusAt(i)
      : lane(ShapeLane.radius);
  return _ShapeBounds._roundedBox(
        px.abs(),
        py.abs(),
        halfWidth,
        halfHeight,
        min(radius, min(halfWidth, halfHeight)),
      ) *
      scale;
}

/// A [BufferField] as one of several in a buffer.
extension on BufferField {
  // The tiles its grid lies over, the one past the last of each side
  // included, within [columns] x [rows]. Past its grid nothing of it shows.
  (int, int, int, int) _tileSpan(int columns, int rows) {
    final (xx, xy, yx, yy, dx, dy) = bufferToGrid;
    final determinant = xx * yy - xy * yx;
    var left = double.infinity;
    var top = double.infinity;
    var right = double.negativeInfinity;
    var bottom = double.negativeInfinity;
    for (final column in [0, field.columns - 1]) {
      for (final row in [0, field.rows - 1]) {
        final gx = column - dx;
        final gy = row - dy;
        final x = (yy * gx - xy * gy) / determinant;
        final y = (xx * gy - yx * gx) / determinant;
        left = min(left, x);
        top = min(top, y);
        right = max(right, x);
        bottom = max(bottom, y);
      }
    }
    int tile(double at, int tiles) =>
        (at / Tiling.size).floor().clamp(0, tiles);
    return (
      tile(left, columns),
      tile(top, rows),
      tile(right + Tiling.size, columns),
      tile(bottom + Tiling.size, rows),
    );
  }

  // It in a buffer that begins at tile [column], [row] of this one.
  BufferField _from(int column, int row) {
    final (xx, xy, yx, yy, dx, dy) = bufferToGrid;
    final x = column * Tiling.size;
    final y = row * Tiling.size;
    return BufferField._(
      field,
      bufferToGrid: (
        xx,
        xy,
        yx,
        yy,
        dx + xx * x + xy * y,
        dy + yx * x + yy * y,
      ),
      distanceScale: distanceScale,
    );
  }
}
