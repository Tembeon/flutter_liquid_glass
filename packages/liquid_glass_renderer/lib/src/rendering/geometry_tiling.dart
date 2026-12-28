import 'dart:collection';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:liquid_glass_renderer/painting.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';
import 'package:liquid_glass_renderer/src/painting/shape_row.dart';
import 'package:liquid_glass_renderer/src/rendering/shape_cut.dart';
import 'package:liquid_glass_renderer/src/rendering/shape_set.dart';

part 'package:liquid_glass_renderer/src/rendering/geometry_tiling_atlas.dart';
part 'package:liquid_glass_renderer/src/rendering/geometry_tiling_bounds.dart';
part 'package:liquid_glass_renderer/src/rendering/geometry_tiling_grid.dart';
part 'package:liquid_glass_renderer/src/rendering/geometry_tiling_groups.dart';
part 'package:liquid_glass_renderer/src/rendering/geometry_tiling_paths.dart';
part 'package:liquid_glass_renderer/src/rendering/geometry_tiling_values.dart';

/// Which tiles of one geometry buffer need exact texels and which read a
/// constant, and which shapes each ring tile evaluates.
///
/// The buffer has one texel per buffer pixel, cut into [size] x [size]
/// tiles. Only ring tiles are drawn; outside and deep tiles point at shared
/// constant tiles. The classification uses conservative bounds of the
/// shapes, never their exact outlines: a tile is constant only when every
/// pixel in it provably is.
@internal
@immutable
final class Tiling {
  Tiling._({
    required this.reach,
    required this.shapes,
    required this.field,
    required this.columns,
    required this.rows,
    required this.runs,
    required this.deeps,
    required this.shapeSets,
    required this.droppedShapes,
    required this.looks,
    this.slack = 0,
    this._tiled,
  });

  /// Classifies a buffer of [width] x [height] pixels holding [shapes],
  /// encoded in buffer pixels, which wear [looks] where they differ. With
  /// [slack] every bound allows each shape that many pixels of movement,
  /// so the tiling still holds once they have moved ([held]).
  ///
  /// A ring that outgrows one atlas is tiled again with half the inward
  /// reach until it fits. Past the reach a read takes the deep value, so a
  /// layer with that much edge (several screens of glass outline) loses the
  /// inner part of its refraction falloff.
  factory Tiling.shapes(
    ShapeSet shapes, {
    required int width,
    required int height,
    required GlassReach reach,
    ShapeLooks? looks,
    double slack = 0,
  }) {
    final columns = _tilesOver(width);
    final rows = _tilesOver(height);
    // A read blends texels up to a texel away; past two the field's
    // curvature is gentle enough for a linear read.
    List<_ShapeBounds> over(int cell) => [
      for (var i = 0; i < shapes.count; i++)
        _ShapeBounds.of(
          shapes,
          i,
          cell: cell,
          foldMargin: 2.0 * reach.coarseTexel + slack,
          apron: reach.coarseTexel / 2,
          slack: slack,
        )..prepare((width + cell - 1) ~/ cell, (height + cell - 1) ~/ cell),
    ];
    final bounds = over(size);
    final groups = _ShapeGroups.of(shapes);
    final tiles = _TileGrid(columns, rows)..clear();
    final classifier = _Classifier(
      tiles,
      bounds,
      reach: reach,
      listable: shapes.count <= geometryMaxShapesPerDraw,
    );
    final blocks = over(size * _Classifier.blockTiles);
    for (var group = 0; group < groups.members.length; group++) {
      classifier.add(
        group,
        groups.members[group],
        blocks: blocks,
        smoothing: groups.smoothingOf(group),
        sharp: groups.blendOf(group) < 8.0 * reach.coarseTexel,
      );
    }
    if (looks != null) {
      _lookKinds(bounds, blocks, groups, looks, reach, tiles);
    }
    final (sets, dropped) = _shapeSets(
      classifier,
      bounds,
      groups,
      reach,
      tiles,
      looks: looks != null,
    );
    final (runs, deeps) = _runsOf(tiles, reach, oneSet: sets.length == 1);
    final tiling = Tiling._(
      reach: reach,
      shapes: shapes,
      field: null,
      columns: columns,
      rows: rows,
      runs: runs,
      deeps: deeps,
      shapeSets: List.unmodifiable(sets),
      droppedShapes: dropped,
      looks: looks,
      slack: slack,
    );
    if (tiling.fits || reach.inward <= 1) return tiling;
    return Tiling.shapes(
      shapes,
      width: width,
      height: height,
      reach: reach._shallower,
      looks: looks,
      slack: slack,
    );
  }

