part of 'geometry_tiling.dart';

/// The blend groups of a [ShapeSet]: shapes in chain order, a negative blend
/// marker starting each group.
final class _ShapeGroups {
  _ShapeGroups._(
    this.groupOf,
    this.members,
    this._blends,
    this._blendSums,
    this._smoothing,
  );

  factory _ShapeGroups.of(ShapeSet shapes) {
    final groupOf = Int32List(shapes.count);
    final members = <List<int>>[];
    final blends = <double>[];
    final sums = <double>[];
    for (var i = 0; i < shapes.count; i++) {
      if (shapes.startsGroupAt(i) || members.isEmpty) {
        members.add(<int>[]);
        blends.add(0);
        sums.add(0);
      } else {
        blends.last = max(blends.last, shapes.blendAt(i));
        sums.last += shapes.blendAt(i);
      }
      members.last.add(i);
      groupOf[i] = members.length - 1;
    }
    return _ShapeGroups._(
      groupOf,
      members,
      blends,
      sums,
      [for (final group in members) shapes.smoothingOf(group)],
    );
  }

  final Int32List groupOf;
  final List<List<int>> members;
  final List<double> _blends;
  final List<double> _blendSums;
  final List<double> _smoothing;

  /// How far below its nearest member [group]'s union can reach.
  double smoothingOf(int group) => _smoothing[group];

  /// The largest smooth-union radius in [group]: a member changes the union
  /// only where its distance comes within this of the rest's.
  double blendOf(int group) => _blends[group];

  /// How far below its nearest member a shape's group can reach.
  double smoothing(int shape) => _smoothing[groupOf[shape]];

  /// How far outside a shape its look can weigh in: its group's blends, the
  /// depth their fold reaches below them, and a pixel.
  double lookReach(int shape) =>
      _blendSums[groupOf[shape]] + smoothing(shape) + 1;
}

/// Classifies the tiles of a buffer group by group.
///
/// A tile is outside or deep where the bounds of its groups' unions prove
/// every pixel is, and ring elsewhere. A ring tile keeps one texel a pixel
/// where two groups meet, where two members of a group with a narrow blend
/// meet, where three with any blend do, or where a shape's distance or normal
/// folds. A wide blend does not fold the union of two: the blend narrows as
/// the members' normals agree, so the turn of the normal across a seam stays
/// within a texel's worth. But halfway between two that face each other the
/// normal of their union turns over, and how far a third blends into it, up to
/// pixels of its distance, turns with it.
///
/// Each tile also gets its list of shapes ([TileRun.members]), for a
/// buffer whose shapes fit one draw: the members of each group that change
/// the group's union somewhere over the tile ([_chain]).
///
/// A group is bounded over blocks of [blockTiles] x [blockTiles] tiles
/// first: what holds over a block holds for each of its tiles, so a block
/// past every reach is skipped, a deep block is deep throughout, and the
/// tiles of any other bound only the members that change the block.
///
/// A block only one group reaches is not bounded tile by tile where it is
/// one thing as a whole: deep, past the ring, or crossed by the ring
/// without a fold. The last is one piece of coarse texels, which hold
/// what its outside and deep tiles would have held as constants. That is
/// most of a large smooth outline, for a few more coarse texels where the
/// ring only clips a block.
final class _Classifier {
  _Classifier(
    this.tiles,
    this._tileBounds, {
    required GlassReach reach,
    required this.listable,
  }) : _near = _Near(reach);

  static const int blockTiles = Tiling.blockTiles;

  final _TileGrid tiles;
  final List<_ShapeBounds> _tileBounds;
  final bool listable;

  // What each group was added with, for a block it claimed that another
  // group reaches after all.
  final List<List<int>> _members = [];
  final List<List<_ShapeBounds>> _blockBounds = [];
  final List<bool> _sharp = [];
  final _Near _near;

  // What [_chain] found last: the places of the members it kept, and the
  // union's bounds.
  Int32List _kept = Int32List(0);
  double _lower = 0;
  double _upper = 0;

