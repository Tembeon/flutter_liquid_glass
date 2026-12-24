import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_field.dart';
import 'package:liquid_glass_renderer/src/painting/rects.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';
import 'package:liquid_glass_renderer/src/rendering/appearance.dart';
import 'package:liquid_glass_renderer/src/rendering/drawn_values.dart';
import 'package:liquid_glass_renderer/src/rendering/frame_shapes.dart';
import 'package:liquid_glass_renderer/src/rendering/rounded_superellipse_parameters.dart';

/// Half-extents along the matte axes of a shape with local half-size
/// [halfSize] mapped by the affine basis ([axisX], [axisY]). The geometry
/// shader culls with these boxes instead of mapping every pixel into each
/// shape's local space. Ellipses and rounded rectangles are exact;
/// continuous corners extend further into the corner than a circular arc of
/// the same radius, so they use their box.
Size _matteHalfExtents(
  RawShapeType type,
  Size halfSize,
  double cornerRadius,
  Offset axisX,
  Offset axisY,
) {
  double extent(double x, double y) {
    switch (type) {
      case RawShapeType.ellipse:
        return sqrt(pow(x * halfSize.width, 2) + pow(y * halfSize.height, 2));
      case RawShapeType.roundedRectangle:
        final radius = min(cornerRadius, halfSize.shortestSide);
        return x.abs() * (halfSize.width - radius) +
            y.abs() * (halfSize.height - radius) +
            radius * sqrt(x * x + y * y);
      case RawShapeType.squircle:
      case RawShapeType.squirclePair:
        return x.abs() * halfSize.width + y.abs() * halfSize.height;
    }
  }

  return Size(extent(axisX.dx, axisY.dx), extent(axisX.dy, axisY.dy));
}

/// A layer's drawable shapes as the geometry shaders read them, in device
/// pixels of its matte.
///
/// Each encode makes a new set, so a set is the same object exactly while
/// its shapes are.
@internal
@immutable
final class ShapeSet {
  const ShapeSet._({
    required this.shapes,
    required this.superellipses,
    required this.superellipsesLower,
    required this.boxes,
    required this.turns,
    required this.restingHalves,
    required this.appearances,
  });

  ShapeSet._unmodifiable({
    required List<double> shapes,
    required List<double> superellipses,
    required List<double> superellipsesLower,
    required List<double> boxes,
    required List<double> turns,
    required List<double> restingHalves,
    required List<WornAppearance> appearances,
  }) : this._(
         shapes: List.unmodifiable(shapes),
         superellipses: List.unmodifiable(superellipses),
         superellipsesLower: List.unmodifiable(superellipsesLower),
         boxes: List.unmodifiable(boxes),
         turns: List.unmodifiable(turns),
         restingHalves: List.unmodifiable(restingHalves),
         appearances: List.unmodifiable(appearances),
       );

