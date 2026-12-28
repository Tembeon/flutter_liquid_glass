part of 'geometry_tiling.dart';

/// Closed-form bounds of one encoded shape's distance over the tiles of a
/// buffer, in the units the geometry pass writes (local distance times the
/// shape's distance scale). A tile's preimage is a parallelogram, the same
/// size for every tile, grown by the apron of the tile's strip.
///
/// A box shape lies between two rounded rectangles: it holds one inset by a
/// fiftieth of its radius, and the rounded rectangle of its box and radius
/// holds it within a 500th of the radius; a pair, and a squircle with four
/// corners of its own, holds the one of its greatest radius, where that fits
/// its box, and lies in its box (shape_bounds_test). A rounded rectangle's
/// distance is convex and grows with |x| and with |y|, so it is least over a
/// box at the box's point nearest the axes and greatest over a parallelogram
/// at a corner.
///
/// A path lies as its field has it ([_PathBounds]), in the box about its
/// center that holds its outline.
final class _ShapeBounds {
  _ShapeBounds._({
    required this.type,
    required this.halfWidth,
    required this.halfHeight,
    required this.outerRadius,
    required this.outset,
    required this.inset,
    required this.innerRadius,
    required this.foldInset,
    required this.halves,
    required this.a,
    required this.b,
    required this.c,
    required this.d,
    required this.centerX,
    required this.centerY,
    required this.distanceScale,
    required this.blend,
    required this.foldMargin,
    required this.apron,
    required this.cell,
    required double slack,
    this.path,
    this._cut,
  }) : _half = cell / 2 + apron,
       _extentX = (a.abs() + b.abs()) * (cell / 2 + apron),
       _extentY = (c.abs() + d.abs()) * (cell / 2 + apron),
       _ellipse = type == RawShapeType.ellipse.shaderIndex,
       // A shape that moves by some distance changes its own distance by
       // no more anywhere.
       _slack =
           slack +
           (type == RawShapeType.roundedRectangle.shaderIndex
               ? 0
               : _solveSlack);

  /// Shape [i] of [shapes] over tiles of [cell] buffer pixels a side;
  /// [foldsOverTile] looks [foldMargin] pixels around a tile, and every
  /// bound [apron] pixels around it, for the shape anywhere within [slack]
  /// pixels of where it is.
  factory _ShapeBounds.of(
    ShapeSet shapes,
    int i, {
    int cell = Tiling.size,
    double foldMargin = 0,
    double apron = 0.5,
    double slack = 0,
  }) {
    double lane(ShapeLane lane) => shapes.at(i, lane);
    final type = lane(ShapeLane.type);
    var halfWidth = lane(ShapeLane.width) / 2;
    var halfHeight = lane(ShapeLane.height) / 2;
    _PathBounds? path;
    if (shapes.fields[i] case final field?) {
      path = _PathBounds.of(
        shapes,
        i,
        cell: cell,
        apron: apron,
        slack: slack,
        coarseTexel: 2 * apron,
      );
      (halfWidth, halfHeight) = path.halfBoxAround(shapes, i, field);
    }
    final shorter = min(halfWidth, halfHeight);
    var radius = lane(ShapeLane.radius);
    var least = radius;
    var foldInset = min(radius, shorter);
    // A pair's corner can be as tall as its box, which no rounded rectangle
    // inside it follows.
    var hollow = false;
    _PairHalves? halves;
    if (type == RawShapeType.squirclePair.shaderIndex) {
      halves = _PairHalves.of(shapes, i, halfWidth);
      // The row holds the top radius as it was asked for, which a pair that
      // does not fit scales down: only the pair's box is known to hold it.
      least = 0;
      radius = max(radius, shapes.pairBottomRadiusAt(i));
      hollow = radius > shorter;
    } else if (type == RawShapeType.squircle.shaderIndex) {
      foldInset = _squircleFoldInset(
        foldInset,
        shapes.squircleAt(i, SquircleLane.topRadius),
        shapes.squircleAt(i, SquircleLane.rightRadius),
      );
    } else if (shapes.corners[i] case final corners?) {
      final unit = shapes.pathAt(i, PathLane.unitsPerPixel);
      final radii = [
        for (final quadrant in corners.quadrants) quadrant.radius * unit,
      ];
      least = radii.reduce(min);
      radius = radii.reduce(max);
      hollow = radius > shorter;
      foldInset = [
        for (final (at, quadrant) in corners.quadrants.indexed)
          _squircleFoldInset(
            radii[at],
            quadrant.squircle.top.circleRadius * unit,
            quadrant.squircle.right.circleRadius * unit,
          ),
      ].reduce(min);
    }
    final corner = min(radius, shorter);
    final exact = type == RawShapeType.roundedRectangle.shaderIndex;
    final inset = exact ? 0.0 : min(0.02 * corner + 0.01, shorter / 2);
    final around = min(least, shorter);
    return _ShapeBounds._(
      type: type,
      halfWidth: halfWidth,
      halfHeight: halfHeight,
      outerRadius: around,
      outset: exact ? 0.0 : 0.002 * around,
      inset: inset,
      innerRadius: hollow ? double.infinity : min(corner, shorter - inset),
      foldInset: foldInset,
      halves: halves,
      a: lane(ShapeLane.inverseXX),
      b: lane(ShapeLane.inverseXY),
      c: lane(ShapeLane.inverseYX),
      d: lane(ShapeLane.inverseYY),
      centerX: lane(ShapeLane.centerX),
      centerY: lane(ShapeLane.centerY),
      distanceScale: lane(ShapeLane.distanceScale),
      blend: shapes.blendAt(i),
      foldMargin: foldMargin,
      apron: apron,
      cell: cell,
      slack: slack,
      path: path,
      cut: switch (shapes.cuts[i]) {
        final cut? => _Cut(cut, cell: cell, around: apron + slack),
        null => null,
      },
    );
  }

