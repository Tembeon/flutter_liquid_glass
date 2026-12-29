import 'dart:math' as math;
import 'dart:ui';

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_fusion_blur.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_fusion_worker.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_outline_math.dart';
import 'package:apple_liquid_glass/src/motion_laws/outline_boxes.dart';
import 'package:flutter/foundation.dart';

/// The silhouette of a menu morph: its two shapes fused the way UIKit's
/// morph container fuses them.
///
/// [silhouette] is the fusion of any two shapes, so a second presentation
/// that grows out of a glass source (a sheet zooming out of a button) fuses
/// the same way on a fusion of its own.
///
/// The container is one SDF layer whose elements, the menu shape and the
/// button shape, are united by a plain minimum (its smoothness is 0) and
/// whose distance field is blurred by a Gaussian of standard deviation
/// `MenuMotion.fusionRadius`. The blur pulls the facing edges into
/// points and joins the shapes by a neck while they are within a few
/// radii of each other; it also rounds and narrows each shape a little,
/// by about `radius^2 / (2 r)` on an edge of curvature radius `r`. Below
/// [minimumRadius] the blur moves no edge by more than a few hundredths
/// of a point and the silhouette is the plain union of the two shapes.
///
/// The fused outline is traced on a grid whose step grows with the
/// radius (a blurred field varies no faster than its blur), and the blur
/// is evaluated only near the edge: a blur of standard deviation `s`
/// moves a distance field by at most `1.26 s`, so farther from the edge
/// the sign, all the trace needs, is the unblurred one; inside the body
/// the blur reaches [shadedDepth] deeper, as far as a renderer shades
/// it. For a renderer that reads no field it fuses the edge alone, which
/// skips that deeper blur ([shades]). The last outline is reused while its
/// inputs do not change.
///
/// In profile and release builds that have isolates, a motion fuses its
/// next frame's silhouette ahead on a background isolate ([prefetch],
/// `FusionWorker`) while the current frame renders, and [outline]
/// serves that fusion when the frame's inputs are within
/// [prefetchTolerance] of the predicted ones: the exact silhouette of the
/// motion at the predicted time, a fraction of a millisecond from the
/// frame's. Otherwise the frame fuses its own.
@internal
class MenuFusion() {
  /// The radius below which the silhouette is the plain union.
  static const double minimumRadius = 1;

  /// How deep inside the body the field stays blurred at least, in
  /// logical pixels (the trace itself needs only the band near the edge).
  ///
  /// A renderer bends light by the field's distance and normal within its
  /// bevel (20 points deep on the iOS 27 presets); farther in, the face is
  /// flat and only the sign matters. Blurring that deep keeps the field
  /// continuous wherever a renderer reads more than its sign.
  static const double shadedDepth = 24;

  /// How far, in logical pixels, each input of a fusion computed ahead
  /// ([prefetch]) may be from the inputs of the frame that uses it.
  ///
  /// The outline moves with its shapes and radius at most one to one, so
  /// an outline fused ahead is within this of the frame's own, 0.06 px on
  /// a 3x screen.
  static const double prefetchTolerance = 0.02;

  /// Whether motions fuse their next frame's silhouette ahead, on a
  /// background isolate: in profile and release builds where
  /// `FusionWorker.supported` (isolates and six or more cores);
  /// [debugPrefetch] overrides it.
  static bool get prefetches =>
      debugPrefetch ??
      (FusionWorker.supported && (kReleaseMode || kProfileMode));

  /// Starts the background isolates that fuse ahead, unless they run: as a
  /// finger touches what a menu or a sheet grows out of, in the light frames
  /// before the one that builds it.
  static void warmUp() {
    if (prefetches) FusionWorker.start();
  }

  /// How many coming frames a motion fuses ahead ([prefetch]) each frame,
  /// so a fusion that comes back late still serves a later one.
  static const int prefetchFrames = 3;

  /// Overrides [prefetches]; null keeps the build's default.
  @visibleForTesting
  static bool? debugPrefetch;

  RRect? _menu;
  RRect? _source;
  double _radius = 0;
  GlassOutline? _outline;
  bool _prefetched = false;
  final Float64List _inputs = Float64List(inputCount);

