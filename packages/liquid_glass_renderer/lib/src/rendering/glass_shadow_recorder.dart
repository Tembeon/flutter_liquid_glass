import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/painting.dart';
import 'package:liquid_glass_renderer/src/painting/glass_work.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_shadow.dart';
import 'package:liquid_glass_renderer/src/painting/rects.dart';
import 'package:liquid_glass_renderer/src/painting/view_pixels.dart';
import 'package:liquid_glass_renderer/src/rendering/frame_shapes.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_bodies.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_joins.dart';
import 'package:liquid_glass_renderer/src/rendering/render_liquid_glass_geometry.dart';
import 'package:liquid_glass_renderer/src/rendering/retained_glass_clip.dart';

/// The exterior shadows of the shapes a glass layer's committed frame draws,
/// drawn and kept in a layer of their own.
///
/// Shapes that run together are one body and cast one shadow, by the outline
/// they form, as iOS 27's do: nowhere two of them, one over the other, and the
/// glass between them casts it too. Each part of the body casts the shadow of
/// the shape it is of, as it wears that shape's look, and shapes in clips of
/// their own cast apart, each cut by its own. NEAR: iOS sizes the
/// shadow of a whole container by its largest shape, and changes that of all
/// the others as one of more than a control's size comes in.
@internal
final class GlassShadowRecorder {
  /// Creates a recorder of the shadows of the shapes [_frame] draws, each
  /// kept inside the individual ancestor clips [_clips] hold for its render
  /// object, cast by the edge of the field [_field] gives where it gives
  /// one, and else by the bodies the shapes form where they run together: in
  /// the joins [_drawnJoins] gives, or where it gives none, for glass that
  /// draws its shapes as one body, in those it finds itself.
  GlassShadowRecorder(
    this._frame,
    this._clips,
    this._field,
    this._drawnJoins,
  );

  final FrameShapes _frame;
  final RetainedGlassClip _clips;
  final LiquidGlassField? Function() _field;
  final List<GlassJoin>? Function() _drawnJoins;

  // The joins no one drew by, or not as far out as a shadow grows.
  final _foundJoins = GlassJoins();

  List<GlassJoin> _joins() {
    var grown = 0.0;
    for (final drawn in _frame.drawn) {
      for (final BoxShadow(:spreadRadius) in drawn.shape.shadows) {
        grown = math.max(grown, spreadRadius * drawn.restingScale);
      }
    }
    if (grown == 0) {
      if (_drawnJoins() case final joins?) return joins;
    }
    return (_foundJoins..update(_frame.drawn, outset: grown)).all;
  }

  /// The joins the last draw found to cast its shadows by.
  List<GlassJoin> get foundJoins => _foundJoins.all;

  final _slot = LayerHandle<ContainerLayer>();
  final _picture = LayerHandle<PictureLayer>();

  bool get _hasShadows =>
      _frame.drawn.any((drawn) => drawn.shape.shadows.isNotEmpty);

  /// The layer [begin] last handed out, or null.
  ContainerLayer? get slot => _slot.layer;

  /// The picture [record] last recorded, wherever it lies now.
  PictureLayer? get picture => _picture.layer;

  /// Forgets what it knew of the committed shapes: they changed.
  void shapesCommitted() => _fading = null;

  // Asked several times a frame; the committed shapes change only where
  // [shapesCommitted] is called.
  bool? _fading;

  /// Whether a drawn shape is partly visible.
  bool get fading => _fading ??= _frame.drawn.any(
    (drawn) => drawn.shape.appearance.visibility < 1,
  );

  List<_Body> _bodies(LiquidGlassField? field, List<GlassJoin> joins) {
    if (field != null) {
      for (final drawn in _frame.drawn) {
        if (drawn.shape.shadows.isEmpty) continue;
        return [_EdgeBody(drawn, field.edge)];
      }
      return const [];
    }
    final drawn = _frame.drawn;
    return [
      for (final body in _apart(joins))
        if (body.length > 1 && _clippedAlike(body)) ...[
          for (final part in _partsOf(body, _castAlike))
            if (drawn[part.first].shape.shadows.isNotEmpty)
              _FusedBody(drawn, part, joins),
        ] else ...[
          for (final place in body)
            if (drawn[place].shape.shadows.isNotEmpty) _ShapeBody(drawn[place]),
        ],
    ];
  }