  /// Classifies a buffer of [width] x [height] pixels holding the body of
  /// [field], fitted to one atlas as [Tiling.shapes] is. Its ring tiles
  /// take coarse texels where the field's nodes lie at least a texel apart
  /// and their gradients agree. Where [looks]
  /// differ, the body takes its look from the [shapes] it grew from, at
  /// most [geometryMaxShapesPerDraw] of them.
  factory Tiling.field(
    BufferField field, {
    required int width,
    required int height,
    required GlassReach reach,
    ShapeSet shapes = ShapeSet.empty,
    ShapeLooks? looks,
  }) {
    assert(
      looks == null || shapes.count <= geometryMaxShapesPerDraw,
      'A field takes its looks from one draw of shapes.',
    );
    final columns = _tilesOver(width);
    final rows = _tilesOver(height);
    final tiles = _TileGrid(columns, rows)..cutAll();
    _fieldKinds(field, tiles, reach);
    if (looks != null) {
      List<_ShapeBounds> over(int cell) => [
        for (var i = 0; i < shapes.count; i++)
          _ShapeBounds.of(shapes, i, cell: cell),
      ];
      _lookKinds(
        over(size),
        over(size * blockTiles),
        _ShapeGroups.of(shapes),
        looks,
        reach,
        tiles,
      );
    }
    final (runs, deeps) = _runsOf(
      tiles,
      reach,
      oneSet: true,
      deepsEndAtBlocks: false,
    );
    final tiling = Tiling._(
      reach: reach,
      shapes: looks == null ? ShapeSet.empty : shapes,
      field: field,
      columns: columns,
      rows: rows,
      runs: runs,
      deeps: deeps,
      shapeSets: List.unmodifiable([
        if (looks == null)
          const <int>[]
        else
          List<int>.generate(shapes.count, (i) => i, growable: false),
      ]),
      droppedShapes: 0,
      looks: looks,
    );
    if (tiling.fits || reach.inward <= 1) return tiling;
    return Tiling.field(
      field,
      width: width,
      height: height,
      reach: reach._shallower,
      shapes: shapes,
      looks: looks,
    );
  }

  /// This tiling with [shapes] and [looks] in place of its own, where it
  /// still holds for them, else null: [shapes] are the shapes it was made
  /// for, none more than [slack] from where it was then, in a buffer of
  /// the same tiles, asked a [reach] its own [GlassReach.covers], with
  /// looks shared out among the shapes as before.
  Tiling? held(
    ShapeSet shapes, {
    required GlassReach reach,
    ShapeLooks? looks,
  }) {
    final tiled = _tiled ?? this;
    if (slack <= 0 || field != null) return null;
    if (!this.reach.covers(reach)) return null;
    final from = this.looks;
    if ((looks == null) != (from == null)) return null;
    if (looks != null &&
        from != null &&
        (looks.tintOnly != from.tintOnly ||
            !listEquals(looks.lookOf, from.lookOf))) {
      return null;
    }
    final moved = _moved(tiled.shapes, shapes);
    if (moved == null || moved > slack) return null;
    return Tiling._(
      reach: this.reach,
      shapes: shapes,
      field: null,
      columns: columns,
      rows: rows,
      runs: runs,
      deeps: deeps,
      shapeSets: shapeSets,
      droppedShapes: droppedShapes,
      looks: looks,
      slack: slack,
      tiled: tiled,
    );
  }

  /// How far the shape of [shapes] that moved most lies from where this
  /// tiling last drew it, in buffer pixels; null where [shapes] are not its
  /// shapes moved.
  double? motionTo(ShapeSet shapes) => _moved(this.shapes, shapes);

  // The greatest distance between the centers of [from]'s shapes and
  // [to]'s, or of their cuts, or null unless they are the same shapes but for
  // their centers, cut to the same boxes.
  static double? _moved(ShapeSet from, ShapeSet to) {
    if (from.count != to.count) return null;
    bool apart(double a, double b) => (a - b).abs() > 1e-6 * (1 + a.abs());
    var farthest = 0.0;
    for (var i = 0; i < from.count; i++) {
      if (from.fields[i] != to.fields[i]) return null;
      if (from.corners[i] != to.corners[i]) return null;
      for (final lane in ShapeLane.values) {
        if (lane == ShapeLane.centerX || lane == ShapeLane.centerY) continue;
        if (apart(from.at(i, lane), to.at(i, lane))) return null;
      }
      if (from.at(i, ShapeLane.type) == RawShapeType.squirclePair.shaderIndex) {
        if (apart(from.pairBottomRadiusAt(i), to.pairBottomRadiusAt(i)) ||
            apart(
              from.squircleAt(i, SquircleLane.rightAxis, lower: true),
              to.squircleAt(i, SquircleLane.rightAxis, lower: true),
            )) {
          return null;
        }
      }
      final dx = from.at(i, ShapeLane.centerX) - to.at(i, ShapeLane.centerX);
      final dy = from.at(i, ShapeLane.centerY) - to.at(i, ShapeLane.centerY);
      final distance = dx * dx + dy * dy;
      if (distance > farthest) farthest = distance;
      final cut = from.cuts[i];
      final cutTo = to.cuts[i];
      if (cut == null && cutTo == null) continue;
      if (cut == null || cutTo == null) return null;
      final by = cutTo.outerRect.topLeft - cut.outerRect.topLeft;
      if (!isShapeCutMoved(cutTo, cut, by)) return null;
      if (by.distanceSquared > farthest) farthest = by.distanceSquared;
    }
    return sqrt(farthest);
  }

