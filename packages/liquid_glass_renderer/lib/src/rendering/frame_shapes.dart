import 'dart:collection';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/src/painting/drawn_shape.dart';
import 'package:liquid_glass_renderer/src/painting/glass_color_model.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_body.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_field.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_shape.dart';
import 'package:liquid_glass_renderer/src/painting/rects.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';
import 'package:liquid_glass_renderer/src/painting/shape_row.dart';
import 'package:liquid_glass_renderer/src/painting/squircle_corners.dart';
import 'package:liquid_glass_renderer/src/painting/squircle_corners_field.dart';
import 'package:liquid_glass_renderer/src/rendering/drawn_values.dart';
import 'package:liquid_glass_renderer/src/rendering/render_liquid_glass_geometry.dart';
import 'package:liquid_glass_renderer/src/rendering/shape_cut.dart';

/// What a glass layer's last painted frame committed to the retained layer
/// tree.
@internal
enum GlassFrameState {
  /// The frame drew no glass effect: no shapes are registered, or none is
  /// drawn and the effect keeps no geometry.
  empty,

  /// Shapes are registered but none is drawn ([FrameShapes.drawn]).
  idle,

  /// The frame drew the glass effect for at least one drawn shape.
  active,
}

/// One shape a layer's committed frame draws.
@internal
final class FrameShape {
  FrameShape._(this.committed, this.shape, this.basis, this._within);

  /// The geometry that holds [shape], built by the glass itself or by the
  /// blend group it joins.
  final CommittedGeometry committed;

  /// The shape.
  final ShapeGeometry shape;

  /// How the shape's axes map into the layer, invertibly.
  final ShapeBasis basis;

  /// How much larger the layer draws the shape than its own coordinates have
  /// it, the mean of its two axes.
  double get scale => sqrt(basis.determinant.abs());

  // What the clips around the shape, and not around every shape of its layer,
  // leave to draw in, in the layer's coordinates; null where there are none.
  final RRect? _within;

  /// The box the clips around the shape, and not around every shape of its
  /// layer, cut it to, in the layer's coordinates; null where they take nothing
  /// of its silhouette.
  ///
  /// The clips around every shape are layers around the glass
  /// (`RetainedGlassClip`). These cut the shape as it is drawn.
  late final RRect? cut = switch (_within) {
    final within?
        when !shapeCutHolds(
          within,
          mapShapeCut(
            toLayer,
            shape.shape.roundBoxIn(shape.renderObject.drawnBounds),
          ),
        ) =>
      within,
    _ => null,
  };

  /// Whether its own clips [cut] it.
  bool get isCut => cut != null;

  /// [silhouette], this shape's in the layer, without what the [cut] takes.
  Path cutTo(Path silhouette) => switch (cut) {
    final cut? => Path.combine(
      PathOperation.intersect,
      silhouette,
      Path()..addRRect(cut),
    ),
    null => silhouette,
  };

  /// The outline of a [LiquidPathShape] at the size it draws, or null for any
  /// other shape.
  late final PathShapeBody? body = _bodyOf(shape);

  static PathShapeBody? _bodyOf(ShapeGeometry shape) => switch (shape.shape) {
    final LiquidPathShape path => path.bodyIn(shape.renderObject.paintSize),
    _ => null,
  };

  /// The outline of a [LiquidPathShape] measured, far enough around it for the
  /// blend of its group, or null for any other shape and for a path that
  /// encloses nothing.
  late final LiquidGlassField? field = body?.fieldFusing(
    committed.source.isContainer ? committed.cache.blend : 0,
  );

  /// The field that fake glass draws the shape's surface from, or null for a
  /// shape its shader works out from a few numbers.
  LiquidGlassField? get surfaceField => switch (shape.shape) {
    LiquidRoundedSuperellipse(:final borderRadius)
        when shape.shape.isLopsided =>
      SquircleCorners.of(
        borderRadius,
        steadySize(shape.renderObject.paintSize),
      ).field,
    _ => field,
  };

  /// How the shape's body maps into the layer as laid out: [basis] without
  /// the scale its live frame draws it at, where its geometry is a container
  /// ([RenderLiquidGlassGeometry.isContainer]), [basis] elsewhere.
  ///
  /// iOS 27 sizes the recipe of a container by its elements' frames, and the
  /// scale an element grows, pulses or leaves with changes only its shape: a
  /// lens and blur sized by the drawn shapes would move every element of the
  /// container as one of them animates. Glass on its own scales whole, as a
  /// view under a transform does.
  late final ShapeBasis restingBasis = _restingBasis();