  // How far in from its box's corner the corner diagonal of a continuous
  // [corner] stops folding, its two octants' arcs of [topRadius] and
  // [rightRadius].
  //
  // The corner's two octants are arcs of circles centered on the diagonal
  // that touch at the corner's 45-degree point, a gap in from the box: they
  // fold the distance deeper than the nearer center.
  static double _squircleFoldInset(
    double corner,
    double topRadius,
    double rightRadius,
  ) {
    final cap = min(topRadius, rightRadius);
    return cap > 0
        ? min(corner, (1 - sqrt1_2) * corner + cap * sqrt1_2)
        : double.negativeInfinity;
  }

  final double type;
  final double halfWidth;
  final double halfHeight;

  // The rounded rectangle around a box shape: of its box, with corners of
  // [outerRadius], which the shape passes by at most [outset].
  final double outerRadius;
  final double outset;

  // The geometry pass measures a sharp box by its farther side.
  bool get _sharp => outerRadius <= 1e-4;

  // The rounded rectangle inside a box shape: its box [inset] from the
  // shape's, with corners of [innerRadius], infinite where the shape is
  // known to hold none.
  final double inset;
  final double innerRadius;

  // Where a box shape's corner diagonal stops folding, in from the box's
  // corner along both axes: the center of the arc of a rounded rectangle
  // (the optical normal's wider arc lies deeper), the nearer center of a
  // continuous corner's arcs; a box with sharp corners folds out past it.
  final double foldInset;

  // A pair's halves, null for any other shape.
  final _PairHalves? halves;

  /// A path's own bounds, null for any other shape.
  final _PathBounds? path;

  // Where a clip cuts the shape off, null for a shape none cuts. What is cut
  // off lies past everything, and over a tile the cut crosses there is no
  // telling how far the shape lies, nor any linear read across.
  final _Cut? _cut;

  // The inverse basis: local = (a x + b y, c x + d y) from the center.
  final double a;
  final double b;
  final double c;
  final double d;
  final double centerX;
  final double centerY;
  final double distanceScale;

  // The radius of the shape's smooth union with those before it in its
  // group; 0 for the first.
  final double blend;
  final double foldMargin;
  final double apron;
  final int cell;

  // What the geometry pass's continuous corners, a bisection and a chord,
  // can lie off the shape dart:ui draws.
  static const double _solveSlack = 0.25;

  final double _half;
  final double _extentX;
  final double _extentY;
  late final double _foldExtentX = _foldExtent(a.abs() + b.abs());
  late final double _foldExtentY = _foldExtent(c.abs() + d.abs());
  final bool _ellipse;
  final double _slack;