  // The ring tiles as runs along each row, a run sharing one set of shapes,
  // one list of them and one density, and the deep tiles as rectangles of
  // one look ([deeps]). With an [GlassReach.interiorTexel] the deep tiles
  // are runs too, at that texel and with every shape of their set: a block
  // of them one run where every tile takes the one set, else runs along a
  // row. A deep tile's run or rectangle ends at its block's edge.
  @pragma('vm:unsafe:no-bounds-checks')
  static (List<TileRun>, List<DeepTiles>) _runsOf(
    _TileGrid tiles,
    GlassReach reach, {
    required bool oneSet,
    bool deepsEndAtBlocks = true,
  }) {
    final runs = <TileRun>[];
    final deeps = <DeepTiles>[];
    final _TileGrid(:columns, :rows, :blockColumns) = tiles;
    final wholes = tiles.wholes;
    // Where the blocks bounded tile by tile lie in a row of blocks: the
    // first block of each stretch of them and the one past its last.
    final stretches = Int32List(blockColumns + 1);
    for (var top = 0; top < rows; top += blockTiles) {
      final first = top ~/ blockTiles * blockColumns;
      final tall = min(blockTiles, rows - top);
      var stretched = 0;
      var at = 0;
      while (at < blockColumns) {
        final whole = wholes[first + at];
        if (whole == _Whole.outside) {
          at++;
          continue;
        }
        final column = at * blockTiles;
        if (whole == _Whole.ring) {
          runs.add(
            TileRun(
              top,
              column,
              min(blockTiles, columns - column),
              oneSet ? 0 : tiles.blockSets[first + at],
              reach.coarseTexel,
              TileMembers(tiles.blockLists[first + at]),
              tall,
            ),
          );
          at++;
          continue;
        }
        if (whole == _Whole.deep && reach.interiorTexel > 0 && oneSet) {
          runs.add(
            TileRun(
              top,
              column,
              min(blockTiles, columns - column),
              0,
              reach.interiorTexel,
              TileMembers.whole,
              tall,
            ),
          );
          at++;
          continue;
        }
        var end = at + 1;
        while (end < blockColumns && wholes[first + end] == whole) {
          end++;
        }
        if (whole == _Whole.deep) {
          deeps.add((
            column: column,
            row: top,
            columns: min(columns - column, (end - at) * blockTiles),
            rows: tall,
            look: 0,
          ));
        } else {
          stretches[stretched++] = at;
          stretches[stretched++] = end;
          _rowRuns(
            tiles,
            reach,
            top,
            column,
            end * blockTiles,
            runs,
            deeps,
            deepsEndAtBlocks: deepsEndAtBlocks,
          );
        }
        at = end;
      }
      for (var row = top + 1; row < top + tall; row++) {
        for (var i = 0; i < stretched; i += 2) {
          _rowRuns(
            tiles,
            reach,
            row,
            stretches[i] * blockTiles,
            stretches[i + 1] * blockTiles,
            runs,
            deeps,
            deepsEndAtBlocks: deepsEndAtBlocks,
          );
        }
      }
    }
    return (
      List.unmodifiable(runs),
      reach.interiorTexel > 0 ? const [] : List.unmodifiable(deeps),
    );
  }

  // The runs and deep rectangles of the tiles of [row] from column [from]
  // to [to], each of which holds its own kind.
  @pragma('vm:unsafe:no-bounds-checks')
  static void _rowRuns(
    _TileGrid tiles,
    GlassReach reach,
    int row,
    int from,
    int to,
    List<TileRun> runs,
    List<DeepTiles> deeps, {
    required bool deepsEndAtBlocks,
  }) {
    final GlassReach(:coarseTexel, :interiorTexel) = reach;
    final kinds = tiles.kinds;
    final density = tiles.density;
    final lists = tiles.lists;
    final sets = tiles.sets;
    final looks = tiles.looks;
    const deep = _TileGrid.deep;
    const ring = _TileGrid.ring;
    final last = min(to, tiles.columns);
    // Tile [end] of the buffer is column [end] - [start] of the row.
    final start = row * tiles.columns;
    final stop = start + last;
    var tile = start + from;
    while (tile < stop) {
      final kind = kinds[tile];
      final set = sets[tile];
      var end = tile + 1;
      if (kind == ring) {
        final list = lists[tile];
        final coarse = coarseTexel > 1 && density[tile] == _coarseTexels;
        while (end < stop &&
            end - tile < maxRunTiles &&
            kinds[end] == ring &&
            sets[end] == set &&
            lists[end] == list &&
            (coarseTexel > 1 && density[end] == _coarseTexels) == coarse) {
          end++;
        }
        runs.add(
          TileRun(
            row,
            tile - start,
            end - tile,
            set,
            coarse ? coarseTexel : 1,
            TileMembers(list),
          ),
        );
      } else if (kind == deep) {
        final look = looks[tile];
        final edge = deepsEndAtBlocks
            ? min(stop, start + ((tile - start) ~/ blockTiles + 1) * blockTiles)
            : stop;
        if (interiorTexel > 0) {
          while (end < edge &&
              end - tile < maxRunTiles &&
              kinds[end] == deep &&
              sets[end] == set) {
            end++;
          }
          runs.add(TileRun(row, tile - start, end - tile, set, interiorTexel));
        } else {
          while (end < edge && kinds[end] == deep && looks[end] == look) {
            end++;
          }
          deeps.add((
            column: tile - start,
            row: row,
            columns: end - tile,
            rows: 1,
            look: look,
          ));
        }
      }
      tile = end;
    }
  }