  /// Whether the fusion computes the field with the edge, here and ahead,
  /// rather than the edge alone, which is all a renderer that only fills the
  /// body reads.
  ///
  /// An app draws its glass with one renderer, so what became of the first
  /// outline of all says it for those after it: a frame that fuses another
  /// before a field was read has only filled the first. Until then the field
  /// is fused, which serves either renderer; a fusion whose own field is read
  /// goes on with it.
  bool get shades => _shades || (_shaded ?? true);
  bool _shades = false;

  static bool? _shaded;

  /// Forgets what renderers have read ([shades]).
  @visibleForTesting
  static void debugReset() => _shaded = null;

  /// The silhouette of [body] and [source] fused by a blur of [radius]:
  /// their fused [outline], or their plain union when [radius] is under
  /// [minimumRadius].
  ///
  /// The menu's morph passes its menu and its button; another presentation
  /// passes its own two shapes. Each caller keeps a fusion of its own: a
  /// fusion reuses its last outline while its inputs stay the same.
  GlassOutline silhouette(RRect body, RRect source, double radius) =>
      radius < minimumRadius
      ? unionOutline([body, source])
      : outline(body, source, radius)!;

  /// The fused outline of [menu] and [source] blurred by [radius], or
  /// null when [radius] is under [minimumRadius] and the silhouette is
  /// their plain union.
  ///
  /// The outline always has a field; one fused without it ([shades])
  /// computes it when a renderer first reads it.
  ///
  /// When the fusion was computed ahead ([prefetch]) for inputs within
  /// [prefetchTolerance] of these, that outline is the one returned.
  GlassOutline? outline(RRect menu, RRect source, double radius) {
    if (radius < minimumRadius) return null;
    if (menu == _menu && source == _source && radius == _radius) {
      return _outline;
    }
    if (_outline != null) _shaded ??= false;
    _menu = menu;
    _source = source;
    _radius = radius;
    final frame = encode(menu, source, radius, _inputs, withField: shades);
    final ahead = prefetches
        ? FusionWorker.take(frame, prefetchTolerance)
        : null;
    assert(() {
      if (ahead != null) debugServedAhead++;
      return true;
    }(), 'counts in debug builds');
    final parts = ahead ?? _fuse(menu, source, radius, withField: shades);
    return _outline = outlineFromParts(
      parts,
      grid: () {
        _shades = _shaded = true;
        return parts.grid ?? _fuse(menu, source, radius, withField: true).grid!;
      },
    );
  }

  static OutlineParts _fuse(
    RRect menu,
    RRect source,
    double radius, {
    required bool withField,
  }) {
    assert(() {
      debugFusedHere++;
      return true;
    }(), 'counts in debug builds');
    return menuSilhouetteParts(menu, source, radius, withField: withField);
  }

  /// The outlines [outline] has served from a fusion computed ahead, over
  /// the isolate's life; counted in debug builds only.
  @visibleForTesting
  static int debugServedAhead = 0;

  /// The outlines [outline] has fused where they were needed, and the fields
  /// fused as a renderer read them, over the isolate's life; counted in debug
  /// builds only.
  @visibleForTesting
  static int debugFusedHere = 0;

  /// Starts fusing [menu] and [source] blurred by [radius] on a
  /// background isolate, for the [outline] of the frame at time [at] to pick
  /// up.
  ///
  /// The worker fuses the field with the edge where the fusion [shades].
  void prefetch(
    RRect menu,
    RRect source,
    double radius, {
    required double at,
  }) {
    if (!prefetches || radius < minimumRadius) return;
    _prefetched = true;
    FusionWorker.request(
      encode(
        menu,
        source,
        radius,
        Float64List(inputCount),
        withField: shades,
      ),
      at: at,
      owner: this,
    );
  }

  /// Drops the fusions this fusion computed ahead that no frame has taken yet,
  /// and its requests still waiting, once its motion stops fusing: no worker
  /// then computes a silhouette nobody reads.
  ///
  /// Another menu's fusions stay. Does nothing when this fusion requested none
  /// since the last call.
  void settle() {
    if (!_prefetched) return;
    _prefetched = false;
    FusionWorker.reset(owner: this);
  }