  // How far along one of the shape's axes, [along] units a pixel at most,
  // a cell looks for folds. How gently the distance bends, and with it how
  // near a linear read comes, follows how far a corner's center lies in the
  // shape's own units, where a stretched shape's pixels are nearer.
  double _foldExtent(double along) =>
      along * cell / 2 + foldMargin * max(along, 1 / distanceScale);

  /// The tiles [lowerOverTile] can bound below [reach]: the shape's box grown
  /// by the reach in its own units, mapped into the buffer.
  (int, int, int, int) tileSpan(double reach, int columns, int rows) {
    final determinant = a * d - b * c;
    final room = (reach + 2 * apron + _slack) / distanceScale;
    final grownX = halfWidth + room;
    final grownY = halfHeight + room;
    final extentX = (d.abs() * grownX + b.abs() * grownY) / determinant.abs();
    final extentY = (c.abs() * grownX + a.abs() * grownY) / determinant.abs();
    int tile(double at, int tiles) => (at / cell).floor().clamp(0, tiles - 1);
    return (
      tile(centerX - extentX, columns),
      tile(centerY - extentY, rows),
      tile(centerX + extentX, columns),
      tile(centerY + extentY, rows),
    );
  }

  double _localX(int column, int row) =>
      a * ((column + 0.5) * cell - centerX) +
      b * ((row + 0.5) * cell - centerY);

  double _localY(int column, int row) =>
      c * ((column + 0.5) * cell - centerX) +
      d * ((row + 0.5) * cell - centerY);

  // A shape whose axes are the buffer's has a tile's preimage from its column
  // and its row alone: per column the |x| of the preimage's point nearest
  // the center, then of its farthest, and per row the same of |y|.
  bool _aligned = false;
  Float64List _columnsX = _none;
  Float64List _rowsY = _none;
  static final Float64List _none = Float64List(0);

  /// Readies the bounds for a buffer of [columns] x [rows] tiles.
  void prepare(int columns, int rows) {
    if (path case final path?) {
      path.prepare(columns, rows);
      return;
    }
    if (b != 0 || c != 0) return;
    Float64List table(int count, double inverse, double center, double extent) {
      final table = Float64List(count * 2);
      for (var i = 0; i < count; i++) {
        final at = (inverse * ((i + 0.5) * cell - center)).abs();
        table[i * 2] = _positive(at - extent);
        table[i * 2 + 1] = at + extent;
      }
      return table;
    }

    _aligned = true;
    _columnsX = table(columns, a, centerX, _extentX);
    _rowsY = table(rows, d, centerY, _extentY);
  }

  /// A lower bound of the distance (negative inside) over tile [column],
  /// [row]: the least distance of the shape around this one over the box
  /// around the tile's preimage.
  @pragma('vm:unsafe:no-bounds-checks')
  double lowerOverTile(int column, int row) {
    if (_cut?.misses(column, row) ?? false) return double.infinity;
    if (path case final path?) return path.lowerOverTile(column, row);
    // The shapes are convex and mirror-symmetric in both local axes, so
    // their distance grows with |x| and with |y|: the box's point nearest
    // the axes is its nearest point.
    final double qx;
    final double qy;
    if (_aligned) {
      qx = _columnsX[column * 2];
      qy = _rowsY[row * 2];
    } else {
      qx = _positive(_localX(column, row).abs() - _extentX);
      qy = _positive(_localY(column, row).abs() - _extentY);
    }
    if (!_ellipse) {
      if (_sharp) {
        return max(qx - halfWidth, qy - halfHeight) * distanceScale - _slack;
      }
      return (_roundedBox(qx, qy, halfWidth, halfHeight, outerRadius) -
                  outset) *
              distanceScale -
          _slack;
    }
    if (halfWidth <= 0 || halfHeight <= 0) {
      final gx = _positive(qx - halfWidth);
      final gy = _positive(qy - halfHeight);
      return sqrt(gx * gx + gy * gy) * distanceScale - _slack;
    }
    final a2 = halfWidth * halfWidth;
    final b2 = halfHeight * halfHeight;
    final nx = qx / a2;
    final ny = qy / b2;
    if (nx * qx + ny * qy <= 1) return double.negativeInfinity;
    // Any support line bounds the distance to a convex shape from below;
    // the one whose normal is the ellipse's at q's radial projection is
    // close to the nearest.
    final length = sqrt(nx * nx + ny * ny);
    final ux = nx / length;
    final uy = ny / length;
    final support = ux * qx + uy * qy - sqrt(a2 * ux * ux + b2 * uy * uy);
    final gx = _positive(qx - halfWidth);
    final gy = _positive(qy - halfHeight);
    return max(sqrt(gx * gx + gy * gy), support) * distanceScale - _slack;
  }