  /// Whether one atlas holds it: what an inward reach of 1 leaves too large
  /// does not fit.
  bool get fits => layout.height <= AtlasLayout.maxSize;

  /// How far each shape may move from where it was tiled with the tiling
  /// still holding ([held]).
  final double slack;

  // The tiling this one holds for other shapes, if it is held.
  final Tiling? _tiled;

  late final _Strips _strips = _Strips(runs);

  /// Where the atlas holds this tiling's table and strips: about as wide as
  /// it is tall.
  late final AtlasLayout layout = _tiled?.layout ?? AtlasLayout._of(this);

  /// [layout] packed into an atlas [width] texels wide instead, or null
  /// where no strip or table fits that width or the atlas grows too tall.
  /// A page (FlutterGpuGeometryRenderer) asks the same width frame after
  /// frame, so the last answer is kept.
  AtlasLayout? layoutIn(int width) {
    final tiled = _tiled;
    if (tiled != null) return tiled.layoutIn(width);
    if (width == layout.width) return layout;
    if (_packed[this] case final packed? when packed.width == width) {
      return packed;
    }
    if (width < AtlasLayout._leastWidth(this)) return null;
    final packed = AtlasLayout._of(this, width: width);
    if (packed.height > AtlasLayout.maxSize) return null;
    return _packed[this] = packed;
  }

  static final Expando<AtlasLayout> _packed = Expando();

  static int _tilesOver(int pixels) => max(1, (pixels + size - 1) ~/ size);

  /// A rounded box that shape [i] of [shapes] holds, in the shape's own
  /// axes about its center: half its width, half its height and its corner
  /// radius; null where none is known to lie inside it. The bound a tile is
  /// called deep by, for a shader that works the shape out itself.
  static (double, double, double)? innerBoxOf(ShapeSet shapes, int i) {
    final bounds = _ShapeBounds.of(shapes, i);
    if (bounds._ellipse) {
      final minor = min(bounds.halfWidth, bounds.halfHeight);
      return minor > 0 ? (minor, minor, minor) : null;
    }
    if (bounds.innerRadius == double.infinity) return null;
    return (
      bounds.halfWidth - bounds.inset,
      bounds.halfHeight - bounds.inset,
      bounds.innerRadius,
    );
  }

  /// How far from the silhouette texels are exact.
  final GlassReach reach;

  /// The shapes tiled, in buffer pixels; for a [field], the shapes its looks
  /// come from, else empty.
  final ShapeSet shapes;

  /// The fused body tiled, if any.
  final BufferField? field;

  /// Tile edge in buffer pixels.
  static const int size = atlasTileSize;

  /// The longest side a buffer of one atlas has, in pixels: its table holds a
  /// texel a tile.
  static const int longestSide =
      (AtlasLayout.maxSize - AtlasLayout._tableRow - 1) * size;

  /// The longest run: short strips fill an atlas row with little left over.
  static const int maxRunTiles = 8;

  /// [shapes] as one draw evaluates them: the first
  /// [geometryMaxShapesPerDraw], and how many past them it drops.
  static (ShapeSet, int) oneDraw(ShapeSet shapes) =>
      shapes.count <= geometryMaxShapesPerDraw
      ? (shapes, 0)
      : (
          shapes.take(geometryMaxShapesPerDraw),
          shapes.count - geometryMaxShapesPerDraw,
        );

  /// The side of a block in tiles: smooth coarse content is tiled in
  /// blocks, each one run ([TileRun.tall]).
  static const int blockTiles = 4;

  // What a tile's density says: its texels coarse, or one a pixel.
  static const int _coarseTexels = 0;
  static const int _fineTexels = 1;

  /// The most shapes a run lists ([TileRun.members]): what one vertex
  /// carries to the geometry pass.
  static const int maxListed = 4;

  /// Tiles along x.
  final int columns;

  /// Tiles along y.
  final int rows;

  /// The ring tiles, row by row.
  final List<TileRun> runs;

  /// The deep tiles as rectangles of one look.
  final List<DeepTiles> deeps;