  /// [scale] as laid out.
  double get restingScale => sqrt(restingBasis.determinant.abs());

  /// The size of the shape's body as laid out, in its own coordinates: the
  /// size it rests at in a container ([ShapeGeometry.restingSize]), as drawn
  /// elsewhere.
  late final Size restingSize = committed.source.isContainer
      ? shape.restingSize
      : shape.renderObject.paintSize;

  ShapeBasis _restingBasis() {
    if (!committed.source.isContainer) return basis;
    final LiquidGlassBody(:scaleX, :scaleY) = shape.renderObject.body;
    if (scaleX == 1 && scaleY == 1) return basis;
    final (:axisX, :axisY, :determinant) = basis;
    return (
      axisX: axisX / scaleX,
      axisY: axisY / scaleY,
      determinant: determinant / (scaleX * scaleY),
    );
  }

  /// The shorter side of the shape's bounds in the layer's logical pixels,
  /// at its [restingSize] through its [restingBasis].
  double get restingShortSide {
    if (body != null && !committed.source.isContainer) {
      return MatrixUtils.transformRect(
        toLayer,
        Offset.zero & shape.renderObject.paintSize,
      ).shortestSide;
    }
    if (body == null &&
        identical(restingBasis, basis) &&
        restingSize == shape.renderObject.paintSize) {
      return MatrixUtils.transformRect(
        committed.toLayer,
        shape.shapeBounds,
      ).shortestSide;
    }
    final Size(:width, :height) = restingSize;
    final (:axisX, :axisY, determinant: _) = restingBasis;
    return min(
      width * axisX.dx.abs() + height * axisY.dx.abs(),
      width * axisX.dy.abs() + height * axisY.dy.abs(),
    );
  }

  /// The transform from the shape's own coordinates into the layer, over
  /// storage no one can write, so it may be kept past the frame.
  late final Matrix4 toLayer = Matrix4.fromFloat64List(
    switch (shape.shapeToGeometry) {
      final toGeometry? => committed.toLayer.multiplied(toGeometry),
      null => committed.toLayer.clone(),
    }.storage.asUnmodifiableView(),
  );

  /// The box in the layer that holds what the shape draws, a path past its own
  /// box too.
  late final Rect boundsInLayer = MatrixUtils.transformRect(
    toLayer,
    shape.renderObject.drawnBounds,
  );

  /// The shape's glow where it draws.
  DrawnGlow? get glow => shape.renderObject.glow;
}

/// A geometry a glass layer's frame committed: the render object it came
/// from, the cache that render object built, and its transform into the
/// layer.
@internal
@immutable
final class CommittedGeometry {
  /// Commits [cache] of [source] at [toLayer].
  const CommittedGeometry(this.source, this.cache, this.toLayer);

  /// The render object the geometry came from.
  final RenderLiquidGlassGeometry source;

  /// The geometry [source] built.
  final GeometryCache cache;

  /// The transform from the geometry into the layer.
  final Matrix4 toLayer;

  /// This geometry with a transform of its own, which a later poll cannot
  /// move.
  CommittedGeometry snapshot() =>
      CommittedGeometry(source, cache, toLayer.clone());

  /// Whether [other] is this geometry at the same revision: the same render
  /// object at the same revision, wherever it lies.
  bool sameRevision(CommittedGeometry other) =>
      identical(source, other.source) && cache.revision == other.cache.revision;

  /// Whether [other] is this geometry built from the same inputs: the same
  /// render object and cache, at the same transform.
  bool sameInputs(CommittedGeometry other) =>
      identical(source, other.source) &&
      identical(cache, other.cache) &&
      MatrixUtils.matrixEquals(toLayer, other.toLayer);
}

/// What [shapes] of one group cover: a rect for each shape, or for each set of
/// shapes near enough to fuse at [blend], grown by what fusing adds. A shape
/// with none that near covers its own bounds.
@internal
List<Rect> fusedParts(Iterable<Rect> shapes, double blend) {
  final parts = <(Rect, bool fuses)>[];
  for (final shape in shapes) {
    var part = shape;
    var fuses = false;
    for (var i = parts.length - 1; i >= 0; i--) {
      if (!meets(parts[i].$1.inflate(blend), part)) continue;
      part = part.expandToInclude(parts.removeAt(i).$1);
      fuses = true;
      i = parts.length;
    }
    parts.add((part, fuses));
  }
  return [
    for (final (part, fuses) in parts)
      part.inflate(fuses ? blend * smoothUnionDepth : 0),
  ];
}