  /// An upper bound of the distance over tile [column], [row]: the greatest
  /// distance of the shape inside this one over the tile's preimage, which
  /// a convex distance takes at a corner.
  @pragma('vm:unsafe:no-bounds-checks')
  double upperOverTile(int column, int row) {
    if (!(_cut?.holds(column, row) ?? true)) return double.infinity;
    if (path case final path?) return path.upperOverTile(column, row);
    if (innerRadius == double.infinity) return double.infinity;
    if (_aligned) {
      final x = _columnsX[column * 2 + 1];
      final y = _rowsY[row * 2 + 1];
      if (_ellipse) return _upperOfEllipse(_ellipsesOut(x, y), _squared(x, y));
      return _roundedBox(
                x,
                y,
                halfWidth - inset,
                halfHeight - inset,
                innerRadius,
              ) *
              distanceScale +
          _slack;
    }
    final x = _localX(column, row);
    final y = _localY(column, row);
    final ux = (a + b) * _half;
    final uy = (c + d) * _half;
    final vx = (a - b) * _half;
    final vy = (c - d) * _half;
    if (!_ellipse) {
      final hw = halfWidth - inset;
      final hh = halfHeight - inset;
      final r = innerRadius;
      final distance = max(
        max(
          _roundedBox((x + ux).abs(), (y + uy).abs(), hw, hh, r),
          _roundedBox((x - ux).abs(), (y - uy).abs(), hw, hh, r),
        ),
        max(
          _roundedBox((x + vx).abs(), (y + vy).abs(), hw, hh, r),
          _roundedBox((x - vx).abs(), (y - vy).abs(), hw, hh, r),
        ),
      );
      return distance * distanceScale + _slack;
    }
    return _upperOfEllipse(
      max(
        max(_ellipsesOut(x + ux, y + uy), _ellipsesOut(x - ux, y - uy)),
        max(_ellipsesOut(x + vx, y + vy), _ellipsesOut(x - vx, y - vy)),
      ),
      max(
        max(_squared(x + ux, y + uy), _squared(x - ux, y - uy)),
        max(_squared(x + vx, y + vy), _squared(x - vx, y - vy)),
      ),
    );
  }

  static double _squared(double x, double y) => x * x + y * y;

  // How many ellipses out from the center (x, y) lies, squared.
  double _ellipsesOut(double x, double y) =>
      _squared(x / halfWidth, y / halfHeight);

  // The bound over points up to [ellipses2] ([_ellipsesOut]) and
  // [distance2] ([_squared]) from the center.
  //
  // An ellipse holds its copy scaled by rho about the center (the copy
  // through the point) grown by (1 - rho) times its minor semi-axis, and
  // the circle of its minor semi-axis. Both bounds are convex.
  double _upperOfEllipse(double ellipses2, double distance2) {
    if (halfWidth <= 0 || halfHeight <= 0) return double.infinity;
    final minor = min(halfWidth, halfHeight);
    final rho = sqrt(ellipses2);
    return (rho <= 1 ? (rho - 1) * minor : sqrt(distance2) - minor) *
            distanceScale +
        _slack;
  }

  // The signed distance from (x, y), both positive, to the box of half size
  // (hw, hh) with corners of radius r.
  static double _roundedBox(
    double x,
    double y,
    double hw,
    double hh,
    double r,
  ) {
    final gx = x - hw + r;
    final gy = y - hh + r;
    if (gx <= 0 || gy <= 0) return max(gx, gy) - r;
    return sqrt(gx * gx + gy * gy) - r;
  }