  /// The shapes each run evaluates, in chain order: whole blend groups, or
  /// of groups of too many shapes the ones that change the scene there. A
  /// buffer of at most [geometryMaxShapesPerDraw] shapes has one set: all of
  /// them.
  final List<List<int>> shapeSets;

  /// Shapes left out of a set that had more than
  /// [geometryMaxShapesPerDraw] changing one tile, which takes the nearest.
  final int droppedShapes;

  /// Whether the pixels of [run] evaluate a shape that is read from a texture
  /// ([ShapeSet.texelsAt]).
  bool readsTexels(TileRun run) {
    final set = shapeSets[run.shapes];
    final members = run.members;
    if (members.isWhole) return set.any((i) => shapes.texelsAt(i) != null);
    for (var slot = 0; slot < maxListed; slot++) {
      final place = members.placeAt(slot);
      if (place < 0) return false;
      if (shapes.texelsAt(set[place]) != null) return true;
    }
    return false;
  }

  /// The looks the atlas carries beside the geometry, where the shapes' looks
  /// differ.
  final ShapeLooks? looks;

  /// The kind of every tile, row by row, as the [runs] and [deeps] cover
  /// them.
  @visibleForTesting
  late final List<TileKind> kinds = _spread(
    TileKind.outside,
    ofRun: (run) =>
        run.texel == reach.interiorTexel ? TileKind.deep : TileKind.ring,
    ofDeep: (_) => TileKind.deep,
  );

  /// The kind of the tile at [column], [row].
  @visibleForTesting
  TileKind kindAt(int column, int row) => kinds[row * columns + column];

  /// The look of the deep tile at [column], [row].
  @visibleForTesting
  int deepLookAt(int column, int row) => _looks[row * columns + column];

  late final List<int> _looks = _spread(
    0,
    ofRun: (_) => 0,
    ofDeep: (deep) => deep.look,
  );

  List<T> _spread<T>(
    T rest, {
    required T Function(TileRun) ofRun,
    required T Function(DeepTiles) ofDeep,
  }) {
    final tiles = List.filled(columns * rows, rest);
    void fill(int column, int row, int across, int down, T value) {
      for (var y = row; y < row + down; y++) {
        final from = y * columns + column;
        tiles.fillRange(from, from + across, value);
      }
    }

    for (final run in runs) {
      fill(run.column, run.row, run.length, run.tall, ofRun(run));
    }
    for (final deep in deeps) {
      fill(deep.column, deep.row, deep.columns, deep.rows, ofDeep(deep));
    }
    return tiles;
  }

  // A deep tile reads one look only where one look's shapes alone weigh in:
  // a shape's weight in a smooth union is gone once its distance exceeds the
  // deepest member's by the blend, and a group's own fold lowers it by at
  // most its smoothing, so a shape weighs in only within its group's blends
  // and their smoothing (lookReach), and on the glass of another group as far
  // as it draws around its edge. Other deep tiles turn ring and are
  // evaluated; so does a deep tile of a field no shape reaches. Returns each
  // deep tile's look.
  @pragma('vm:unsafe:no-bounds-checks')
  static void _lookKinds(
    List<_ShapeBounds> bounds,
    List<_ShapeBounds> blocks,
    _ShapeGroups groups,
    ShapeLooks looks,
    GlassReach reach,
    _TileGrid tiles,
  ) {
    const mixed = 0xff;
    final _TileGrid(:columns, :rows, :blockColumns, :blockRows) = tiles;
    final wholes = tiles.wholes;
    final kinds = tiles.kinds;
    // One past the look that alone reaches a tile, 0 where none does.
    final owners = tiles.looks;
    for (var row = 0; row < blockRows; row++) {
      for (var column = 0; column < blockColumns; column++) {
        if (wholes[row * blockColumns + column] == _Whole.deep) {
          tiles.cut(column, row, _TileGrid.deep);
        }
      }
    }
    for (var i = 0; i < bounds.length; i++) {
      final weighs = max(groups.lookReach(i), reach.outward);
      final look = looks.lookOf[i] + 1;
      final (c0, r0, c1, r1) = blocks[i].tileSpan(
        weighs,
        blockColumns,
        blockRows,
      );
      for (var row = r0; row <= r1; row++) {
        for (var column = c0; column <= c1; column++) {
          if (wholes[row * blockColumns + column] != _Whole.byTile ||
              blocks[i].lowerOverTile(column, row) >= weighs) {
            continue;
          }
          final everywhere = blocks[i].upperOverTile(column, row) < weighs;
          final right = min(columns, (column + 1) * blockTiles);
          final bottom = min(rows, (row + 1) * blockTiles);
          for (var y = row * blockTiles; y < bottom; y++) {
            for (var x = column * blockTiles; x < right; x++) {
              final tile = y * columns + x;
              final owner = owners[tile];
              if (kinds[tile] != _TileGrid.deep ||
                  owner == mixed ||
                  owner == look) {
                continue;
              }
              if (everywhere || bounds[i].lowerOverTile(x, y) < weighs) {
                owners[tile] = owner == 0 ? look : mixed;
              }
            }
          }
        }
      }
    }
    // Such a tile keeps one texel a pixel: looks of different groups meet at
    // a hard seam.
    for (var row = 0; row < rows; row++) {
      for (var column = 0; column < columns; column++) {
        if (wholes[row ~/ blockTiles * blockColumns + column ~/ blockTiles] !=
            _Whole.byTile) {
          column += blockTiles - 1;
          continue;
        }
        final tile = row * columns + column;
        if (kinds[tile] != _TileGrid.deep) continue;
        final owner = owners[tile];
        if (owner == 0 || owner == mixed) {
          kinds[tile] = _TileGrid.ring;
          tiles.density[tile] = _fineTexels;
        } else {
          owners[tile] = owner - 1;
        }
      }
    }
  }