  // The bodies the drawn shapes form in [joins], each by the places of its
  // shapes.
  List<List<int>> _apart(List<GlassJoin> joins) => GlassBodies(
    _frame.drawn,
    joins: joins,
  ).apart([for (var place = 0; place < _frame.drawn.length; place++) place]);

  // [body] apart by which of its shapes are [alike].
  List<List<int>> _partsOf(
    List<int> body,
    bool Function(ShapeGeometry a, ShapeGeometry b) alike,
  ) {
    final parts = <List<int>>[];
    for (final place in body) {
      final shape = _frame.drawn[place].shape;
      final part = parts
          .where((part) => alike(_frame.drawn[part.first].shape, shape))
          .firstOrNull;
      if (part == null) {
        parts.add([place]);
      } else {
        part.add(place);
      }
    }
    return parts;
  }

  bool _clippedAlike(List<int> body) => body.every(
    (place) => _clips.clipsAlike(
      _frame.drawn[body.first].shape.renderObject,
      _frame.drawn[place].shape.renderObject,
    ),
  );

  static bool _castAlike(ShapeGeometry a, ShapeGeometry b) =>
      listEquals(a.shadows, b.shadows) && _showAlike(a, b);

  static bool _showAlike(ShapeGeometry a, ShapeGeometry b) =>
      a.appearance.visibility == b.appearance.visibility;

  /// Grows [bounds] to include the shadows of the drawn shapes.
  Rect expand(Rect bounds) {
    if (!_hasShadows) return bounds;
    final field = _field();
    return _bodies(field, field == null ? _joins() : const []).fold(
      bounds,
      (bounds, body) => bounds.expandToInclude(body.shadowBounds),
    );
  }

  /// Draws the drawn shapes' exterior shadows into [canvas] at [offset],
  /// kept outside every drawn shape's silhouette, or whole with [under].
  void draw(
    Canvas canvas,
    Offset offset, {
    required bool under,
    required Offset translation,
    required Rect bounds,
    required double devicePixelRatio,
  }) {
    if (!_hasShadows) return;
    final field = _field();
    final joins = field == null ? _joins() : const <GlassJoin>[];
    final bodies = _bodies(field, joins);
    final drawn = _frame.drawn.singleOrNull;
    final lone =
        bodies.length == 1 &&
        (field != null ||
            drawn != null &&
                identical(drawn.committed.source, drawn.shape.renderObject));
    canvas
      ..save()
      ..translate(offset.dx, offset.dy);
    switch (GlassShadowCut.of(
      lone: lone,
      shadows: lone ? bodies.single.shadows : const [],
      fading: fading,
      under: under,
    )) {
      case GlassShadowCut.outer:
        _cast(canvas, translation, bodies, outer: true);
      case GlassShadowCut.none:
        _cast(canvas, translation, bodies, outer: false);
      case GlassShadowCut.fraction:
        _castCutOffscreen(
          canvas,
          translation,
          bodies,
          field,
          joins,
          bounds,
          devicePixelRatio,
        );
      case GlassShadowCut.clip:
        final silhouettes = field != null
            ? _edgeSilhouette(field)
            : _shapeSilhouettes(joins);
        for (final (:bounds, :group) in _shadowGroups(bodies)) {
          canvas.save();
          _clipOutsideSilhouettes(canvas, bounds, silhouettes);
          _cast(canvas, translation, group, outer: false);
          canvas.restore();
        }
    }
    canvas.restore();
  }

  void _cast(
    Canvas canvas,
    Offset translation,
    Iterable<_Body> bodies, {
    required bool outer,
  }) {
    for (final body in bodies) {
      _clips.paintWithIndividualClips(
        canvas,
        body.drawn.shape.renderObject,
        translation,
        () => body.cast(canvas, outer: outer),
      );
    }
  }