  /// Whether the shape's distance or its normal can fold within
  /// [foldMargin] of tile [column], [row]: its medial axis (the center line
  /// and each corner's diagonal, where the nearest edge changes) or a
  /// corner's center of curvature can lie there, or a cut's edge.
  bool foldsOverTile(int column, int row) {
    if (!(_cut?.holds(column, row) ?? true)) return true;
    if (path case final path?) return path.foldsOverTile(column, row);
    final x = _localX(column, row).abs();
    final y = _localY(column, row);
    final nearX = _positive(x - _foldExtentX);
    final farX = x + _foldExtentX;
    final halves = this.halves;
    if (halves != null) {
      return halves.fold(nearX, farX, y - _foldExtentY, y + _foldExtentY);
    }
    // The box folded into the first quadrant, which the medial axis of a
    // mirror-symmetric shape is in.
    final nearY = _positive(y.abs() - _foldExtentY);
    final farY = y.abs() + _foldExtentY;
    if (_ellipse) {
      // The medial axis runs along the major axis to the center of
      // curvature of its vertex.
      final wide = halfWidth >= halfHeight;
      final long = wide ? halfWidth : halfHeight;
      final short = wide ? halfHeight : halfWidth;
      return (wide ? nearY : nearX) <= 0 &&
          (wide ? nearX : nearY) <= long - short * short / max(long, 1e-9);
    }
    return _boxFolds(
      nearX,
      farX,
      nearY,
      farY,
      halfWidth,
      halfHeight,
      foldInset,
    );
  }

  // Whether the medial axis of the box of half size ([hw], [hh]) crosses the
  // rectangle from ([nearX], [nearY]) to ([farX], [farY]) of the first
  // quadrant: the spine, or a corner's diagonal from the spine's end to
  // [inset] in from the corner.
  static bool _boxFolds(
    double nearX,
    double farX,
    double nearY,
    double farY,
    double hw,
    double hh,
    double inset,
  ) {
    if (hh > hw) return _boxFolds(nearY, farY, nearX, farX, hh, hw, inset);
    final spine = hw - hh;
    if (nearY <= 0 && nearX <= spine) return true;
    // Each corner's diagonal, from the spine's end to [inset].
    final from = max(spine, max(nearX, nearY + spine));
    final to = min(hw - inset, min(farX, farY + spine));
    return from <= to;
  }

  // What [over] compares a column's |x| with, four rows of it: for the row
  // over a cell's own row modulo four, where the shape stops being near,
  // listed, in the ring and deep, and from where to where it folds.
  Float64List _across = _none;
  Int32List _acrossRows = _noRows;
  static const int _rowsKept = 4;
  static const int _acrossFloats = 6;
  static final Int32List _noRows = Int32List(0);

  /// How this shape alone lies over the cell at [column], [row], as the
  /// flags of [_Near]: what [lowerOverTile], [upperOverTile] and
  /// [foldsOverTile] say of it, held against [near].
  @pragma('vm:unsafe:no-bounds-checks')
  int over(int column, int row, _Near near) {
    if (!_aligned || _ellipse || _cut != null) {
      final lower = lowerOverTile(column, row);
      var flags = 0;
      if (lower < near.seamReach) flags |= _Near.seam;
      if (lower < near.blended) flags |= _Near.listed;
      if (lower >= near.outward) return flags;
      if (lower <= -near.inward && upperOverTile(column, row) <= -near.inward) {
        return flags | _Near.deep;
      }
      flags |= _Near.ring;
      if (near.coarse && foldsOverTile(column, row)) flags |= _Near.folds;
      return flags;
    }
    final kept = row & (_rowsKept - 1);
    if (_acrossRows.isEmpty) {
      _acrossRows = Int32List(_rowsKept)..fillRange(0, _rowsKept, -1);
      _across = Float64List(_rowsKept * _acrossFloats);
    }
    if (_acrossRows[kept] != row) {
      _acrossRows[kept] = row;
      _boundRow(row, kept * _acrossFloats, near);
    }
    final at = kept * _acrossFloats;
    final x = _columnsX[column * 2];
    var flags = 0;
    if (x < _across[at]) flags |= _Near.seam;
    if (x < _across[at + 1]) flags |= _Near.listed;
    if (x >= _across[at + 2]) return flags;
    final far = _columnsX[column * 2 + 1];
    if (far < _across[at + 3]) return flags | _Near.deep;
    flags |= _Near.ring;
    final center = far - _extentX;
    if (halves == null
        ? center >= _across[at + 4] && center <= _across[at + 5]
        : near.coarse && foldsOverTile(column, row)) {
      flags |= _Near.folds;
    }
    return flags;
  }