  final List<_ShapeBounds> _shapes = [];
  final List<int> _indices = [];

  /// Classifies the tiles [group] reaches: its [members] in chain order,
  /// bounded over blocks by [blocks]. Their union lies at most [smoothing]
  /// below its nearest member, and folds where two of them meet if their
  /// blend is [sharp], else where three do.
  @pragma('vm:unsafe:no-bounds-checks')
  void add(
    int group,
    List<int> members, {
    required List<_ShapeBounds> blocks,
    required double smoothing,
    required bool sharp,
  }) {
    final count = members.length;
    if (_kept.length < count) _kept = Int32List(count);
    final reach = max(_near.blended, _near.seamReach);
    final _TileGrid(:blockColumns, :blockRows) = tiles;
    final claims = tiles.claims;
    final wholes = tiles.wholes;
    var c0 = blockColumns;
    var r0 = blockRows;
    var c1 = -1;
    var r1 = -1;
    final shapes = <_ShapeBounds>[];
    for (final i in members) {
      final (left, top, right, bottom) = blocks[i].tileSpan(
        reach + smoothing,
        blockColumns,
        blockRows,
      );
      c0 = min(c0, left);
      r0 = min(r0, top);
      c1 = max(c1, right);
      r1 = max(r1, bottom);
      shapes.add(blocks[i]);
    }
    _members.add(members);
    _blockBounds.add(shapes);
    _sharp.add(sharp);
    for (var row = r0; row <= r1; row++) {
      for (var column = c0; column <= c1; column++) {
        var kept = 1;
        var over = 0;
        if (count == 1) {
          over = shapes[0].over(column, row, _near);
          if (over == 0) continue;
          _kept[0] = 0;
        } else {
          kept = _chain(shapes, count, column, row);
          if (_lower >= reach) continue;
        }
        final block = row * blockColumns + column;
        final claim = claims[block];
        if (claim == _TileGrid.unclaimed) {
          final whole = count == 1
              ? _wholeAlone(over)
              : _whole(shapes, kept, column, row, sharp);
          if (whole != _Whole.byTile) {
            claims[block] = group;
            wholes[block] = whole;
            var list = TileMembers.whole;
            if (whole == _Whole.ring && kept <= Tiling.maxListed) {
              for (var k = 0; k < kept; k++) {
                list = list.withMember(
                  k,
                  listable ? members[_kept[k]] : _kept[k],
                  startsGroup: k == 0,
                );
              }
            }
            tiles.blockLists[block] = list.word;
            continue;
          }
        }
        if (claim != _TileGrid.contested) {
          tiles.cut(column, row, _TileGrid.outside);
        }
        if (claim >= 0) {
          // Two groups meet here after all: the first is bounded tile by
          // tile like this one.
          _boundTiles(
            claim,
            _chain(_blockBounds[claim], _members[claim].length, column, row),
            column,
            row,
          );
          kept = _chain(shapes, count, column, row);
        }
        _boundTiles(group, kept, column, row);
      }
    }
  }

  // Whether a union can fold where [kept] members of a group change it, whose
  // blend is [sharp] or wide.
  static bool _unionFolds(int kept, {required bool sharp}) =>
      kept > (sharp ? 1 : 2);

  int _wholeAlone(int over) {
    if (over & _Near.deep != 0) return _Whole.deep;
    if (over & _Near.ring == 0) return _Whole.outside;
    return !_near.coarse || over & _Near.folds != 0
        ? _Whole.byTile
        : _Whole.ring;
  }

  int _whole(
    List<_ShapeBounds> shapes,
    int kept,
    int column,
    int row,
    bool sharp,
  ) {
    if (_upper <= -_near.inward) return _Whole.deep;
    if (_lower >= _near.outward) return _Whole.outside;
    if (!_near.coarse || shapes.length > geometryMaxShapesPerDraw) {
      return _Whole.byTile;
    }
    if (_unionFolds(kept, sharp: sharp)) return _Whole.byTile;
    for (var k = 0; k < kept; k++) {
      if (shapes[_kept[k]].foldsOverTile(column, row)) return _Whole.byTile;
    }
    return _Whole.ring;
  }

