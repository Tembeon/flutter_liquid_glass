part of 'geometry_tiling.dart';

/// What a block of tiles is as a whole.
abstract final class _Whole {
  /// Nothing: its tiles differ.
  static const int byTile = 0;

  /// Past every reach.
  static const int outside = 1;

  /// Crossed by the ring without a fold: one run of coarse texels.
  static const int ring = 2;

  /// Deeper than the inward reach throughout.
  static const int deep = 3;
}

/// The tiles of the buffer being tiled, row-major, and the blocks of
/// [Tiling.blockTiles] x [Tiling.blockTiles] tiles they lie in.
///
/// Every buffer is tiled in the same arrays, one after another, so a frame
/// allocates none. A tile's entries hold only in a block that is
/// [_Whole.byTile], which [cut] clears for them; in any other they are what
/// an earlier buffer left.
final class _TileGrid {
  factory _TileGrid(int columns, int rows) {
    final blocks = _blocksOver(columns) * _blocksOver(rows);
    final tiles = columns * rows;
    var arrays = _arrays;
    if (arrays.wholes.length < blocks || arrays.kinds.length < tiles) {
      _arrays = arrays = _TileArrays(
        blocks: max(blocks, arrays.wholes.length),
        tiles: max(tiles, arrays.kinds.length),
      );
    }
    return _TileGrid._(columns, rows, arrays);
  }

  _TileGrid._(this.columns, this.rows, _TileArrays arrays)
    : blockColumns = _blocksOver(columns),
      blockRows = _blocksOver(rows),
      wholes = arrays.wholes,
      blockLists = arrays.blockLists,
      blockSets = arrays.blockSets,
      claims = arrays.claims,
      kinds = arrays.kinds,
      density = arrays.density,
      lists = arrays.lists,
      listed = arrays.listed,
      seamGroups = arrays.seamGroups,
      sets = arrays.sets,
      looks = arrays.looks;

  static _TileArrays _arrays = _TileArrays(blocks: 0, tiles: 0);

  static int _blocksOver(int tiles) =>
      (tiles + Tiling.blockTiles - 1) ~/ Tiling.blockTiles;

  final int columns;
  final int rows;
  final int blockColumns;
  final int blockRows;

  static const int outside = 0;
  static const int deep = 1;
  static const int ring = 2;

  /// What each block is as a whole ([_Whole]).
  final Uint8List wholes;

  /// The list of the shapes a [_Whole.ring] block evaluates, and the set they
  /// are of.
  final Uint32List blockLists;
  final Int32List blockSets;

  /// The group that claimed each block.
  final Int32List claims;

  /// Each tile's kind, its density and its list ([TileRun.members]), and how
  /// many shapes that list would hold.
  final Uint8List kinds;
  final Uint8List density;
  final Uint32List lists;
  final Uint8List listed;

  /// The first group near each tile, or -1.
  final Int32List seamGroups;

  /// The set of shapes each tile evaluates ([Tiling.shapeSets]).
  final Int32List sets;

  /// The look of each deep tile.
  final Uint8List looks;

  static const int unclaimed = -1;
  static const int contested = -2;

  /// Has no group claim a block: every block is outside.
  void clear() {
    final blocks = blockColumns * blockRows;
    claims.fillRange(0, blocks, unclaimed);
    wholes.fillRange(0, blocks, _Whole.outside);
  }

  /// Has every tile hold its own kind and density, which the caller writes,
  /// and evaluate every shape.
  void cutAll() {
    final tiles = columns * rows;
    wholes.fillRange(0, blockColumns * blockRows, _Whole.byTile);
    lists.fillRange(0, tiles, 0);
    sets.fillRange(0, tiles, 0);
    looks.fillRange(0, tiles, 0);
  }

  /// Has block [column], [row] hold its tiles one by one, each of [kind].
  @pragma('vm:unsafe:no-bounds-checks')
  void cut(int column, int row, int kind) {
    final block = row * blockColumns + column;
    claims[block] = contested;
    wholes[block] = _Whole.byTile;
    final left = column * Tiling.blockTiles;
    final right = min(columns, left + Tiling.blockTiles);
    final bottom = min(rows, (row + 1) * Tiling.blockTiles);
    for (var y = row * Tiling.blockTiles; y < bottom; y++) {
      final end = y * columns + right;
      for (var tile = y * columns + left; tile < end; tile++) {
        kinds[tile] = kind;
        density[tile] = Tiling._coarseTexels;
        lists[tile] = 0;
        listed[tile] = 0;
        seamGroups[tile] = -1;
        sets[tile] = 0;
        looks[tile] = 0;
      }
    }
  }
}

/// The arrays of a [_TileGrid].
final class _TileArrays {
  _TileArrays({required int blocks, required int tiles})
    : wholes = Uint8List(blocks),
      blockLists = Uint32List(blocks),
      blockSets = Int32List(blocks),
      claims = Int32List(blocks),
      kinds = Uint8List(tiles),
      density = Uint8List(tiles),
      lists = Uint32List(tiles),
      listed = Uint8List(tiles),
      seamGroups = Int32List(tiles),
      sets = Int32List(tiles),
      looks = Uint8List(tiles);

  final Uint8List wholes;
  final Uint32List blockLists;
  final Int32List blockSets;
  final Int32List claims;
  final Uint8List kinds;
  final Uint8List density;
  final Uint32List lists;
  final Uint8List listed;
  final Int32List seamGroups;
  final Int32List sets;
  final Uint8List looks;
}