  /// The [drawn] shapes of a frame, in their order, those of a path past the
  /// others; the first shape of each geometry carries a negative blend marker,
  /// which starts a group. A path is a group of its own, and its row its box:
  /// [PathBody.of] gives its outline.
  ///
  /// With [turnsToCenter] the shapes of a group whose largest is more than
  /// [GlassShift.leanAbove] across turn their optical normals by
  /// [centerTurn], as iOS 27 regular glass does.
  factory ShapeSet.encode(
    List<FrameShape> drawn, {
    required double devicePixelRatio,
    bool turnsToCenter = false,
  }) {
    final dpr = devicePixelRatio;
    final shapes = <double>[];
    final superellipses = <double>[];
    final superellipsesLower = <double>[];
    final boxes = <double>[];
    final turns = <double>[];
    final restingHalves = <double>[];
    final appearances = <WornAppearance>[];

    var groupStart = 0;
    var largestArea = 0.0;
    var largestShortSide = 0.0;
    void endGroup() {
      final turn = turnsToCenter && largestShortSide > GlassShift.leanAbove
          ? centerTurn
          : 0.0;
      for (var i = groupStart; i < appearances.length; i++) {
        turns.add(turn);
      }
      groupStart = appearances.length;
      largestArea = 0;
      largestShortSide = 0;
    }

    final ordered = drawn.any((shape) => shape.body != null)
        ? [
            ...drawn.where((shape) => shape.body == null),
            ...drawn.where((shape) => shape.body != null),
          ]
        : drawn;
    for (final (index, frameShape) in ordered.indexed) {
      final alone = frameShape.body != null;
      final firstInGroup =
          alone ||
          index == 0 ||
          !identical(
            ordered[index - 1].committed.cache,
            frameShape.committed.cache,
          );
      if (firstInGroup) endGroup();
      final FrameShape(
        :shape,
        committed: CommittedGeometry(cache: geometry),
        :basis,
      ) = frameShape;
      final (:axisX, :axisY, :determinant) = basis;

      final inverse00 = axisY.dy / determinant;
      final inverse01 = -axisY.dx / determinant;
      final inverse10 = -axisX.dy / determinant;
      final inverse11 = axisX.dx / determinant;

      final distanceScale = leastSingularValue(
        axisX.dx,
        axisY.dx,
        axisX.dy,
        axisY.dy,
      );
      final restingBasis = frameShape.restingBasis;
      final restingScale = identical(restingBasis, basis)
          ? distanceScale
          : leastSingularValue(
              restingBasis.axisX.dx,
              restingBasis.axisY.dx,
              restingBasis.axisX.dy,
              restingBasis.axisY.dy,
            );

      // What the widget above worked out from where it lies on the screen
      // rounds off otherwise wherever it moves.
      final localSize = steadySize(shape.renderObject.paintSize);
      final centerInMatte = steadyOffset(
        MatrixUtils.transformPoint(
          frameShape.toLayer,
          localSize.center(Offset.zero),
        ),
      );

      final outline = shape.shape;
      if (outline.isPair) {
        final halves = roundedSuperellipsePairParameters(
          localSize,
          outline.cornerRadius,
          outline.bottomCornerRadius,
          scale: dpr,
        );
        superellipses.addAll(halves.top.floats);
        superellipsesLower.addAll(halves.geometryBottomFloats);
      } else {
        superellipses.addAll(
          roundedSuperellipseParameters(
            localSize,
            outline.cornerRadius,
            scale: dpr,
          ).floats,
        );
        superellipsesLower.addAll(List<double>.filled(squircleFloats, 0));
      }
      final center = centerInMatte * dpr;
      final cornerRadius = outline.cornerRadius * dpr;
      final type = outline.rawType;
      final halfExtents = _matteHalfExtents(
        type,
        localSize * dpr / 2,
        cornerRadius,
        axisX,
        axisY,
      );
      boxes.addAll([
        center.dx - halfExtents.width,
        center.dy - halfExtents.height,
        center.dx + halfExtents.width,
        center.dy + halfExtents.height,
      ]);
      shapes.addAll(
        row(
          type: type,
          width: localSize.width * dpr,
          height: localSize.height * dpr,
          radius: cornerRadius,
          inverse: (inverse00, inverse01, inverse10, inverse11),
          center: center,
          distanceScale: distanceScale,
          blend: alone ? 0 : geometry.blend * dpr,
          startsGroup: firstInGroup,
        ),
      );
      appearances.add(shape.appearance);
      final resting = frameShape.restingSize;
      restingHalves.add(resting.shortestSide * dpr / 2 * restingScale);
      final area = resting.width * resting.height * restingScale * restingScale;
      if (area > largestArea) {
        largestArea = area;
        largestShortSide = resting.shortestSide * restingScale;
      }
    }
    endGroup();
    return ShapeSet._unmodifiable(
      shapes: shapes,
      superellipses: superellipses,
      superellipsesLower: superellipsesLower,
      boxes: boxes,
      turns: turns,
      restingHalves: restingHalves,
      appearances: appearances,
    );
  }