/// The shapes a glass layer's frame committed, and the ones it draws: those
/// that show ([ShapeGeometry.shows]) through a transform that keeps them a
/// shape, a [LiquidPathShape] where its path encloses anything.
@internal
final class FrameShapes {
  final List<CommittedGeometry> _geometries = [];
  final List<FrameShape> _drawn = [];
  double? _smallestShortSide;
  List<Rect>? _parts;

  /// The committed geometries in paint order, each with its transform into
  /// the layer.
  late final List<CommittedGeometry> geometries = UnmodifiableListView(
    _geometries,
  );

  /// The committed shapes the layer draws, in paint order.
  late final List<FrameShape> drawn = UnmodifiableListView(_drawn);

  /// Whether it draws a shape that the geometry pass reads from a texture.
  bool get drawsPaths =>
      _drawn.any((drawn) => drawn.shape.shape.rawType.isTexture);

  /// What the layer's shapes cover, in its coordinates: the [fusedParts] of
  /// each of its geometries, as the group's own bounds are.
  List<Rect> get parts => _parts ??= _partsOf(_drawn);

  static List<Rect> _partsOf(List<FrameShape> drawn) {
    final parts = <Rect>[];
    final group = <Rect>[];
    for (final (i, FrameShape(:committed, :shape)) in drawn.indexed) {
      group.add(shape.shapeBounds);
      if (i + 1 < drawn.length &&
          identical(drawn[i + 1].committed, committed)) {
        continue;
      }
      for (final part in fusedParts(group, committed.cache.blend)) {
        parts.add(MatrixUtils.transformRect(committed.toLayer, part));
      }
      group.clear();
    }
    return parts;
  }

  /// The short side the layer's blur and shared color model are worn at:
  /// that of the smallest drawn shape in the layer's logical pixels
  /// ([FrameShape.restingShortSide]), at least one, or the widest a fitted
  /// blur grows to ([blurFitShortSides]) where none draws.
  double get wornShortSide =>
      max(1, _smallestShortSide ?? blurFitShortSides.largest);

  /// The short side of the smallest drawn shape in the layer's logical
  /// pixels ([FrameShape.restingShortSide]), or null where none draws.
  double? get shownShortSide => _smallestShortSide;

  /// The state of this frame in an effect that [encodesGeometry] or not.
  GlassFrameState state({required bool encodesGeometry}) {
    if (_geometries.isEmpty) return GlassFrameState.empty;
    if (_drawn.isNotEmpty) return GlassFrameState.active;
    return encodesGeometry ? GlassFrameState.idle : GlassFrameState.empty;
  }

  /// Takes [geometries] as the committed frame, each shape cut to what
  /// [cutOf] gives ([FrameShape.cut]).
  void commit(
    List<CommittedGeometry> geometries, {
    RRect? Function(RenderBox shape)? cutOf,
  }) {
    _geometries
      ..clear()
      ..addAll(geometries);
    _drawn.clear();
    _smallestShortSide = null;
    _parts = null;
    for (final committed in geometries) {
      for (final shape in committed.cache.shapes) {
        if (!shape.shows) continue;
        final basis = _basis(shape, committed.toLayer);
        if (basis == null) continue;
        final drawn = FrameShape._(
          committed,
          shape,
          basis,
          cutOf?.call(shape.renderObject),
        );
        if (drawn.body != null && drawn.field == null) continue;
        _drawn.add(drawn);
        final side = steadySide(drawn.restingShortSide);
        if (side <= 0) continue;
        _smallestShortSide = min(_smallestShortSide ?? side, side);
      }
    }
  }

  static ShapeBasis? _basis(ShapeGeometry shape, Matrix4 geometryToLayer) {
    final shapeToGeometry = shape.shapeToGeometry;
    return shapeBasisOf(
      (point) => MatrixUtils.transformPoint(
        geometryToLayer,
        shapeToGeometry == null
            ? point
            : MatrixUtils.transformPoint(shapeToGeometry, point),
      ),
    );
  }
}