  // A clip cuts a silhouette whole, but a fading glass lets as much of the
  // shadow under it show as it has yet to fade in. Only an offscreen layer
  // cuts by a fraction; fades are brief, so only they pay for one.
  void _castCutOffscreen(
    Canvas canvas,
    Offset translation,
    List<_Body> bodies,
    LiquidGlassField? field,
    List<GlassJoin> joins,
    Rect bounds,
    double devicePixelRatio,
  ) {
    // Bounds only: growing them to pixel buckets changes no pixel, and an
    // animated shape does not get a render target of a new size each frame.
    canvas.saveLayer(
      ViewPixels(devicePixelRatio).bucket(bounds),
      Paint(),
    );
    _cast(canvas, translation, bodies, outer: false);
    if (field != null) {
      LiquidGlassSilhouette.path(
        field.edge,
      ).cutOut(canvas, bodies.single.visibility);
    } else {
      final silhouettes = GlassBodies(
        _frame.drawn,
        joins: joins,
        grown: -CastSilhouette.edgeOverlap,
      );
      for (final body in _apart(joins)) {
        if (body.length == 1) {
          _cutOutShape(canvas, _frame.drawn[body.single]);
          continue;
        }
        for (final part in _partsOf(body, _showAlike)) {
          silhouettes.fill(
            canvas,
            part,
            CastSilhouette.cutOutPaint(
              _frame.drawn[part.first].shape.appearance.visibility,
            ),
          );
        }
      }
    }
    canvas.restore();
  }

  void _cutOutShape(Canvas canvas, FrameShape drawn) {
    final shape = drawn.shape;
    canvas.save();
    if (drawn.cut case final cut?) canvas.clipRRect(cut);
    canvas.transform(drawn.toLayer.storage);
    LiquidGlassSilhouette.shape(
      shape.shape,
      Offset.zero & shape.renderObject.paintSize,
    ).cutOut(canvas, shape.appearance.visibility);
    canvas.restore();
  }

  List<({Rect bounds, List<_Body> group})> _shadowGroups(List<_Body> bodies) {
    final groups = <({Rect bounds, List<_Body> group})>[];
    for (final body in bodies) {
      var bounds = body.shadowBounds;
      final group = [body];
      for (var i = groups.length - 1; i >= 0; i--) {
        final (bounds: other, group: otherGroup) = groups[i];
        if (!meets(other, bounds)) continue;
        bounds = bounds.expandToInclude(other);
        group.addAll(otherGroup);
        groups.removeAt(i);
        i = groups.length;
      }
      groups.add((bounds: bounds, group: group));
    }
    return groups;
  }

  // The last draw's silhouettes, matched to shapes by position: an entry is
  // reused while its shape, size and transform stay the same, and only
  // re-mapped when just the transform changed. A size within a hair of the
  // last counts as the same: a moving shape's size, taken as the difference
  // of its moved edges, changes in its last bits from frame to frame. Those of
  // the joins follow the shapes'.
  List<_Silhouette> _silhouettes = const [];

  static const double _sameSize = 1e-6;

  /// Forgets the silhouettes and the joins of the last draw: a hot reload
  /// changes what a [LiquidPathShape] draws, and not the shape.
  void debugForget() {
    _silhouettes = const [];
    _foundJoins.clear();
  }

  List<_Silhouette> _edgeSilhouette(LiquidGlassField field) {
    if (_silhouettes.singleOrNull case final _EdgeSilhouette old
        when identical(old.edge, field.edge)) {
      return _silhouettes;
    }
    return _silhouettes = [_EdgeSilhouette(field.edge, cut: field.edge)];
  }

  // Those of the drawn shapes, then those of [joins].
  List<_Silhouette> _shapeSilhouettes(List<GlassJoin> joins) {
    final previous = _silhouettes;
    final next = <_Silhouette>[];
    for (final drawn in _frame.drawn) {
      final shape = drawn.shape;
      final transform = drawn.toLayer;
      final size = shape.renderObject.paintSize;
      if (drawn.isCut) {
        next.add(_CutSilhouette(drawn));
        continue;
      }
      final old = next.length < previous.length ? previous[next.length] : null;
      final sameOutline =
          old is _ShapeSilhouette &&
          old.shape == shape.shape &&
          (old.size.width - size.width).abs() < _sameSize &&
          (old.size.height - size.height).abs() < _sameSize;
      if (sameOutline && MatrixUtils.matrixEquals(old.transform, transform)) {
        next.add(old);
        continue;
      }
      next.add(
        _ShapeSilhouette(
          shape.shape,
          sameOutline ? old.size : size,
          transform,
          cut: sameOutline ? old.cut : null,
        ),
      );
    }
    for (final join in joins) {
      final edge = join.field.edge;
      final old = next.length < previous.length ? previous[next.length] : null;
      next.add(
        old is _EdgeSilhouette && identical(old.edge, edge)
            ? old
            : _EdgeSilhouette(
                edge,
                cut: join.outlineOf(
                  join.looks,
                  grown: -CastSilhouette.edgeOverlap,
                ),
              ),
      );
    }
    return _silhouettes = next;
  }