  /// The shapes of [sets] in one, each moved by its offset in device pixels
  /// of the matte.
  factory ShapeSet.join(List<(ShapeSet, Offset)> sets) {
    final shapes = <double>[];
    final superellipses = <double>[];
    final superellipsesLower = <double>[];
    final boxes = <double>[];
    final turns = <double>[];
    final restingHalves = <double>[];
    final appearances = <WornAppearance>[];
    for (final (set, by) in sets) {
      final from = shapes.length;
      shapes.addAll(set.shapes);
      for (var i = from; i < shapes.length; i += rowFloats) {
        shapes[i + ShapeLane.centerX.index] += by.dx;
        shapes[i + ShapeLane.centerY.index] += by.dy;
      }
      final box = boxes.length;
      boxes.addAll(set.boxes);
      for (var i = box; i < boxes.length; i += 2) {
        boxes[i] += by.dx;
        boxes[i + 1] += by.dy;
      }
      superellipses.addAll(set.superellipses);
      superellipsesLower.addAll(set.superellipsesLower);
      turns.addAll(set.turns);
      restingHalves.addAll(set.restingHalves);
      appearances.addAll(set.appearances);
    }
    return ShapeSet._unmodifiable(
      shapes: shapes,
      superellipses: superellipses,
      superellipsesLower: superellipsesLower,
      boxes: boxes,
      turns: turns,
      restingHalves: restingHalves,
      appearances: appearances,
    );
  }

  /// Shapes already in the shaders' layout, each with the default
  /// appearance.
  factory ShapeSet.rows({
    required List<double> shapes,
    required List<double> boxes,
    List<double>? superellipses,
    List<double>? superellipsesLower,
    List<WornAppearance>? appearances,
  }) {
    final count = shapes.length ~/ rowFloats;
    return ShapeSet._(
      shapes: List.unmodifiable(shapes),
      superellipses: List.unmodifiable(
        superellipses ?? List<double>.filled(count * squircleFloats, 0),
      ),
      superellipsesLower: List.unmodifiable(
        superellipsesLower ?? List<double>.filled(count * squircleFloats, 0),
      ),
      boxes: List.unmodifiable(boxes),
      turns: List.filled(count, 0),
      restingHalves: List.unmodifiable([
        for (var i = 0; i < count; i++) _drawnHalf(shapes, i),
      ]),
      appearances: List.unmodifiable(
        appearances ?? List.filled(count, WornAppearance.unlit),
      ),
    );
  }

  /// No shapes.
  static const empty = ShapeSet._(
    shapes: [],
    superellipses: [],
    superellipsesLower: [],
    boxes: [],
    turns: [],
    restingHalves: [],
    appearances: [],
  );

  /// How far iOS 27 turns the optical normal of large regular glass from its
  /// edge's to the line from its center, the two mixed and made a unit again,
  /// as on iOS 27.
  static const double centerTurn = 0.5;

  /// The floats of a shape's row in [shapes].
  static final int rowFloats = ShapeLane.values.length;

  /// A shape's row in [shapes]: a [type] [width] by [height] with corners of
  /// [radius] at [center], in device pixels of the matte, read through
  /// [inverse] (the matte-to-shape basis, row by row), its distances scaled
  /// by [distanceScale]. [blend] is its blend group's radius; the shape
  /// starts that group where [startsGroup].
  static List<double> row({
    required RawShapeType type,
    required double width,
    required double height,
    required double radius,
    required Offset center,
    (double, double, double, double) inverse = (1, 0, 0, 1),
    double distanceScale = 1,
    double blend = 0,
    bool startsGroup = true,
  }) {
    final (xx, xy, yx, yy) = inverse;
    return laneRow(ShapeLane.values, {
      ShapeLane.type: type.shaderIndex,
      ShapeLane.width: width,
      ShapeLane.height: height,
      ShapeLane.radius: radius,
      ShapeLane.inverseXX: xx,
      ShapeLane.inverseXY: xy,
      ShapeLane.inverseYX: yx,
      ShapeLane.inverseYY: yy,
      ShapeLane.centerX: center.dx,
      ShapeLane.centerY: center.dy,
      ShapeLane.distanceScale: distanceScale,
      ShapeLane.blendMarker: startsGroup ? -(blend + 1) : blend,
    });
  }

