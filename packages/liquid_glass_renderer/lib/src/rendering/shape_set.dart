import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_field.dart';
import 'package:liquid_glass_renderer/src/painting/rects.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';
import 'package:liquid_glass_renderer/src/painting/shape_row.dart';
import 'package:liquid_glass_renderer/src/painting/shape_texels.dart';
import 'package:liquid_glass_renderer/src/painting/squircle_corners.dart';
import 'package:liquid_glass_renderer/src/rendering/appearance.dart';
import 'package:liquid_glass_renderer/src/rendering/frame_shapes.dart';
import 'package:liquid_glass_renderer/src/rendering/shape_cut.dart';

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
    required this.fields,
    required this.corners,
    required this.cuts,
  });

  ShapeSet._unmodifiable({
    required List<double> shapes,
    required List<double> superellipses,
    required List<double> superellipsesLower,
    required List<double> boxes,
    required List<double> turns,
    required List<double> restingHalves,
    required List<WornAppearance> appearances,
    required List<LiquidGlassField?> fields,
    required List<SquircleCorners?> corners,
    required List<RRect?> cuts,
  }) : this._(
         shapes: List.unmodifiable(shapes),
         superellipses: List.unmodifiable(superellipses),
         superellipsesLower: List.unmodifiable(superellipsesLower),
         boxes: List.unmodifiable(boxes),
         turns: List.unmodifiable(turns),
         restingHalves: List.unmodifiable(restingHalves),
         appearances: List.unmodifiable(appearances),
         fields: List.unmodifiable(fields),
         corners: List.unmodifiable(corners),
         cuts: List.unmodifiable(cuts),
       );

  /// The [drawn] shapes of a frame, in their order; the first shape of each
  /// geometry carries a negative blend marker, which starts a group. With
  /// [pathsAsBoxes] a shape that would be read from a texture ([texelsAt])
  /// counts as its box, for a layer whose own field is the outline of all its
  /// glass.
  ///
  /// With [turnsToCenter] the shapes of a group whose largest is more than
  /// [GlassShift.leanAbove] across turn their optical normals by
  /// [centerTurn], as iOS 27 regular glass does.
  factory ShapeSet.encode(
    List<FrameShape> drawn, {
    required double devicePixelRatio,
    bool turnsToCenter = false,
    bool pathsAsBoxes = false,
  }) {
    final dpr = devicePixelRatio;
    final shapes = <double>[];
    final superellipses = <double>[];
    final superellipsesLower = <double>[];
    final boxes = <double>[];
    final turns = <double>[];
    final restingHalves = <double>[];
    final appearances = <WornAppearance>[];
    final fields = <LiquidGlassField?>[];
    final corners = <SquircleCorners?>[];
    final cuts = <RRect?>[];
    final toMatte = Matrix4.diagonal3Values(dpr, dpr, 1);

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

    for (final (index, frameShape) in drawn.indexed) {
      final firstInGroup =
          index == 0 ||
          !identical(
            drawn[index - 1].committed.cache,
            frameShape.committed.cache,
          );
      if (firstInGroup) endGroup();
      final FrameShape(
        :shape,
        committed: CommittedGeometry(cache: geometry),
        :basis,
        :restingBasis,
      ) = frameShape;

      // What the widget above worked out from where it lies on the screen
      // rounds off otherwise wherever it moves.
      final localSize = steadySize(shape.renderObject.paintSize);
      final field = pathsAsBoxes ? null : frameShape.field;
      final row = ShapeRow.of(
        shape.shape,
        size: localSize,
        center: steadyOffset(
          MatrixUtils.transformPoint(
            frameShape.toLayer,
            localSize.center(Offset.zero),
          ),
        ),
        basis: basis,
        devicePixelRatio: dpr,
        blend: geometry.blend,
        startsGroup: firstInGroup,
        measured: field == null
            ? null
            : (field: field, bounds: frameShape.body!.bounds),
        noTexture: pathsAsBoxes,
      );
      shapes.addAll(row.shape);
      superellipses.addAll(row.superellipse);
      superellipsesLower.addAll(row.superellipseLower);
      boxes.addAll(row.box);
      fields.add(field);
      corners.add(row.corners);
      final restingScale = identical(restingBasis, basis)
          ? row.at(ShapeLane.distanceScale)
          : leastSingularValue(
              restingBasis.axisX.dx,
              restingBasis.axisY.dx,
              restingBasis.axisX.dy,
              restingBasis.axisY.dy,
            );
      final cut = pathsAsBoxes ? null : frameShape.cut;
      cuts.add(cut == null ? null : mapShapeCut(toMatte, cut));
      appearances.add(shape.appearance);
      final resting = frameShape.restingSize;
      // A path is as thick as its body, whose box says nothing of it.
      final thickness = field == null
          ? 1.0
          : 2 * ShapeRow.halfThicknessOf(field) / localSize.shortestSide;
      restingHalves.add(
        resting.shortestSide * dpr / 2 * restingScale * thickness,
      );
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
      fields: fields,
      corners: corners,
      cuts: cuts,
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
    final fields = <LiquidGlassField?>[];
    final corners = <SquircleCorners?>[];
    final cuts = <RRect?>[];
    for (final (set, by) in sets) {
      final from = shapes.length;
      shapes.addAll(set.shapes);
      for (var i = from; i < shapes.length; i += ShapeRow.shapeFloats) {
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
      fields.addAll(set.fields);
      corners.addAll(set.corners);
      cuts.addAll(set.cuts.map((cut) => cut?.shift(by)));
    }
    return ShapeSet._unmodifiable(
      shapes: shapes,
      superellipses: superellipses,
      superellipsesLower: superellipsesLower,
      boxes: boxes,
      turns: turns,
      restingHalves: restingHalves,
      appearances: appearances,
      fields: fields,
      corners: corners,
      cuts: cuts,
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
    List<LiquidGlassField?>? fields,
    List<SquircleCorners?>? corners,
    List<RRect?>? cuts,
  }) {
    final count = shapes.length ~/ ShapeRow.shapeFloats;
    final squircles = List<double>.unmodifiable(
      superellipses ?? List<double>.filled(count * ShapeRow.squircleFloats, 0),
    );
    return ShapeSet._(
      shapes: List.unmodifiable(shapes),
      superellipses: squircles,
      superellipsesLower: List.unmodifiable(
        superellipsesLower ??
            List<double>.filled(count * ShapeRow.squircleFloats, 0),
      ),
      boxes: List.unmodifiable(boxes),
      turns: List.filled(count, 0),
      restingHalves: List.unmodifiable([
        for (var i = 0; i < count; i++) _drawnHalf(shapes, squircles, i),
      ]),
      appearances: List.unmodifiable(
        appearances ?? List.filled(count, WornAppearance.unlit),
      ),
      fields: List.unmodifiable(fields ?? List.filled(count, null)),
      corners: List.unmodifiable(corners ?? List.filled(count, null)),
      cuts: List.unmodifiable(cuts ?? List.filled(count, null)),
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
    fields: [],
    corners: [],
    cuts: [],
  );

  /// How far iOS 27 turns the optical normal of large regular glass from its
  /// edge's to the line from its center, the two mixed and made a unit again,
  /// as on iOS 27.
  static const double centerTurn = 0.5;

  /// A row of [ShapeLane]s a shape.
  final List<double> shapes;

  /// A row of [SquircleLane]s a shape: its superellipse, or a pair's top
  /// half; of [PathLane]s for a shape read from a texture ([texelsAt]).
  final List<double> superellipses;

  /// A row of [SquircleLane]s a shape: a pair's bottom half, zeros for every
  /// other shape.
  final List<double> superellipsesLower;

  /// [lane] of shape [shape]'s row.
  double at(int shape, ShapeLane lane) =>
      shapes[shape * ShapeRow.shapeFloats + lane.index];

  /// [lane] of shape [shape]'s superellipse, or with [lower] of a pair's
  /// bottom half.
  double squircleAt(int shape, SquircleLane lane, {bool lower = false}) =>
      (lower
      ? superellipsesLower
      : superellipses)[shape * ShapeRow.squircleFloats + lane.index];

  /// [lane] of the path [shape].
  double pathAt(int shape, PathLane lane) =>
      superellipses[shape * ShapeRow.squircleFloats + lane.index];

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

  /// The outline of each path among the shapes, in its own coordinates; null
  /// for every other shape.
  final List<LiquidGlassField?> fields;

  /// The quadrants of each squircle among the shapes whose left corners differ
  /// from its right ones, in its own coordinates; null for every other shape.
  final List<SquircleCorners?> corners;

  /// What the geometry pass reads of shape [shape] from a texture; null for one
  /// its rows tell of alone.
  ShapeTexels? texelsAt(int shape) =>
      fields[shape]?.texels ?? corners[shape]?.texels;

  /// What the clips around each shape, and not around every other of its
  /// layer, leave of it, in device pixels of the matte ([FrameShape.cut]); null
  /// for a shape they cut nothing off.
  final List<RRect?> cuts;

  /// The shapes one by one.
  Iterable<ShapeRow> get rows sync* {
    for (var i = 0; i < count; i++) {
      List<double> of(List<double> all, int floats) =>
          all.sublist(i * floats, (i + 1) * floats);
      yield ShapeRow(
        shape: of(shapes, ShapeRow.shapeFloats),
        superellipse: of(superellipses, ShapeRow.squircleFloats),
        superellipseLower: of(superellipsesLower, ShapeRow.squircleFloats),
        box: of(boxes, 4),
        field: fields[i],
        corners: corners[i],
      );
    }
  }

  /// Whether the geometry pass reads any shape from a texture ([texelsAt]).
  bool get hasTexels =>
      fields.nonNulls.isNotEmpty || corners.nonNulls.isNotEmpty;

  /// Whether any shape is cut ([cuts]).
  bool get hasCuts => cuts.any((cut) => cut != null);

  /// How many shapes the set has.
  int get count => appearances.length;

  /// Whether shape [index] starts its blend group ([ShapeRow.floatsOf]).
  bool startsGroupAt(int index) => at(index, ShapeLane.blendMarker) < 0;

  /// The blend group radius shape [index] carries: 0 for the shape that
  /// starts the group ([ShapeRow.floatsOf]).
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
  double drawnHalfOf(int index) => _drawnHalf(shapes, superellipses, index);

  static double _drawnHalf(
    List<double> shapes,
    List<double> superellipses,
    int index,
  ) {
    double at(ShapeLane lane) =>
        shapes[index * ShapeRow.shapeFloats + lane.index];
    if (at(ShapeLane.type) == RawShapeType.path.shaderIndex) {
      return superellipses[index * ShapeRow.squircleFloats +
              PathLane.halfThickness.index] *
          at(ShapeLane.distanceScale);
    }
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
          shapes: shapes.sublist(0, most * ShapeRow.shapeFloats),
          superellipses: superellipses.sublist(
            0,
            most * ShapeRow.squircleFloats,
          ),
          superellipsesLower: superellipsesLower.sublist(
            0,
            most * ShapeRow.squircleFloats,
          ),
          boxes: boxes.sublist(0, most * 4),
          turns: turns.sublist(0, most),
          restingHalves: restingHalves.sublist(0, most),
          appearances: appearances.sublist(0, most),
          fields: fields.sublist(0, most),
          corners: corners.sublist(0, most),
          cuts: cuts.sublist(0, most),
        );
}