  // Each tile's kind, and whether it keeps one texel a pixel.
  //
  // A field's body is bilinear between its nodes, which a linear read of
  // coarse texels follows where the nodes lie at least a texel apart and
  // their gradients agree. Where the gradients over a tile turn against
  // one another, a ridge of the body or a corner the grid barely resolves,
  // the tile keeps one texel a pixel. NEAR, within what the grid resolves:
  // the body creases along the grid's lines, and a coarse texel across a
  // crease rounds it by up to the texel's side times the gradient's turn
  // there over four, the same order as the grid's own sag between nodes:
  // a sixth of a pixel on a corner six nodes in radius, half a pixel in
  // the tightest neck a grid holds.
  @pragma('vm:unsafe:no-bounds-checks')
  static void _fieldKinds(
    BufferField field,
    _TileGrid tiles,
    GlassReach reach,
  ) {
    final _TileGrid(:columns, :rows) = tiles;
    final kinds = tiles.kinds;
    final density = tiles.density;
    final (xx, xy, yx, yy, dx, dy) = field.bufferToGrid;
    final LiquidGlassField(:samples, columns: cols, rows: nodeRows, :step) =
        field.field;
    final distanceScale = field.distanceScale;
    final coarse =
        reach.coarseTexel > 1 && step * distanceScale >= reach.coarseTexel;
    // In the field's own units, so a node's distance is compared as read.
    final outward = reach.outward / distanceScale;
    final inward = -reach.inward / distanceScale;
    const agreement = _fieldAgreement * _fieldAgreement;
    final lastColumn = cols - 1;
    final lastRow = nodeRows - 1;
    const ring = _TileGrid.ring;
    // Bilinear values stay within their nodes, and the field pass clamps to
    // the grid, so the nodes over a tile, and over its strip's apron, bound it.
    // Most of a body is deep: a block of tiles is asked before its tiles are.
    final apron = reach.coarseTexel / 2;
    final perX = xx.abs() + xy.abs();
    final perY = yx.abs() + yy.abs();
    final spanX = perX * (size / 2 + apron);
    final spanY = perY * (size / 2 + apron);
    const blockSize = size * blockTiles;
    final blockSpanX = perX * (blockSize / 2 + apron);
    final blockSpanY = perY * (blockSize / 2 + apron);
    for (var top = 0; top < rows; top += blockTiles) {
      final bottom = min(rows, top + blockTiles);
      final blockY = top * size + blockSize / 2;
      for (var left = 0; left < columns; left += blockTiles) {
        final right = min(columns, left + blockTiles);
        final blockX = left * size + blockSize / 2;
        final blockGx = xx * blockX + xy * blockY + dx;
        final blockGy = yx * blockX + yy * blockY + dy;
        final whole = _fieldKindOver(
          samples,
          cols,
          _nodeAt((blockGx - blockSpanX).floor(), lastColumn),
          _nodeAt((blockGy - blockSpanY).floor(), lastRow),
          _nodeAt((blockGx + blockSpanX).ceil(), lastColumn),
          _nodeAt((blockGy + blockSpanY).ceil(), lastRow),
          outward: outward,
          inward: inward,
        );
        for (var y = top; y < bottom; y++) {
          final first = y * columns;
          if (whole != ring) {
            kinds.fillRange(first + left, first + right, whole);
            continue;
          }
          final tileY = (y + 0.5) * size;
          for (var x = left; x < right; x++) {
            final tile = first + x;
            final tileX = (x + 0.5) * size;
            final gx = xx * tileX + xy * tileY + dx;
            final gy = yx * tileX + yy * tileY + dy;
            final i0 = _nodeAt((gx - spanX).floor(), lastColumn);
            final j0 = _nodeAt((gy - spanY).floor(), lastRow);
            final i1 = _nodeAt((gx + spanX).ceil(), lastColumn);
            final j1 = _nodeAt((gy + spanY).ceil(), lastRow);
            final kind = _fieldKindOver(
              samples,
              cols,
              i0,
              j0,
              i1,
              j1,
              outward: outward,
              inward: inward,
            );
            kinds[tile] = kind;
            if (kind != ring) continue;
            if (!coarse) {
              density[tile] = _fineTexels;
              continue;
            }
            // Only a ring tile has texels to keep fine or coarse.
            var sumX = 0.0;
            var sumY = 0.0;
            var lengths = 0.0;
            for (var j = j0; j <= j1; j++) {
              final from = (j * cols + i0) * 4;
              final to = (j * cols + i1) * 4;
              for (var at = from; at <= to; at += 4) {
                final nx = samples[at + 1];
                final ny = samples[at + 2];
                sumX += nx;
                sumY += ny;
                lengths += sqrt(nx * nx + ny * ny);
              }
            }
            density[tile] =
                sumX * sumX + sumY * sumY < agreement * lengths * lengths
                ? _fineTexels
                : _coarseTexels;
          }
        }
      }
    }
  }