  /// The floats of a shape's row in [superellipses] and
  /// [superellipsesLower].
  static final int squircleFloats = SquircleLane.values.length;

  /// A row of [ShapeLane]s a shape.
  final List<double> shapes;

  /// A row of [SquircleLane]s a shape: its superellipse, or a pair's top
  /// half.
  final List<double> superellipses;

  /// A row of [SquircleLane]s a shape: a pair's bottom half, zeros for every
  /// other shape.
  final List<double> superellipsesLower;

  /// [lane] of shape [shape]'s row.
  double at(int shape, ShapeLane lane) =>
      shapes[shape * rowFloats + lane.index];

  /// [lane] of shape [shape]'s superellipse, or with [lower] of a pair's
  /// bottom half.
  double squircleAt(int shape, SquircleLane lane, {bool lower = false}) =>
      (lower ? superellipsesLower : superellipses)[shape * squircleFloats +
          lane.index];

  /// The radius of the bottom corners of the pair [shape], which its lower
  /// row holds in place of the top octant's semi-axis (`pairBottomRadius` in
  /// sdf.glsl).
  double pairBottomRadiusAt(int shape) =>
      squircleAt(shape, SquircleLane.topAxis, lower: true);

  /// 4 floats a shape: its box in the matte.
  final List<double> boxes;

  /// A float a shape: how far its optical normal turns to the line from its
  /// center, [centerTurn] or 0. The shapes of a blend group turn alike, by
  /// the size of the largest of them as laid out ([restingHalves]), as the
  /// elements of an iOS 27 container do.
  final List<double> turns;

  /// Half the short side of each shape's body as laid out
  /// ([FrameShape.restingSize] through [FrameShape.restingBasis]), in device
  /// pixels of the matte: the size it gives the lens of the other shapes of
  /// its blend group ([lensOf]).
  final List<double> restingHalves;

  /// Each shape's appearance.
  final List<WornAppearance> appearances;

  /// How many shapes the set has.
  int get count => appearances.length;

  /// Whether shape [index] starts its blend group ([row]).
  bool startsGroupAt(int index) => at(index, ShapeLane.blendMarker) < 0;

  /// The blend group radius shape [index] carries: 0 for the shape that
  /// starts the group ([row]).
  double blendAt(int index) => max(at(index, ShapeLane.blendMarker), 0);

  /// The blend marker of shape [index] in a draw that evaluates it next after
  /// shape [before], -1 where it comes first: it starts its blend group there
  /// where the draw leaves out the shape that does.
  double markerAfter(int before, int index) {
    final marker = at(index, ShapeLane.blendMarker);
    if (marker < 0) return marker;
    for (var i = before + 1; i < index; i++) {
      if (startsGroupAt(i)) return -(marker + 1);
    }
    return marker;
  }

  /// How far the geometry pass grows the box of shape [index] ([boxes]), so
  /// that a texel [reach] or more from the grown box lies [reach] or more from
  /// the shape as the pass measures it.
  ///
  /// The pass takes a shape's distance at its least stretch
  /// ([ShapeLane.distanceScale]), so along its greatest one the distance grows
  /// slower than the texels': only there is there any room.
  double boxRoomOf(int index, double reach) {
    double lane(ShapeLane lane) => at(index, lane);
    // The least stretch of the inverse is one over the greatest.
    final evenness =
        lane(ShapeLane.distanceScale) *
        leastSingularValue(
          lane(ShapeLane.inverseXX),
          lane(ShapeLane.inverseXY),
          lane(ShapeLane.inverseYX),
          lane(ShapeLane.inverseYY),
        );
    return max(0, reach / evenness - reach);
  }

  /// How far past their reach the blends of [members] can still pull a
  /// texel's distance in, a group's first shape blending with none. Each
  /// blend takes the most where its shape lies as near as the nearest one
  /// before it, below which the union then already is.
  double smoothingOf(Iterable<int> members) {
    var depth = 0.0;
    for (final member in members) {
      final blend = blendAt(member);
      if (blend <= depth) continue;
      final bite = blend - depth;
      depth += bite * bite * smoothUnionDepth / blend;
    }
    return depth;
  }