  // The row's bounds solved for |x|: a rounded box lies below a distance
  // across one stretch of every row, about its center.
  void _boundRow(int row, int at, _Near near) {
    final y = _rowsY[row * 2];
    double lowerBelow(double distance) => _sharp
        ? (y - halfHeight < (distance + _slack) / distanceScale
              ? halfWidth + (distance + _slack) / distanceScale
              : double.negativeInfinity)
        : _acrossBox(
            y,
            halfWidth,
            halfHeight,
            outerRadius,
            (distance + _slack) / distanceScale + outset,
          );
    _across[at] = lowerBelow(near.seamReach);
    _across[at + 1] = lowerBelow(near.blended);
    _across[at + 2] = lowerBelow(near.outward);
    _across[at + 3] = innerRadius == double.infinity
        ? double.negativeInfinity
        : _acrossBox(
            _rowsY[row * 2 + 1],
            halfWidth - inset,
            halfHeight - inset,
            innerRadius,
            (-near.inward - _slack) / distanceScale,
          );
    _across[at + 4] = double.infinity;
    _across[at + 5] = double.negativeInfinity;
    if (!near.coarse || halves != null) return;
    // [foldsOverTile] solved for |x|.
    final centerY = _localY(0, row).abs();
    final nearY = _positive(centerY - _foldExtentY);
    final farY = centerY + _foldExtentY;
    final double from;
    final double to;
    var spineTo = double.negativeInfinity;
    if (halfHeight <= halfWidth) {
      final spine = halfWidth - halfHeight;
      final end = halfWidth - foldInset;
      if (nearY <= 0) spineTo = spine + _foldExtentX;
      final folds = nearY + spine <= end;
      from = folds ? nearY + spine - _foldExtentX : double.infinity;
      to = folds
          ? min(end, farY + spine) + _foldExtentX
          : double.negativeInfinity;
    } else {
      final spine = halfHeight - halfWidth;
      final end = min(halfHeight - foldInset, farY);
      if (nearY <= spine) spineTo = _foldExtentX;
      final start = max(spine, nearY);
      final folds = start <= end;
      from = folds ? start - spine - _foldExtentX : double.infinity;
      to = folds ? end - spine + _foldExtentX : double.negativeInfinity;
    }
    if (spineTo >= 0) {
      // The diagonals leave from the spine's end.
      _across[at + 4] = double.negativeInfinity;
      _across[at + 5] = max(spineTo, to);
    } else {
      _across[at + 4] = from;
      _across[at + 5] = to;
    }
  }

  // The |x| at which the box of half size ([hw], [hh]) with corners of
  // radius [r] reaches [distance] at |y| = [y], or less than any where the
  // whole row lies farther.
  static double _acrossBox(
    double y,
    double hw,
    double hh,
    double r,
    double distance,
  ) {
    final reach = distance + r;
    final gy = y - hh + r;
    if (gy >= reach) return double.negativeInfinity;
    if (gy <= 0) return hw - r + reach;
    return hw - r + sqrt(reach * reach - gy * gy);
  }

  static double _positive(double value) => value > 0 ? value : 0.0;
}

/// What a clip leaves of a shape ([ShapeSet.cuts]) over cells of some pixels a
/// side, each looked at with some pixels around it.
final class _Cut {
  _Cut(this._box, {required this._cell, required this._around});

  final RRect _box;
  final int _cell;
  final double _around;

  Rect _over(int column, int row) => Rect.fromLTWH(
    column * _cell - _around,
    row * _cell - _around,
    _cell + 2 * _around,
    _cell + 2 * _around,
  );

  /// Whether nothing of the shape is left anywhere over the cell.
  bool misses(int column, int row) {
    final over = _over(column, row);
    return over.right < _box.left ||
        over.left > _box.right ||
        over.bottom < _box.top ||
        over.top > _box.bottom;
  }