  // Bounds the tiles of block [column], [row] for [group], whose [kept]
  // members [_chain] just found over the block.
  @pragma('vm:unsafe:no-bounds-checks')
  void _boundTiles(int group, int kept, int column, int row) {
    final members = _members[group];
    final _TileGrid(:columns, :rows) = tiles;
    final left = column * blockTiles;
    final top = row * blockTiles;
    final right = min(columns, left + blockTiles) - 1;
    final bottom = min(rows, top + blockTiles) - 1;
    if (kept == 1) {
      final i = members[_kept[0]];
      _alone(group, _tileBounds[i], i, left, top, right, bottom);
      return;
    }
    if (_upper <= -_near.inward) {
      for (var y = top; y <= bottom; y++) {
        for (var x = left; x <= right; x++) {
          final tile = y * columns + x;
          _meet(tile, group);
          for (var k = 0; k < kept; k++) {
            _list(tile, members[_kept[k]], starts: k == 0);
          }
          tiles.kinds[tile] = _TileGrid.deep;
        }
      }
      return;
    }
    _shapes.clear();
    _indices.clear();
    for (var k = 0; k < kept; k++) {
      final i = members[_kept[k]];
      _shapes.add(_tileBounds[i]);
      _indices.add(i);
    }
    _several(group, left, top, right, bottom, sharp: _sharp[group]);
  }

  @pragma('vm:unsafe:no-bounds-checks')
  void _meet(int tile, int group) {
    final other = tiles.seamGroups[tile];
    if (other < 0) {
      tiles.seamGroups[tile] = group;
    } else if (other != group) {
      tiles.density[tile] = Tiling._fineTexels;
    }
  }

  @pragma('vm:unsafe:no-bounds-checks')
  void _list(int tile, int shape, {required bool starts}) {
    if (!listable) return;
    final count = tiles.listed[tile];
    if (count > Tiling.maxListed) return;
    tiles.listed[tile] = count + 1;
    tiles.lists[tile] = count == Tiling.maxListed
        ? TileMembers.whole.word
        : TileMembers(
            tiles.lists[tile],
          ).withMember(count, shape, startsGroup: starts).word;
  }

  // The tiles [left], [top] to [right], [bottom] where [shape], shape
  // [index] of the buffer, is the one member of [group] that changes its
  // union.
  @pragma('vm:unsafe:no-bounds-checks')
  void _alone(
    int group,
    _ShapeBounds shape,
    int index,
    int left,
    int top,
    int right,
    int bottom,
  ) {
    final columns = tiles.columns;
    final kinds = tiles.kinds;
    final density = tiles.density;
    for (var row = top; row <= bottom; row++) {
      for (var column = left; column <= right; column++) {
        final over = shape.over(column, row, _near);
        if (over == 0) continue;
        final tile = row * columns + column;
        if (over & _Near.seam != 0) _meet(tile, group);
        if (over & _Near.listed == 0) continue;
        _list(tile, index, starts: true);
        if (over & _Near.deep != 0) {
          kinds[tile] = _TileGrid.deep;
        } else if (over & _Near.ring != 0) {
          if (kinds[tile] != _TileGrid.deep) kinds[tile] = _TileGrid.ring;
          if (over & _Near.folds != 0) density[tile] = Tiling._fineTexels;
        }
      }
    }
  }