  /// Whether any shape turns its normal ([turns]).
  bool get leans => turns.any((turn) => turn > 0);

  /// Half the short side of shape [index] as drawn, in device pixels of the
  /// matte, as the shader that works one shape out reads it.
  double drawnHalfOf(int index) => _drawnHalf(shapes, index);

  static double _drawnHalf(List<double> shapes, int index) {
    double at(ShapeLane lane) => shapes[index * rowFloats + lane.index];
    return min(at(ShapeLane.width), at(ShapeLane.height)) /
        2 *
        at(ShapeLane.distanceScale);
  }

  /// Half the short side that sizes the lens of shape [index], in device
  /// pixels of the matte: the smallest of the shapes of its blend group,
  /// each by as much as it shows, the shape itself as drawn
  /// ([drawnHalfOf]) and the others as laid out ([restingHalves]).
  ///
  /// iOS 27 gives the glass of a container one lens, sized by its smallest
  /// element: a large shape that merges with a small one bends the backdrop
  /// no further than the small one does, all around its rim. The scale an
  /// element grows, pulses or leaves with is its own: it bends that
  /// element's glass, as a transform does a view's, and leaves the lens of
  /// the others as it was; so does a size it grows into place or leaves
  /// with, apart from the one it rests at. A shape that shows less than the
  /// group's most visible one moves the lens toward its own by that share,
  /// from the largest shape's down through the smaller ones: glass that
  /// barely shows barely moves the lens of the glass around it, and a shape
  /// that comes or goes unseen leaves it as it was. Where the shapes show
  /// alike, as a group fading as one does, the lens is the smallest one's.
  double lensOf(int index) {
    var first = index;
    while (first > 0 && !startsGroupAt(first)) {
      first--;
    }
    final members = <(double, double)>[];
    var most = 0.0;
    for (var i = first; i < count; i++) {
      if (i > first && startsGroupAt(i)) break;
      final visibility = appearances[i].visibility.clamp(0.0, 1.0);
      members.add((
        i == index ? drawnHalfOf(i) : restingHalves[i],
        visibility,
      ));
      most = max(most, visibility);
    }
    members.sort((a, b) => b.$1.compareTo(a.$1));
    var lens = members.first.$1;
    for (final (half, visibility) in members.skip(1)) {
      lens += (half - lens) * (most > 0 ? visibility / most : 1);
    }
    return lens;
  }

  /// The first [most] shapes.
  ShapeSet take(int most) => count <= most
      ? this
      : ShapeSet._(
          shapes: shapes.sublist(0, most * rowFloats),
          superellipses: superellipses.sublist(0, most * squircleFloats),
          superellipsesLower: superellipsesLower.sublist(
            0,
            most * squircleFloats,
          ),
          boxes: boxes.sublist(0, most * 4),
          turns: turns.sublist(0, most),
          restingHalves: restingHalves.sublist(0, most),
          appearances: appearances.sublist(0, most),
        );
}

/// The smaller singular value of the 2 x 2 matrix `[[xx, xy], [yx, yy]]`:
/// the least a unit distance can shrink to under it.
double leastSingularValue(double xx, double xy, double yx, double yy) {
  final determinant = xx * yy - xy * yx;
  final trace = xx * xx + xy * xy + yx * yx + yy * yy;
  final spread = sqrt(max(0, trace * trace - 4 * determinant * determinant));
  return sqrt(max(0, (trace - spread) / 2));
}

/// The outline of a path shape where it lies in its layer.
@internal
@immutable
final class PathBody {
  const PathBody._(this.field, this._toLayer);

  factory PathBody._of(FrameShape drawn, {required double turn}) {
    final (:axisX, :axisY, determinant: _) = drawn.basis;
    final origin = MatrixUtils.transformPoint(drawn.toLayer, Offset.zero);
    final body = drawn.body!;
    return PathBody._(
      _turned(
        body.field!,
        (axisX.dx, axisY.dx, axisX.dy, axisY.dy),
        size: body.size,
        turn: turn,
      ),
      (axisX.dx, axisY.dx, axisX.dy, axisY.dy, origin.dx, origin.dy),
    );
  }