  /// Clips [canvas] to [bounds] less each of [all] whose bounds meet it,
  /// without a path operation where it can.
  void _clipOutsideSilhouettes(
    Canvas canvas,
    Rect bounds,
    List<_Silhouette> all,
  ) {
    final silhouettes = [
      for (final silhouette in all)
        if (meets(silhouette.bounds, bounds)) silhouette,
    ];
    var apart = silhouettes.every((silhouette) => silhouette.cutsUnderEvenOdd);
    for (var i = 0; i < silhouettes.length && apart; i++) {
      for (var j = i + 1; j < silhouettes.length; j++) {
        if (meets(silhouettes[i].bounds, silhouettes[j].bounds)) {
          apart = false;
          break;
        }
      }
    }
    if (apart) {
      final path = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(bounds);
      for (final silhouette in silhouettes) {
        path.addPath(silhouette.cut, Offset.zero, matrix4: silhouette._toLayer);
      }
      canvas.clipPath(path);
      return;
    }
    for (final silhouette in silhouettes) {
      canvas.clipPath(silhouette.outside(bounds));
    }
  }

  /// Empties the layer the shadows are recorded into and returns it, or
  /// clears it and returns null when no committed shape casts a shadow.
  ContainerLayer? begin() {
    if (!_hasShadows) {
      clear();
      return null;
    }
    final slot = (_slot.layer ??= ContainerLayer())..removeAllChildren();
    _picture.layer = null;
    return slot;
  }

  /// Records into [slot], which [begin] returned, what [draw] draws at
  /// [offset], in [bounds] shifted by it.
  void record(
    ContainerLayer slot,
    Offset offset, {
    required bool under,
    required Offset translation,
    required Rect bounds,
    required double devicePixelRatio,
  }) {
    if (!kReleaseMode) GlassWork.pictures++;
    final recorder = ui.PictureRecorder();
    draw(
      Canvas(recorder),
      offset,
      under: under,
      translation: translation,
      bounds: bounds,
      devicePixelRatio: devicePixelRatio,
    );
    final picture = PictureLayer(bounds.shift(offset))
      ..picture = recorder.endRecording();
    if (!_lent) slot.append(picture);
    _picture.layer = picture;
  }

  /// Leaves the picture out of the layer [begin] hands out while another draws
  /// it ([lent]). Whether this put one back.
  bool lend({required bool lent}) {
    if (lent == _lent) return false;
    _lent = lent;
    final picture = _picture.layer;
    if (picture == null) return false;
    if (lent) {
      picture.remove();
    } else {
      _slot.layer!.append(picture);
    }
    return !lent;
  }

  bool _lent = false;

  /// Drops the recorded layer.
  void clear() {
    _slot.layer = null;
    _picture.layer = null;
    _foundJoins.clear();
  }

  /// Drops the recorded layer and the silhouettes it kept.
  void dispose() {
    _silhouettes = const [];
    clear();
  }
}

sealed class _Body {
  _Body(this.drawn);

  // The shape whose shadows the body casts, in the clips around it and as far
  // as it shows.
  final FrameShape drawn;

  List<BoxShadow> get shadows => drawn.shape.shadows;

  double get visibility => drawn.shape.appearance.visibility;

  Rect get shadowBounds;

  void cast(Canvas canvas, {required bool outer});
}

final class _ShapeBody extends _Body {
  _ShapeBody(super.drawn);

  late final _silhouette = LiquidGlassSilhouette.shape(
    drawn.shape.shape,
    Offset.zero & drawn.shape.renderObject.paintSize,
  );

  @override
  Rect get shadowBounds => MatrixUtils.transformRect(
    drawn.toLayer,
    glassShadowBounds(_silhouette.filled, shadows, visibility),
  );

  @override
  void cast(Canvas canvas, {required bool outer}) {
    canvas
      ..save()
      ..transform(drawn.toLayer.storage);
    _silhouette.cast(canvas, shadows, visibility, outer: outer);
    canvas.restore();
  }
}

final class _EdgeBody extends _Body {
  _EdgeBody(super.drawn, Path edge)
    : _silhouette = LiquidGlassSilhouette.path(edge);

  final LiquidGlassSilhouette _silhouette;

  @override
  Rect get shadowBounds =>
      glassShadowBounds(_silhouette.filled, shadows, visibility);

  @override
  void cast(Canvas canvas, {required bool outer}) =>
      _silhouette.cast(canvas, shadows, visibility, outer: outer);
}