  /// The grid step of the fusion at [radius], in logical pixels: a third
  /// of the radius, between 2 and 6.
  static double stepOf(double radius) => (radius / 3).clamp(2.0, 6.0);

  /// The nodes on each side of the center tap of the blur's kernel at
  /// [radius]: as many grid steps as reach three radii.
  ///
  /// Where the step is a third of the radius that is nine; the division
  /// lands a rounding error either side of nine, which the ceiling must
  /// not turn into ten.
  static int reachOf(double radius) =>
      (3 * radius / stepOf(radius) - 1e-9).ceil();

  /// Whether fusions at radii [a] and [b] sample the same grid with the
  /// same kernel: one grid stride and one kernel reach.
  static bool sameGrid(double a, double b) =>
      strideOf(a) == strideOf(b) && reachOf(a) == reachOf(b);

  /// The grid stride of a fusion at [radius]: every second node below a
  /// 4 pt step.
  static int strideOf(double radius) => stepOf(radius) < 4 ? 2 : 1;

  /// The length of [encode]'s inputs.
  static const int inputCount = 18;

  /// Where [encode]'s inputs hold the fusion radius.
  static const int radiusInput = 16;

  /// Where [encode]'s inputs say whether the fusion carries its field.
  static const int fieldInput = 17;

  /// The inputs of a fusion as the worker receives them, written into
  /// [out] ([inputCount] long): each shape's left, top, right, bottom and
  /// the radii of its top left, top right, bottom left and bottom right
  /// corners, the fusion radius, and 1 when the fusion carries its field, 0
  /// for the edge alone.
  static Float64List encode(
    RRect menu,
    RRect source,
    double radius,
    Float64List out, {
    bool withField = true,
  }) {
    for (final (at, shape) in [(0, menu), (_sourceInput, source)]) {
      out[at] = shape.left;
      out[at + 1] = shape.top;
      out[at + 2] = shape.right;
      out[at + 3] = shape.bottom;
      out[at + 4] = shape.tlRadiusX;
      out[at + 5] = shape.trRadiusX;
      out[at + 6] = shape.blRadiusX;
      out[at + 7] = shape.brRadiusX;
    }
    out[radiusInput] = radius;
    out[fieldInput] = withField ? 1 : 0;
    return out;
  }

  /// The menu's box of [encode]'s inputs [v].
  static RRect menuOf(Float64List v) => _boxOf(v, 0);

  /// The source's box of [encode]'s inputs [v].
  static RRect sourceOf(Float64List v) => _boxOf(v, _sourceInput);

  static const int _sourceInput = 8;

  static RRect _boxOf(Float64List v, int at) => RRect.fromLTRBAndCorners(
    v[at],
    v[at + 1],
    v[at + 2],
    v[at + 3],
    topLeft: Radius.circular(v[at + 4]),
    topRight: Radius.circular(v[at + 5]),
    bottomLeft: Radius.circular(v[at + 6]),
    bottomRight: Radius.circular(v[at + 7]),
  );
}