  @pragma('vm:prefer-inline')
  static int _nodeAt(int at, int last) => at < 0
      ? 0
      : at > last
      ? last
      : at;

  // What lies under the nodes from ([i0], [j0]) to ([i1], [j1]): all of it at
  // [outward] or past it, all of it at [inward] or deeper, or the edge.
  @pragma('vm:unsafe:no-bounds-checks')
  static int _fieldKindOver(
    Float32List samples,
    int columns,
    int i0,
    int j0,
    int i1,
    int j1, {
    required double outward,
    required double inward,
  }) {
    var isOutside = true;
    var isDeep = true;
    for (var j = j0; j <= j1; j++) {
      final to = (j * columns + i1) * 4;
      for (var at = (j * columns + i0) * 4; at <= to; at += 4) {
        final distance = samples[at];
        if (distance < outward) isOutside = false;
        if (distance > inward) isDeep = false;
      }
      if (!isOutside && !isDeep) return _TileGrid.ring;
    }
    return isOutside ? _TileGrid.outside : _TileGrid.deep;
  }

  // How much of their summed length the gradients of a tile's nodes keep
  // when added as vectors, at least, for the tile to take coarse texels:
  // 0.8 is a corner turning through about 130 degrees over the tile.
  static const double _fieldAgreement = 0.8;