  /// Whether the shape is whole all over the cell.
  bool holds(int column, int row) {
    final over = _over(column, row);
    return _box.contains(over.topLeft) &&
        _box.contains(over.topRight) &&
        _box.contains(over.bottomLeft) &&
        _box.contains(over.bottomRight);
  }
}

/// The two halves of a squircle pair, each half of a squircle centered on the
/// line the pair splits at (`resolvePairHalf`, sdf.glsl), in the pair's own
/// units with y down from its box's center.
final class _PairHalves {
  factory _PairHalves.of(ShapeSet shapes, int i, double halfWidth) {
    final above = shapes.squircleAt(i, SquircleLane.rightAxis);
    final below = shapes.squircleAt(i, SquircleLane.rightAxis, lower: true);
    final bottomRadius = shapes.pairBottomRadiusAt(i);
    // The sides split in the ratio of the radii, so the bottom one, which
    // the row holds fitted, gives the top one so.
    final asked = min(shapes.at(i, ShapeLane.radius), min(halfWidth, above));
    final topRadius = below > 0
        ? min(asked, bottomRadius * above / below)
        : asked;
    return _PairHalves._(
      halfWidth: halfWidth,
      above: above,
      below: below,
      topInset: _ShapeBounds._squircleFoldInset(
        topRadius,
        shapes.squircleAt(i, SquircleLane.topRadius),
        shapes.squircleAt(i, SquircleLane.rightRadius),
      ),
      bottomInset: _ShapeBounds._squircleFoldInset(
        bottomRadius,
        shapes.squircleAt(i, SquircleLane.topRadius, lower: true),
        shapes.squircleAt(i, SquircleLane.rightRadius, lower: true),
      ),
    );
  }

  const _PairHalves._({
    required this.halfWidth,
    required this.above,
    required this.below,
    required this.topInset,
    required this.bottomInset,
  });

  final double halfWidth;

  /// How far the split line lies from the top edge and from the bottom one.
  final double above;
  final double below;

  final double topInset;
  final double bottomInset;

  /// Whether the pair folds over |x| from [nearX] to [farX] and y from [top]
  /// to [bottom].
  bool fold(double nearX, double farX, double top, double bottom) {
    final split = (above - below) / 2;
    return top <= split &&
            _half(
              nearX,
              farX,
              max(0, split - bottom),
              split - top,
              above,
              below,
              topInset,
            ) ||
        bottom >= split &&
            _half(
              nearX,
              farX,
              max(0, top - split),
              bottom - split,
              below,
              above,
              bottomInset,
            );
  }

  // The half [own] tall, from [near] to [far] off the split line: where its
  // squircle folds, or where the edge of the half [other] tall lies as near
  // as its own.
  bool _half(
    double nearX,
    double farX,
    double near,
    double far,
    double own,
    double other,
    double inset,
  ) =>
      other + near <= min(halfWidth - nearX, own - near) ||
      _ShapeBounds._boxFolds(
        nearX,
        farX,
        near,
        far,
        halfWidth,
        own,
        inset,
      );
}

/// The reaches a classification holds a shape's bounds against, and the
/// flags that say how a cell lies to them ([_ShapeBounds.over]).
final class _Near {
  _Near(GlassReach reach)
    : coarse = reach.coarseTexel > 1,
      outward = reach.outward,
      inward = reach.inward,
      // A linear read blends texels up to a texel's diagonal away. Where
      // that footprint crosses a hard seam, both groups come within the
      // reach plus two diagonals of the pixel read.
      seamReach =
          reach.outward + (reach.coarseTexel > 1 ? 3.0 * reach.coarseTexel : 0),
      // So the texels of every pixel a read shows are exact where a tile
      // lists every group that comes this near.
      blended = reach.outward + 1.5 * reach.coarseTexel;

  /// Near enough for a hard seam with another group.
  static const int seam = 1;

  /// Near enough to be evaluated.
  static const int listed = 2;

  /// Within the reach of the silhouette somewhere.
  static const int ring = 4;

  /// Deeper than the inward reach everywhere.
  static const int deep = 8;

  /// Folding somewhere, for a cell of the ring that may take coarse texels.
  static const int folds = 16;

  final bool coarse;
  final double outward;
  final double inward;
  final double seamReach;
  final double blended;
}