/// The parts, computable on any isolate, of the outline of the union of
/// [menu] and [source] whose signed distance field is blurred by a
/// Gaussian of standard deviation [radius]; [outlineFromParts] makes them
/// its zero contour as one even-odd path, with the blurred field itself
/// for a renderer that shades the body.
///
/// The half thickness each node of the field belongs to, and the turn of
/// its normal toward the optical corners of the shapes, blend from the
/// button's to the menu's over the blur radius, by which of the two shapes
/// is nearer.
///
/// The field grid (every second trace node below a 4 pt step) is sampled
/// everywhere; the trace grid only in blocks whose corners leave the edge
/// within reach. A node whose blur window sees one straight side of one
/// shape takes its unblurred distance: the kernel is symmetric, so it
/// leaves a linear field unchanged.
///
/// With [withField] false the parts are the edge alone, without samples,
/// for a body that is only filled: the same contour, crossing for
/// crossing, without the field. The blur then reaches inside the body
/// only as far as the trace and its choice of blocks need, not
/// [MenuFusion.shadedDepth], and no half thickness, optical turn or field
/// sample is computed.
@internal
@pragma('vm:unsafe:no-bounds-checks')
OutlineParts menuSilhouetteParts(
  RRect menu,
  RRect source,
  double radius, {
  bool withField = true,
}) {
  final step = MenuFusion.stepOf(radius);
  final stride = MenuFusion.strideOf(radius);
  const b = 2;
  final area = menu.outerRect
      .expandToInclude(source.outerRect)
      .inflate(2 * step);
  final cols = ((area.width / step).ceil() ~/ b) * b + b + 1;
  final rows = ((area.height / step).ceil() ~/ b) * b + b + 1;
  final reach = MenuFusion.reachOf(radius);
  final kernel = Float64List(2 * reach + 1);
  var sum = 0.0;
  for (var k = -reach; k <= reach; k++) {
    final x = k * step / radius;
    final w = math.exp(-0.5 * x * x);
    kernel[k + reach] = w;
    sum += w;
  }
  for (var k = 0; k < kernel.length; k++) {
    kernel[k] /= sum;
  }
  final boxes = OutlineBoxes([menu, source]);
  final f = BlurredUnion(boxes, area, step, cols, rows, kernel);
  final shift = 1.26 * radius;
  final band = shift + 1.5 * step;
  final fieldCols = (cols - 1) ~/ stride + 1;
  final fieldRows = (rows - 1) ~/ stride + 1;
  final trace = BlurScratch.trace(cols * rows);
  final clearance = BlurScratch.field(2, fieldCols * fieldRows);
  final optics = withField
      ? _MenuOptics(
          boxes,
          area,
          step,
          radius,
          stride,
          fieldCols,
          fieldRows,
        )
      : null;
  final reachOfEdge = step * math.sqrt2 + b * step * math.sqrt1_2;
  // The field is blurred as deep as a renderer that shades the body reads
  // it; for the edge alone, only as deep as decides which blocks can hold
  // the edge (no deeper than the full fusion), so both trace the same
  // blocks.
  final double depth = math.max(
    band,
    optics == null
        ? math.min(MenuFusion.shadedDepth, shift + reachOfEdge)
        : MenuFusion.shadedDepth,
  );
  for (var fj = 0; fj < fieldRows; fj++) {
    final j = fj * stride;
    optics?.row(fj, area.top + j * step);
    for (var fi = 0; fi < fieldCols; fi++) {
      final i = fi * stride;
      final at = fj * fieldCols + fi;
      final dg = f.menuDistance(i, j);
      final ds = f.sourceDistance(i, j);
      final double raw = math.min(dg, ds);
      f.remember(i, j, raw);
      final exact = raw <= band && raw >= -depth;
      final value = exact ? f.smoothed(i, j, dg, ds) : raw;
      // The blur moves the field by at most `shift`, so where it is not
      // evaluated the unblurred distance less `shift` bounds the clearance
      // from below: no block that holds the edge is left out, and below
      // `depth` the bound and the blurred clearance both exceed
      // `reachOfEdge`, so the edge alone and the full fusion flag the same
      // blocks.
      clearance[at] = exact ? value.abs() : raw.abs() - shift;
      trace[j * cols + i] = value;
      optics?.node(fi, at, value, dg, ds);
    }
  }
  final blockCols = (cols - 1) ~/ b;
  final blockRows = (rows - 1) ~/ b;
  final near = Uint8List(blockCols * blockRows);
  final span = b ~/ stride;
  for (var bj = 0; bj < blockRows; bj++) {
    for (var bi = 0; bi < blockCols; bi++) {
      final corner = bj * span * fieldCols + bi * span;
      final double nearest = math.min(
        math.min(clearance[corner], clearance[corner + span]),
        math.min(
          clearance[corner + span * fieldCols],
          clearance[corner + span * fieldCols + span],
        ),
      );
      if (nearest <= reachOfEdge) {
        near[bj * blockCols + bi] = 1;
        if (stride == 1) continue;
        final topDone = bj > 0 && near[(bj - 1) * blockCols + bi] != 0;
        final leftDone = bi > 0 && near[bj * blockCols + bi - 1] != 0;
        for (var j = bj * b; j <= bj * b + b; j++) {
          if (topDone && j == bj * b) continue;
          for (var i = bi * b; i <= bi * b + b; i++) {
            if (((i | j) & 1) == 0 || (leftDone && i == bi * b)) continue;
            final dg = f.menuDistance(i, j);
            final ds = f.sourceDistance(i, j);
            final double raw = math.min(dg, ds);
            f.remember(i, j, raw);
            trace[j * cols + i] = raw.abs() > band
                ? raw
                : f.smoothed(i, j, dg, ds);
          }
        }
      }
    }
  }
  if (optics == null) {
    return outlineEdgeParts(
      trace: trace,
      cols: cols,
      rows: rows,
      near: near,
      blockCols: blockCols,
      block: b,
      left: area.left,
      top: area.top,
      step: step,
    );
  }
  return outlinePartsFromFields(
    trace: trace,
    cols: cols,
    rows: rows,
    near: near,
    blockCols: blockCols,
    block: b,
    distance: optics.distance,
    halfMinor: optics.halfMinor,
    turn: optics.turn,
    stride: stride,
    left: area.left,
    top: area.top,
    step: step,
  );
}