// What the shapes at [_places] draw of the body they form with others, casting
// the shadow of the largest of them as laid out: one that pulses changes the
// shadow of no other.
final class _FusedBody extends _Body {
  _FusedBody(this._shapes, this._places, this._joins)
    : super(
        _places
            .map((place) => _shapes[place])
            .reduce((a, b) => _areaOf(b) > _areaOf(a) * _larger ? b : a),
      );

  // How much larger a shape has to be than one before it.
  static const double _larger = 1 + 1e-6;

  static double _areaOf(FrameShape drawn) {
    final Size(:width, :height) = drawn.restingSize;
    return width * height * drawn.restingBasis.determinant.abs();
  }

  final List<FrameShape> _shapes;
  final List<int> _places;
  final List<GlassJoin> _joins;

  @override
  late final List<BoxShadow> shadows = [
    for (final shadow in super.shadows)
      shadow.copyWith(
        offset:
            drawn.restingBasis.axisX * shadow.offset.dx +
            drawn.restingBasis.axisY * shadow.offset.dy,
        blurRadius: shadow.blurRadius * drawn.restingScale,
        spreadRadius: shadow.spreadRadius * drawn.restingScale,
      ),
  ];

  GlassBodies _grown(double by) =>
      GlassBodies.casting(_shapes, joins: _joins, grown: by);

  @override
  Rect get shadowBounds =>
      glassShadowBounds(_grown(0).boundsOf(_places), shadows, visibility);

  @override
  void cast(Canvas canvas, {required bool outer}) {
    final silhouettes = <double, LiquidGlassSilhouette>{};
    for (final shadow in shadows) {
      final grown = shadow.spreadRadius;
      silhouettes
          .putIfAbsent(
            grown,
            () => LiquidGlassSilhouette.path(_grown(grown).outlineOf(_places)),
          )
          .cast(canvas, [shadow], visibility, outer: outer);
    }
  }
}

sealed class _Silhouette {
  _Silhouette(this.cut, {required this.cutsUnderEvenOdd, required this.bounds});

  final Path cut;
  final bool cutsUnderEvenOdd;
  final Rect bounds;

  Float64List? get _toLayer;

  Rect? _outsideOf;
  Path? _outside;

  Path outside(Rect bounds) {
    if (bounds != _outsideOf || _outside == null) {
      _outsideOf = bounds;
      _outside = pathOutside(
        cut,
        bounds,
        cutsUnderEvenOdd: cutsUnderEvenOdd,
        transform: _toLayer,
      );
    }
    return _outside!;
  }
}

final class _ShapeSilhouette extends _Silhouette {
  _ShapeSilhouette(
    LiquidShape shape,
    Size size,
    Matrix4 transform, {
    Path? cut,
  }) : this._(
         LiquidGlassSilhouette.shape(shape, Offset.zero & size),
         shape,
         size,
         transform,
         cut,
       );

  _ShapeSilhouette._(
    LiquidGlassSilhouette silhouette,
    this.shape,
    this.size,
    this.transform,
    Path? cut,
  ) : super(
        cut ?? silhouette.cut,
        cutsUnderEvenOdd: silhouette.cutsUnderEvenOdd,
        bounds: MatrixUtils.transformRect(transform, silhouette.cutRect),
      );

  final LiquidShape shape;
  final Size size;
  final Matrix4 transform;

  @override
  Float64List get _toLayer => transform.storage;
}

/// The silhouette of a shape as far as its own clips leave it.
final class _CutSilhouette extends _Silhouette {
  _CutSilhouette(FrameShape drawn)
    : this._(
        drawn.cutTo(
          LiquidGlassSilhouette.shape(
            drawn.shape.shape,
            Offset.zero & drawn.shape.renderObject.paintSize,
          ).cut.transform(drawn.toLayer.storage),
        ),
      );

  _CutSilhouette._(super.cut)
    : super(cutsUnderEvenOdd: true, bounds: cut.getBounds());

  @override
  Float64List? get _toLayer => null;
}

/// The silhouette of glass whose edge in the layer is [edge].
final class _EdgeSilhouette extends _Silhouette {
  _EdgeSilhouette(this.edge, {required Path cut})
    : super(
        cut,
        cutsUnderEvenOdd: cut.fillType == PathFillType.evenOdd,
        bounds: cut.getBounds(),
      );

  final Path edge;

  @override
  Float64List? get _toLayer => null;
}