  // The tiles [left], [top] to [right], [bottom] of [group] whose union
  // only the members in [_shapes] change.
  @pragma('vm:unsafe:no-bounds-checks')
  void _several(
    int group,
    int left,
    int top,
    int right,
    int bottom, {
    required bool sharp,
  }) {
    final shapes = _shapes;
    final indices = _indices;
    final count = shapes.length;
    final columns = tiles.columns;
    final kinds = tiles.kinds;
    final density = tiles.density;
    for (var row = top; row <= bottom; row++) {
      for (var column = left; column <= right; column++) {
        final kept = _chain(shapes, count, column, row);
        final lower = _lower;
        if (lower >= _near.blended && lower >= _near.seamReach) continue;
        final tile = row * columns + column;
        if (lower < _near.seamReach) _meet(tile, group);
        if (lower >= _near.blended) continue;
        for (var k = 0; k < kept; k++) {
          _list(tile, indices[_kept[k]], starts: k == 0);
        }
        if (lower >= _near.outward) continue;
        if (_upper <= -_near.inward) {
          kinds[tile] = _TileGrid.deep;
          continue;
        }
        if (kinds[tile] != _TileGrid.deep) kinds[tile] = _TileGrid.ring;
        if (!_near.coarse || density[tile] != Tiling._coarseTexels) continue;
        if (_unionFolds(kept, sharp: sharp)) {
          density[tile] = Tiling._fineTexels;
          continue;
        }
        for (var k = 0; k < kept; k++) {
          if (shapes[_kept[k]].foldsOverTile(column, row)) {
            density[tile] = Tiling._fineTexels;
            break;
          }
        }
      }
    }
  }

  /// The shapes that change the scene somewhere over block [column], [row],
  /// in chain order.
  List<int> changingBlock(int column, int row) =>
      _changing(_blockBounds, column, row);

  /// The shapes that change the scene somewhere over tile [column], [row], in
  /// chain order.
  List<int> changingTile(int column, int row) =>
      _changing(_boundsOfTiles, column, row);

  late final List<List<_ShapeBounds>> _boundsOfTiles = [
    for (final members in _members) [for (final i in members) _tileBounds[i]],
  ];

  List<int> _changing(List<List<_ShapeBounds>> bounds, int column, int row) {
    final changing = <int>[];
    for (var group = 0; group < _members.length; group++) {
      final members = _members[group];
      final kept = _chain(bounds[group], members.length, column, row);
      if (_lower >= _near.blended) continue;
      for (var k = 0; k < kept; k++) {
        changing.add(members[_kept[k]]);
      }
    }
    return changing;
  }

  // Folds the first [count] of [shapes], one group in chain order, over
  // cell [column], [row] as the geometry pass folds them at a pixel, on
  // bounds: [_lower] and [_upper] bound the union over the cell, and
  // [_kept] holds the places of the members that change it there; returns
  // how many.
  //
  // A smooth union of radius k is the nearer operand wherever the other
  // lies k or more past it, its distance, its normal and its look alike.
  // So a member that far past the union so far over the whole cell changes
  // nothing, and one that far inside it replaces everything before it.
  // Elsewhere the union is at most the nearer of the two. A smooth minimum
  // grows with either operand and shrinks as its radius grows, so the union
  // is at least that of their lower bounds at the whole radius.
  @pragma('vm:unsafe:no-bounds-checks')
  int _chain(List<_ShapeBounds> shapes, int count, int column, int row) {
    final first = shapes[0];
    var lower = first.lowerOverTile(column, row);
    var upper = first.upperOverTile(column, row);
    var kept = 1;
    _kept[0] = 0;
    for (var k = 1; k < count; k++) {
      final shape = shapes[k];
      final blend = shape.blend;
      final shapeLower = shape.lowerOverTile(column, row);
      if (shapeLower >= upper + blend) continue;
      final shapeUpper = shape.upperOverTile(column, row);
      if (lower >= shapeUpper + blend) {
        _kept[0] = k;
        kept = 1;
        lower = shapeLower;
        upper = shapeUpper;
        continue;
      }
      _kept[kept++] = k;
      if (blend > 0) {
        final bite = max(0, blend - (lower - shapeLower).abs());
        lower = min(lower, shapeLower) - bite * bite * smoothUnionDepth / blend;
      } else {
        lower = min(lower, shapeLower);
      }
      upper = min(upper, shapeUpper);
    }
    _lower = lower;
    _upper = upper;
    return kept;
  }
}