/// What a renderer shades a menu fusion from, per node of its field grid:
/// the blurred distance, the half thickness of the shape the node belongs
/// to and the turn of its normal toward the shapes' optical corners.
class _MenuOptics(
  final OutlineBoxes _boxes,
  Rect area,
  double step,
  double radius,
  int stride,
  int fieldCols,
  int fieldRows,
) {
  this
    : _halfMenu = _boxes.halfMinor(0),
      _halfSource = _boxes.halfMinor(1),
      _blend = math.max(radius, step),
      distance = BlurScratch.field(0, fieldCols * fieldRows),
      halfMinor = BlurScratch.field(1, fieldCols * fieldRows),
      turn = BlurScratch.field(3, 2 * fieldCols * fieldRows),
      _cornerColumns = BlurScratch.columns(fieldCols),
      _menuOptics = _OpticalCorners(_boxes, 0, fieldCols, fieldRows),
      _sourceOptics = _OpticalCorners(_boxes, 1, fieldCols, fieldRows) {
    _menuTurns = _boxes.turns(0);
    _sourceTurns = _boxes.turns(1);
    _sourceTurn[0] = 1;
    for (var fi = 0; fi < fieldCols; fi++) {
      final x = area.left + fi * stride * step;
      _cornerColumns[fi] =
          (_menuTurns && _boxes.inOpticalCornerColumns(0, x) ? 1 : 0) |
          (_sourceTurns && _boxes.inOpticalCornerColumns(1, x) ? 2 : 0);
      _menuOptics.column(fi, x);
      _sourceOptics.column(fi, x);
    }
  }

  final double _halfMenu;
  final double _halfSource;
  final double _blend;

  /// The blurred distance at each field node.
  final Float64List distance;

  /// The half thickness of the shape each field node belongs to.
  final Float64List halfMinor;

  /// The optical turn of the normal at each field node, (cos, sin).
  final Float64List turn;

  final Uint8List _cornerColumns;
  final _OpticalCorners _menuOptics;
  final _OpticalCorners _sourceOptics;
  final Float64List _sourceTurn = Float64List(2);
  bool _menuTurns = false;
  bool _sourceTurns = false;
  int _fj = 0;
  int _cornerRow = 0;

  /// Starts field row [fj] at [y].
  @pragma('vm:prefer-inline')
  void row(int fj, double y) {
    _fj = fj;
    _cornerRow =
        (_menuTurns && _boxes.inOpticalCornerRows(0, y) ? 1 : 0) |
        (_sourceTurns && _boxes.inOpticalCornerRows(1, y) ? 2 : 0);
    _menuOptics.row(fj, y);
    _sourceOptics.row(fj, y);
  }

  /// Records field node [at], column [fi] of the current row, whose
  /// blurred distance is [value], the menu's distance [dg] and the
  /// button's [ds].
  @pragma('vm:prefer-inline')
  @pragma('vm:unsafe:no-bounds-checks')
  void node(int fi, int at, double value, double dg, double ds) {
    final turn = this.turn;
    final sourceTurn = _sourceTurn;
    final corner = _cornerRow & _cornerColumns[fi];
    distance[at] = value;
    final share = 0.5 + (ds - dg) / (2 * _blend);
    final towardMenu = share < 0
        ? 0
        : share > 1
        ? 1
        : share;
    halfMinor[at] = _halfSource + (_halfMenu - _halfSource) * towardMenu;
    final menuCorner = corner & 1 != 0;
    final sourceCorner = corner & 2 != 0;
    if (menuCorner) {
      _menuOptics.turn(fi, _fj, turn, at * 2);
    } else {
      turn[at * 2] = 1;
      turn[at * 2 + 1] = 0;
    }
    if (sourceCorner) {
      _sourceOptics.turn(fi, _fj, sourceTurn, 0);
    } else {
      sourceTurn[0] = 1;
      sourceTurn[1] = 0;
    }
    if ((menuCorner || sourceCorner) && towardMenu < 1) {
      turn[at * 2] =
          sourceTurn[0] + (turn[at * 2] - sourceTurn[0]) * towardMenu;
      turn[at * 2 + 1] =
          sourceTurn[1] + (turn[at * 2 + 1] - sourceTurn[1]) * towardMenu;
      normalizeTurn(turn, at * 2);
    }
  }
}