  /// The bodies of the paths among [drawn], in the order of their rows, the
  /// last ones of [shapes], encoded from the same shapes.
  static List<PathBody> of(
    List<FrameShape> drawn,
    ShapeSet shapes,
  ) {
    final paths = [
      for (final shape in drawn)
        if (shape.body != null) shape,
    ];
    final first = shapes.count - paths.length;
    return [
      for (final (i, shape) in paths.indexed)
        PathBody._of(shape, turn: shapes.turns[first + i]),
    ];
  }

  /// The outline in the shape's own coordinates, the gradients of its nodes
  /// turned to the layer's axes: the geometry pass takes them as they are.
  final LiquidGlassField field;

  final (double, double, double, double, double, double) _toLayer;

  /// Where the shape's own coordinates lie in a buffer of [devicePixelRatio]
  /// pixels a logical one that begins at [origin], as `BufferField` takes it.
  (double, double, double, double, double, double) toBuffer(
    double devicePixelRatio,
    Offset origin,
  ) {
    final (xx, xy, yx, yy, tx, ty) = _toLayer;
    final dpr = devicePixelRatio;
    return (
      xx * dpr,
      xy * dpr,
      yx * dpr,
      yy * dpr,
      tx * dpr - origin.dx,
      ty * dpr - origin.dy,
    );
  }

  static final Expando<
    ((double, double, double, double), double, LiquidGlassField)
  >
  _lastTurned = Expando();

  // [field] with its gradients as [basis] shows them, and leant to the center
  // of its box of [size] by [turn], as the geometry pass turns those of the
  // other shapes (sdf.glsl).
  static LiquidGlassField _turned(
    LiquidGlassField field,
    (double, double, double, double) basis, {
    required Size size,
    required double turn,
  }) {
    final (xx, xy, yx, yy) = basis;
    if (turn == 0 && xy == 0 && yx == 0 && xx == yy && xx > 0) return field;
    if (_lastTurned[field] case (final last, final by, final turned)?
        when last == basis && by == turn) {
      return turned;
    }
    final determinant = xx * yy - xy * yx;
    final scale = leastSingularValue(xx, xy, yx, yy) / determinant;
    final LiquidGlassField(:samples, :columns, :rows, :origin, :step) = field;
    final to = Float32List.fromList(samples);
    for (var row = 0, at = 0; row < rows; row++) {
      for (var column = 0; column < columns; column++, at += 4) {
        // By the inverse transposed, at the basis's least stretch.
        double x(double gx, double gy) => (yy * gx - yx * gy) * scale;
        double y(double gx, double gy) => (xx * gy - xy * gx) * scale;
        final gx = x(samples[at + 1], samples[at + 2]);
        final gy = y(samples[at + 1], samples[at + 2]);
        if (turn == 0) {
          to[at + 1] = gx;
          to[at + 2] = gy;
          continue;
        }
        final fromX = (origin.dx + column * step) / size.width - 0.5 + 1e-6;
        final fromY = (origin.dy + row * step) / size.height - 0.5 + 1e-6;
        final off = sqrt(fromX * fromX + fromY * fromY);
        if (off <= 0) continue;
        final leanX = gx + x(fromX / off * turn, fromY / off * turn);
        final leanY = gy + y(fromX / off * turn, fromY / off * turn);
        final lean = sqrt(leanX * leanX + leanY * leanY);
        if (lean <= 0) continue;
        final length = sqrt(gx * gx + gy * gy) / lean;
        to[at + 1] = leanX * length;
        to[at + 2] = leanY * length;
      }
    }
    final turned = LiquidGlassField(
      samples: to,
      columns: columns,
      rows: rows,
      origin: origin,
      step: step,
      edge: field.edge,
    );
    _lastTurned[field] = (basis, turn, turned);
    return turned;
  }
}