  // Which shapes each evaluated tile takes, as the place of their set among
  // the sets returned, and how many shapes the fullest tile leaves out.
  static (List<List<int>>, int) _shapeSets(
    _Classifier classifier,
    List<_ShapeBounds> bounds,
    _ShapeGroups groups,
    GlassReach reach,
    _TileGrid tiles, {
    required bool looks,
  }) {
    final count = bounds.length;
    if (count <= geometryMaxShapesPerDraw) {
      return ([List<int>.generate(count, (i) => i, growable: false)], 0);
    }
    final _TileGrid(:columns, :rows, :blockColumns, :blockRows) = tiles;
    final kinds = tiles.kinds;
    final wholes = tiles.wholes;
    final interior = reach.interiorTexel > 0;
    if (interior) {
      for (var row = 0; row < blockRows; row++) {
        for (var column = 0; column < blockColumns; column++) {
          if (wholes[row * blockColumns + column] == _Whole.deep) {
            tiles.cut(column, row, _TileGrid.deep);
          }
        }
      }
    }
    // A group reaches a pixel only where its smoothed union can come within
    // the outward reach, or its look can weigh in, so a ring tile evaluates
    // every group that can; whole groups keep the chain's order exact.
    //
    // A tile's groups are a path through a tree of them: the shapes come in
    // chain order, so each tile meets its groups in order.
    final reached = tiles.sets;
    final paths = <(int, int)>[(0, -1)];
    final onward = <(int, int), int>{};
    int onto(int path, int group) => onward.putIfAbsent((path, group), () {
      paths.add((path, group));
      return paths.length - 1;
    });
    for (var i = 0; i < count; i++) {
      final shape = bounds[i];
      final group = groups.groupOf[i];
      final reachOut = max(
        reach.outward + groups.smoothing(i) + groups.blendOf(group),
        looks ? groups.lookReach(i) : 0.0,
      );
      final (c0, r0, c1, r1) = shape.tileSpan(reachOut, columns, rows);
      // Tiles side by side came by the same path, but for a few.
      var from = -1;
      var to = -1;
      for (var row = r0; row <= r1; row++) {
        final blocks = row ~/ blockTiles * blockColumns;
        for (var column = c0; column <= c1; column++) {
          if (wholes[blocks + column ~/ blockTiles] != _Whole.byTile) {
            column |= blockTiles - 1;
            continue;
          }
          final tile = row * columns + column;
          final kind = kinds[tile];
          if (kind == _TileGrid.outside ||
              (kind == _TileGrid.deep && !interior)) {
            continue;
          }
          final path = reached[tile];
          if (paths[path].$2 == group ||
              shape.lowerOverTile(column, row) >= reachOut) {
            continue;
          }
          if (path != from) {
            from = path;
            to = onto(path, group);
          }
          reached[tile] = to;
        }
      }
    }
    // Only the group that claimed it reaches a block of the ring.
    final _TileGrid(:blockSets, :claims) = tiles;
    final blocks = blockColumns * blockRows;
    for (var block = 0; block < blocks; block++) {
      if (wholes[block] == _Whole.ring) {
        blockSets[block] = onto(0, claims[block]);
      }
    }
    final sets = <List<int>>[];
    HashMap<List<int>, int> indexed() =>
        HashMap(equals: listEquals, hashCode: Object.hashAll);
    final index = indexed();
    // The sets of whole groups, none of which grows as those of [sharedSet]
    // do: a block of the ring names its shapes by their places in one.
    final ofGroups = indexed();
    const unknown = -1;
    const crowded = -2;
    final setOf = Int32List(paths.length)..fillRange(0, paths.length, unknown);
    // Where the groups of a tile hold more shapes than a draw evaluates, it
    // takes the shapes that change its block, or where those are too many
    // too, the ones that change the tile itself. Such blocks share a set
    // while a draw evaluates the shapes of all: one that changes nothing
    // over a block leaves its scene as it was. Only the sets made last are
    // tried, which hold the tiles nearby: a crowd of 60 shapes makes hundreds,
    // and trying all of them for every tile took half of its tiling.
    final setOfBlock = HashMap<int, int>();
    const tried = 8;
    final shared = <int>[];
    var dropped = 0;
    int sharedSet(List<int> members) => index.putIfAbsent(members, () {
      var fullest = -1;
      var held = 0;
      for (final set in shared.reversed.take(tried)) {
        final both = _countOfBoth(sets[set], members);
        if (both <= held) continue;
        if (sets[set].length + members.length - both >
            geometryMaxShapesPerDraw) {
          continue;
        }
        fullest = set;
        held = both;
      }
      if (fullest < 0) {
        shared.add(sets.length);
        sets.add(members);
        return sets.length - 1;
      }
      sets[fullest] = {...sets[fullest], ...members}.toList()..sort();
      return fullest;
    });

    int crowdedSet(int column, int row) {
      final blockColumn = column ~/ blockTiles;
      final blockRow = row ~/ blockTiles;
      final ofBlock = setOfBlock.putIfAbsent(
        blockRow * blockColumns + blockColumn,
        () {
          final members = classifier.changingBlock(blockColumn, blockRow);
          return members.length > geometryMaxShapesPerDraw
              ? crowded
              : sharedSet(members);
        },
      );
      if (ofBlock != crowded) return ofBlock;
      final members = classifier.changingTile(column, row);
      if (members.length > geometryMaxShapesPerDraw) {
        dropped = max(dropped, members.length - geometryMaxShapesPerDraw);
        members
          ..sort(
            (a, b) => bounds[a]
                .lowerOverTile(column, row)
                .compareTo(bounds[b].lowerOverTile(column, row)),
          )
          ..length = geometryMaxShapesPerDraw
          ..sort();
      }
      return sharedSet(members);
    }

    int setOn(int path) {
      if (setOf[path] == unknown) {
        final along = <int>[];
        for (var at = path; at != 0; at = paths[at].$1) {
          along.add(paths[at].$2);
        }
        final members = [
          for (final group in along.reversed) ...groups.members[group],
        ];
        setOf[path] = members.length > geometryMaxShapesPerDraw
            ? crowded
            : ofGroups.putIfAbsent(members, () {
                sets.add(members);
                return index[members] = sets.length - 1;
              });
      }
      return setOf[path];
    }

    for (var row = 0; row < rows; row++) {
      final blocks = row ~/ blockTiles * blockColumns;
      for (var column = 0; column < columns; column++) {
        final block = blocks + column ~/ blockTiles;
        if (wholes[block] != _Whole.byTile) {
          if (wholes[block] == _Whole.ring && row % blockTiles == 0) {
            blockSets[block] = setOn(blockSets[block]);
          }
          column += blockTiles - 1;
          continue;
        }
        final tile = row * columns + column;
        final kind = kinds[tile];
        if (kind == _TileGrid.outside ||
            (kind == _TileGrid.deep && !interior)) {
          reached[tile] = 0;
          continue;
        }
        final set = setOn(reached[tile]);
        reached[tile] = set == crowded ? crowdedSet(column, row) : set;
      }
    }
    return (sets, dropped);
  }

  // How many shapes [a] and [b] share, each in chain order.
  static int _countOfBoth(List<int> a, List<int> b) {
    var both = 0;
    for (var i = 0, j = 0; i < a.length && j < b.length;) {
      final order = a[i] - b[j];
      if (order == 0) both++;
      if (order <= 0) i++;
      if (order >= 0) j++;
    }
    return both;
  }
}

/// A rectangle of deep tiles of one look ([Tiling.deeps]), in tiles.
typedef DeepTiles = ({int column, int row, int columns, int rows, int look});