/// The optical turn of one rounded box (`OutlineBoxes.opticalTurn`)
/// over the field grid, its per-axis terms computed once per column, for
/// the top and the bottom corner of its side, and once per row, for the left
/// and the right one.
class _OpticalCorners(
  final OutlineBoxes _boxes,
  final int _box,
  int cols,
  int rows,
) {
  this
    : _columns = BlurScratch.optics(_box * 2, cols * _stride),
      _rows = BlurScratch.optics(_box * 2 + 1, rows * _stride) {
    for (var corner = 0; corner < 4; corner++) {
      final exact = _boxes.cornerOf(
        _box,
        right: corner & 1 != 0,
        bottom: corner & 2 != 0,
      );
      _exact[corner] = exact;
      _optical[corner] = _boxes.opticalOf(_box, exact);
    }
  }

  // The offset from the center, 1 past it and 0 short of it, and for each of
  // the two corners there the offsets past its optical and its exact inner
  // corner.
  static const int _stride = 6;

  // Per corner: top left, top right, bottom left, bottom right.
  final Float64List _exact = Float64List(4);
  final Float64List _optical = Float64List(4);
  final Float64List _columns;
  final Float64List _rows;

  /// Records field column [fi] at [x].
  @pragma('vm:prefer-inline')
  void column(int fi, double x) {
    final p = x - _boxes.centerX(_box);
    final a = p.abs() - _boxes.halfX(_box);
    final side = p < 0 ? 0 : 1;
    final at = fi * _stride;
    _columns[at] = p;
    _columns[at + 1] = side.toDouble();
    _columns[at + 2] = a + _optical[side];
    _columns[at + 3] = a + _exact[side];
    _columns[at + 4] = a + _optical[side + 2];
    _columns[at + 5] = a + _exact[side + 2];
  }

  /// Records field row [fj] at [y].
  @pragma('vm:prefer-inline')
  void row(int fj, double y) {
    final p = y - _boxes.centerY(_box);
    final a = p.abs() - _boxes.halfY(_box);
    final half = p < 0 ? 0 : 1;
    final at = fj * _stride;
    _rows[at] = p;
    _rows[at + 1] = half.toDouble();
    _rows[at + 2] = a + _optical[half * 2];
    _rows[at + 3] = a + _exact[half * 2];
    _rows[at + 4] = a + _optical[half * 2 + 1];
    _rows[at + 5] = a + _exact[half * 2 + 1];
  }

  /// The rotation from the exact normal at field node ([fi], [fj]) to
  /// the optical one, as (cos, sin) written into [out] at [at].
  @pragma('vm:unsafe:no-bounds-checks')
  void turn(int fi, int fj, Float64List out, int at) {
    final column = fi * _stride;
    final row = fj * _stride;
    final side = _columns[column + 1].toInt();
    final half = _rows[row + 1].toInt();
    final corner = half * 2 + side;
    writeOpticalTurn(
      exact: _exact[corner],
      optical: _optical[corner],
      ox: _columns[column + 2 + 2 * half],
      oy: _rows[row + 2 + 2 * side],
      ex: _columns[column + 3 + 2 * half],
      ey: _rows[row + 3 + 2 * side],
      mirrored: (_columns[column] < 0) != (_rows[row] < 0),
      out: out,
      at: at,
    );
  }
}
