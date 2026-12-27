import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/painting.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/painting/view_pixels.dart';
import 'package:liquid_glass_renderer/src/rendering/appearance.dart';
import 'package:liquid_glass_renderer/src/rendering/backdrop_rig.dart';
import 'package:liquid_glass_renderer/src/rendering/drawn_values.dart';
import 'package:liquid_glass_renderer/src/rendering/fake_glass_color.dart';
import 'package:liquid_glass_renderer/src/rendering/fake_glass_field_image.dart';
import 'package:liquid_glass_renderer/src/rendering/frame_shapes.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_frames.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_glow.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_joins.dart';
import 'package:liquid_glass_renderer/src/rendering/liquid_glass_render_object.dart';
import 'package:liquid_glass_renderer/src/rendering/paint_fake_glass_surface.dart';
import 'package:liquid_glass_renderer/src/rendering/recording_shaders.dart';
import 'package:liquid_glass_renderer/src/rendering/render_liquid_glass_geometry.dart';
import 'package:liquid_glass_renderer/src/rendering/shaders.dart';
import 'package:liquid_glass_renderer/src/rendering/transform_tracking_render_object_mixin.dart';

/// The fake glass layer: paints a clipped backdrop blur plus the surface
/// shader for the shared shape geometry, or for the one body its field
/// describes. Where the frame's composer is installed and can, the shared
/// blur is drawn over a copy of what lies under the glass instead of reading
/// the backdrop (see [BackdropRig]). NEAR: over a copy, a blur that Impeller
/// downsamples takes other taps than over the whole backdrop, at most 20
/// channel levels apart in the host test of white text under 6 px of frost
/// and 24 at the edges of buttons over photos on the Pixel 6a; at 2 px the
/// two do not differ.
class RenderConsolidatedFakeGlassLayer extends LiquidGlassRenderObject
    with TransformTrackingRenderObjectMixin {
  /// Creates a fake glass layer that draws the shapes [link] gathers.
  RenderConsolidatedFakeGlassLayer({
    required super.devicePixelRatio,
    required super.link,
    required super.settings,
    required super.defaultAppearance,
    super.defaultShadows,
  });

  @override
  ImageFilter? get filterOverPaint => blurFilter;

  /// The surface shader its first shape drew with.
  @visibleForTesting
  FragmentShader? get debugSurfaceShader => _surfaceShaders.debugFirst;

  late final _surfaceShaders = RecordingShaders(
    ShaderProgram.fakeGlassSurface,
    onLoaded: () {
      if (attached) markNeedsPaint();
    },
  );
  late final _fieldShaders = RecordingShaders(
    ShaderProgram.fakeGlassFieldSurface,
    onLoaded: () {
      if (attached &&
          (field != null || frameShapes.drawsPaths || joins.isNotEmpty)) {
        markNeedsPaint();
      }
    },
  );
  final _fieldImage = FakeGlassFieldImage();

  /// The node images of the path shapes it draws.
  final Map<LiquidGlassShapeRenderObject, FakeGlassFieldImage> _pathImages = {};

  /// How many node images of path shapes it holds.
  @visibleForTesting
  int get debugPathImages => _pathImages.length;

  final _joins = GlassJoins();

  @override
  List<GlassJoin> get joins => _joins.all;

  /// The [joins] the last frame drew, for tests.
  @visibleForTesting
  List<GlassJoin> get debugJoins => joins;

  /// The node images of [joins], in their order.
  final List<FakeGlassJoinImages> _joinImages = [];

  /// Capture shared by this layer's own backdrop reads. Without it, a
  /// separately served shape would sample the shared filter's output in
  /// overlapping pixels and compound both transfers; sharing one capture
  /// also collapses their backdrop readbacks into one.
  final _backdropKey = BackdropKey();

  /// The read under the shared union clip.
  late final _sharedRig = _rig();

  FakeBackdropRig _rig() => FakeBackdropRig(key: _backdropKey);

  final _retainedFrameSlot = LayerHandle<ContainerLayer>();

  /// Backdrop reads of their own for bodies the shared union clip cannot
  /// serve: bodies that are fading (0 < visibility < 1) or whose appearance
  /// needs a different backdrop transfer than the layer's. They sit between
  /// the shared opaque-shape filter and the surfaces so a fading shape keeps
  /// its own clipped backdrop filter.
  final Map<LiquidGlassShapeRenderObject, FakeBackdropRig> _separateRigs = {};
  LiquidGlassFilterEffect? _cachedFilter;
  double? _cachedFilterSigma;
  FakeGlassTransfer? _cachedFilterTransfer;

  // The color model of the shared filter: the layer's own as its smallest
  // visible shape wears it, so the shapes of that size share the filter.
  late WornColorModel _sharedModel;
  FakeGlassTransfer? _sharedTransfer;

  Path? _cachedClipPath;
  Rect? _cachedClipBounds;
  List<_BackdropClass> _cachedClipClasses = const [];
  List<_SeparateBody> _cachedSeparateBodies = const [];
  double _cachedOutset = 0;

  @override
  @protected
  bool get readsInSlot => _sharedFilterMayReadCopy;

  bool get _sharedFilterMayReadCopy =>
      plannerReadsCopies &&
      !_cachedClipClasses.contains(_BackdropClass.separate);

  bool _sharesLayerBackdrop(WornAppearance appearance) =>
      fakeGlassTransfer(_look, appearance.colorModel) == _sharedTransfer;

  /// The backdrop filter layer it last drew through.
  @visibleForTesting
  BackdropFilterLayer? get debugBackdropFilterLayer => _sharedRig.filterLayer;

  /// The retained per-shape clipped backdrop filters.
  @visibleForTesting
  Iterable<BackdropFilterLayer> get debugSeparateBackdropLayers =>
      _separateRigs.values.map((rig) => rig.filterLayer).nonNulls;

  /// The frost of the shared filter it last painted, if that filter frosts.
  @visibleForTesting
  LiquidGlassFrostFilterEffect? get debugSharedFrost =>
      _sharedRig.painted?.filter.frost;

  /// The frosts of the per-shape filters it last painted, one per filter.
  @visibleForTesting
  Iterable<LiquidGlassFrostFilterEffect?> get debugSeparateFrosts => [
    for (final rig in _separateRigs.values)
      if (rig.painted case final painted?) painted.filter.frost,
  ];

  /// The bounds of the clip it last drew its backdrop in.
  @visibleForTesting
  Rect? get debugClipBounds => _cachedClipBounds;

  /// The clip path it last drew its backdrop in.
  @visibleForTesting
  Path? get debugClipPath => _cachedClipPath;

  // The fake effect paints its shapes straight from their geometry, so a
  // fully hidden frame retains nothing that must stay compositor-only.
  @override
  bool get encodesGeometry => false;

  @override
  double get materialOutset => frameShapes.drawn.fold(
    0,
    (most, drawn) => math.max(
      most,
      fakeGlassSurfaceOutset(_look, drawn.shape.appearance.colorModel),
    ),
  );

  late FakeGlassLook _look = FakeGlassLook.of(settings);

  LiquidGlassFilterEffect? _sharedBackdropFilter(double shortSide) {
    // Keyed on the blur sigma the short side turns into, not on the short
    // side: an animated scale changes it every frame, but the filter only
    // when the sigma does, and a new filter object is a new backdrop saveLayer
    // paint.
    final sigma = _look.blurBy.blurSigmaAt(
      _sharedModel,
      devicePixelRatio,
      shapeShortSide: shortSide,
    );
    if (_cachedFilterSigma == sigma &&
        _cachedFilterTransfer == _sharedTransfer) {
      return _cachedFilter;
    }
    // Every shape the shared clip covers is fully visible, so the shared
    // transfer always applies at full strength.
    final filter = fakeGlassBackdropFilter(
      _look,
      WornAppearance(
        tint: defaultAppearance.tint,
        visibility: 1,
        colorModel: _sharedModel,
      ),
      devicePixelRatio: devicePixelRatio,
      shapeShortSide: shortSide,
    );
    _cachedFilter = filter;
    _cachedFilterSigma = sigma;
    _cachedFilterTransfer = _sharedTransfer;
    return filter;
  }

  @override
  bool drawsAlike(GlassOptics a, GlassOptics b) =>
      FakeGlassLook.of(a) == FakeGlassLook.of(b);

  @override
  void onSettingsChanged(GlassOptics old) {
    _look = FakeGlassLook.of(settings);
  }

  @override
  void onFieldChanged() => _clearClipCache();

  @override
  void paintFrame(
    PaintingContext context,
    Offset offset,
    Rect? geometryBounds,
  ) {
    context.pushLayer(
      _retainedFrameSlot.layer ??= ContainerLayer(),
      _paintFrame,
      offset,
    );
  }

  void _paintFrame(PaintingContext context, Offset offset) {
    if (frameShapes.geometries.isEmpty) {
      effectPaintBounds = Offset.zero & size;
      _clearClipCache();
      clearFrameInputs();
      _releaseLayers();
      return;
    }

    final shortSide = frameShapes.wornShortSide;
    _sharedModel = defaultAppearance.colorModel.wornAt(shortSide);
    _sharedTransfer = fakeGlassTransfer(_look, _sharedModel);
    final classes = [
      for (final body in _bodies) _backdropClass(body.shape.appearance),
    ];
    final outset = materialOutset;
    if (!encodedInputsMatch ||
        !listEquals(_cachedClipClasses, classes) ||
        _cachedOutset != outset) {
      if (field == null) {
        _joins.update(frameShapes.drawn, outset: outset);
      } else {
        _joins.clear();
      }
      _cachedClipPath = _outlineOf([
        for (final (i, backdrop) in classes.indexed)
          if (backdrop == .shared) i,
      ]);
      _cachedClipBounds = _boundsOf(
        List.generate(frameShapes.drawn.length, (i) => i),
      );
      _cachedSeparateBodies = [
        for (final body in _bodiesOf([
          for (final (i, backdrop) in classes.indexed)
            if (backdrop == .separate) i,
        ], ofOneLook: true))
          (
            first: body.first,
            outline: _outlineOf(body),
            bounds: field?.edge.getBounds() ?? _boundsOf(body)!,
          ),
      ];
      _cachedClipClasses = classes;
      _cachedOutset = outset;
      rememberFrameInputs();
    }
    final bounds = _cachedClipBounds;
    if (bounds == null) {
      effectPaintBounds = Offset.zero & size;
      _releaseLayers();
      return;
    }
    final clipPath = _cachedClipPath!;

    effectPaintBounds = expandEffectBounds(bounds);
    paintRetainedEffect(context, offset, (effectContext, effectOffset) {
      if (recordGlassShadows(effectOffset) case final shadows?) {
        effectContext.addLayer(shadows);
      }

      final sharedFilter = _cachedClipClasses.contains(_BackdropClass.shared)
          ? _sharedBackdropFilter(shortSide)
          : null;
      if (sharedFilter != null) {
        _sharedRig.paint(
          effectContext,
          effectOffset,
          effect: sharedFilter,
          bounds: bounds,
          outline: clipPath,
          slotFor: _sharedFilterMayReadCopy ? layer : null,
        );
      } else {
        _sharedRig.clear();
      }
      _paintSeparateBackdrops(effectContext, effectOffset, shortSide);
      _paintSurfaces(effectContext.canvas, effectOffset);
    });
  }

  // The outline of the shapes at [places] in the frame, with what they form
  // where they join.
  Path _outlineOf(List<int> places) {
    if (places.isEmpty) return Path();
    if (field case final field?) return field.edge;
    var outline = Path();
    final combined = <Path>[];
    for (final body in _bodiesOf(places)) {
      final joins = [
        for (final join in this.joins)
          if (join.members.any(body.contains)) join,
      ];
      final ownPath = body.any((place) {
        final drawn = frameShapes.drawn[place];
        return drawn.body != null || drawn.isCut;
      });
      if (joins.isEmpty && ownPath) {
        combined.add(_shapeOutline(body.single));
        continue;
      }
      // Where others draw a part of a join, no shape reaches into it.
      if (ownPath || joins.any((join) => !_drawsAllOf(join, body))) {
        combined.add(_pieced(body, joins));
        continue;
      }
      for (final place in body) {
        outline.addPath(_shapeOutline(place), Offset.zero);
      }
      for (final join in joins) {
        outline.addPath(join.field.edge, Offset.zero);
      }
    }
    // A path's own fill says what it holds, and may leave holes.
    for (final path in combined) {
      outline = Path.combine(PathOperation.union, outline, path);
    }
    return outline;
  }

  Path _shapeOutline(int place) {
    final drawn = frameShapes.drawn[place];
    if (drawn.body case final body?) {
      return drawn.cutTo(body.path.transform(drawn.toLayer.storage));
    }
    return drawn.cutTo(
      drawn.shape.shape
          .getOuterPath(Offset.zero & drawn.shape.renderObject.paintSize)
          .transform(_unmirrored(drawn).storage),
    );
  }

  bool _drawsAllOf(GlassJoin join, List<int> body) =>
      join.looks.every((look) => body.contains(look.members.first));

  // What the shapes of [body] draw of [join].
  Path _joinOutline(GlassJoin join, List<int> body) {
    if (_drawsAllOf(join, body)) return join.field.edge;
    final outline = Path();
    for (final look in join.looks) {
      if (body.contains(look.members.first)) {
        outline.addPath(look.cell, Offset.zero);
      }
    }
    return outline;
  }

  // The outline of the shapes of [body] and of [joins], theirs, in pieces that
  // share no ground: each join's inside its rect, and the shapes' outside it.
  // Around its rect a join runs within a hair of its shapes, and what
  // Path.combine makes of two such outlines can be anything.
  Path _pieced(List<int> body, List<GlassJoin> joins) {
    final outline = Path()..fillType = PathFillType.evenOdd;
    for (final place in body) {
      var piece = _shapeOutline(place);
      for (final join in joins) {
        if (!join.members.contains(place)) continue;
        piece = Path.combine(
          PathOperation.difference,
          piece,
          Path()..addRect(join.rect),
        );
      }
      outline.addPath(piece, Offset.zero);
    }
    for (final join in joins) {
      outline.addPath(
        Path.combine(
          PathOperation.intersect,
          _joinOutline(join, body),
          Path()..addRect(join.rect),
        ),
        Offset.zero,
      );
    }
    return outline;
  }

  // What the shapes at [places] in the frame cover, with their joins.
  Rect? _boundsOf(List<int> places) {
    Rect? bounds;
    void include(Rect rect) => bounds = bounds?.expandToInclude(rect) ?? rect;
    for (final place in places) {
      final drawn = frameShapes.drawn[place];
      include(
        MatrixUtils.transformRect(
          drawn.toLayer,
          drawn.shape.renderObject.drawnBounds,
        ),
      );
    }
    for (final join in joins) {
      if (join.members.any(places.contains)) {
        include(join.field.edge.getBounds());
      }
    }
    return bounds;
  }

  // [places] apart by the bodies they form; [ofOneLook], shapes that join are
  // one where they wear one look, and so show their backdrop through one
  // filter.
  List<List<int>> _bodiesOf(List<int> places, {bool ofOneLook = false}) {
    final bodies = [
      for (final place in places) [place],
    ];
    void unite(List<int> members) {
      final meeting = [
        for (final body in bodies)
          if (body.any(members.contains)) body,
      ];
      if (meeting.length < 2) return;
      bodies
        ..removeWhere(meeting.contains)
        ..add([for (final body in meeting) ...body]..sort());
    }

    for (final GlassJoin(:members, :looks) in joins) {
      if (ofOneLook) {
        for (final look in looks) {
          unite(look.members);
        }
      } else {
        unite(members);
      }
    }
    return bodies;
  }

  // [drawn]'s transform into the layer without a mirroring, which every
  // shape takes across into itself: outlines that wind against each other
  // cut a hole in their union where they overlap.
  static Matrix4 _unmirrored(FrameShape drawn) {
    if (drawn.basis.determinant > 0) return drawn.toLayer;
    final width = drawn.shape.renderObject.paintSize.width;
    return drawn.toLayer.clone()
      ..translateByDouble(width, 0, 0, 1)
      ..scaleByDouble(-1, 1, 1, 1);
  }

  void _paintSurfaces(Canvas canvas, Offset offset) {
    if (field case final field?) {
      _paintFieldBody(canvas, offset, field);
      return;
    }
    _surfaceShaders.begin();
    _fieldShaders.begin();
    _pathImages.removeWhere((renderObject, image) {
      final drawn = frameShapes.drawn.any(
        (drawn) =>
            drawn.body != null &&
            identical(drawn.shape.renderObject, renderObject),
      );
      if (!drawn) image.dispose();
      return !drawn;
    });
    canvas
      ..save()
      ..translate(offset.dx, offset.dy);
    final toDevice = Matrix4.fromFloat64List(canvas.getTransform());
    // To the nearest pixels: two joins may end closer to each other than one,
    // and none may be drawn by both.
    final quads = [
      for (final join in joins)
        toNearestDevicePixels(join.rect, toDevice) ?? join.rect,
    ];
    canvas.restore();
    for (final (place, drawn) in frameShapes.drawn.indexed) {
      final shape = drawn.shape;
      final leftOut = _leftOut(place, drawn, quads);
      canvas
        ..save()
        ..translate(offset.dx, offset.dy);
      if (drawn.cut case final cut?) canvas.clipRRect(cut);
      canvas.transform(drawn.toLayer.storage);
      if (drawn.field case final field?) {
        paintFakeGlassFieldBody(
          canvas,
          shaders: _fieldShaders,
          nodes: _pathImages
              .putIfAbsent(shape.renderObject, FakeGlassFieldImage.new)
              .of(field),
          field: field,
          look: _look,
          appearance: shape.appearance,
          devicePixelRatio: devicePixelRatio,
          leftOut: leftOut,
        );
      } else {
        paintFakeGlassSurfaceWithLight(
          canvas,
          shaders: _surfaceShaders,
          size: shape.renderObject.paintSize,
          shape: shape.shape,
          look: _look,
          appearance: shape.appearance,
          devicePixelRatio: devicePixelRatio,
          leftOut: leftOut,
        );
      }
      canvas.restore();
    }
    _paintJoins(canvas, offset, quads);
    // Over the bodies: a glow lights the glass as it is drawn, tint included.
    paintShapeGlows(canvas, frameShapes.drawn, offset);
  }

  // What the joins [quads] hold draw of the shape at [place] in the frame, in
  // its own coordinates.
  LeftOut _leftOut(int place, FrameShape drawn, List<Rect> quads) {
    Matrix4? toShape;
    return [
      for (final (i, join) in joins.indexed)
        if (join.members.contains(place))
          () {
            final toLocal = toShape ??= Matrix4.inverted(drawn.toLayer);
            final Rect(:topLeft, :topRight, :bottomRight, :bottomLeft) =
                quads[i];
            return [
              for (final corner in [topLeft, topRight, bottomRight, bottomLeft])
                MatrixUtils.transformPoint(toLocal, corner),
            ];
          }(),
    ];
  }

  void _paintJoins(Canvas canvas, Offset offset, List<Rect> quads) {
    while (_joinImages.length > joins.length) {
      _joinImages.removeLast().dispose();
    }
    if (joins.isEmpty) return;
    canvas
      ..save()
      ..translate(offset.dx, offset.dy);
    for (final (i, join) in joins.indexed) {
      if (i == _joinImages.length) _joinImages.add(FakeGlassJoinImages());
      final appearances = [
        for (final look in join.looks)
          frameShapes.drawn[look.members.first].shape.appearance,
      ];
      final images = _joinImages[i].of(join, [
        for (final appearance in appearances)
          fakeGlassSurfaceTint(_look, appearance).a,
      ]);
      final cuts = [
        for (final member in join.members) ?frameShapes.drawn[member].cut,
      ];
      if (cuts.isNotEmpty) canvas.save();
      cuts.forEach(canvas.clipRRect);
      paintFakeGlassJoin(
        canvas,
        shaders: _fieldShaders,
        field: join.field,
        quad: quads[i],
        looks: [
          for (final (at, appearance) in appearances.indexed)
            (
              appearance: appearance,
              face: images[at].face,
              edges: images[at].edges,
            ),
        ],
        look: _look,
        devicePixelRatio: devicePixelRatio,
      );
      if (cuts.isNotEmpty) canvas.restore();
    }
    canvas.restore();
  }

  Iterable<FrameShape> get _bodies =>
      field == null ? frameShapes.drawn : frameShapes.drawn.take(1);

  void _paintFieldBody(Canvas canvas, Offset offset, LiquidGlassField field) {
    canvas
      ..save()
      ..translate(offset.dx, offset.dy);
    _fieldShaders.begin();
    paintFakeGlassFieldBody(
      canvas,
      shaders: _fieldShaders,
      nodes: _fieldImage.of(field),
      field: field,
      look: _look,
      appearance: _bodies.first.shape.appearance,
      devicePixelRatio: devicePixelRatio,
    );
    canvas.restore();
    paintShapeGlows(canvas, frameShapes.drawn, offset, body: field.edge);
  }

  /// Paints a clipped backdrop filter of its own for each separately served
  /// body.
  void _paintSeparateBackdrops(
    PaintingContext context,
    Offset offset,
    double shortSide,
  ) {
    final active = <LiquidGlassShapeRenderObject>{};
    for (final (:first, :outline, :bounds) in _cachedSeparateBodies) {
      final shape = frameShapes.drawn[first].shape;
      final filter = fakeGlassBackdropFilter(
        _look,
        shape.appearance,
        devicePixelRatio: devicePixelRatio,
        shapeShortSide: shortSide,
      );
      if (filter == null) continue;
      final renderObject = shape.renderObject;
      active.add(renderObject);
      _separateRigs
          .putIfAbsent(renderObject, _rig)
          .paint(
            context,
            offset,
            effect: filter,
            bounds: bounds,
            outline: outline,
          );
    }
    for (final renderObject in _separateRigs.keys.toList()) {
      if (active.contains(renderObject)) continue;
      _separateRigs.remove(renderObject)!.clear();
    }
  }

  _BackdropClass _backdropClass(WornAppearance appearance) =>
      appearance.visibility >= 1 && _sharesLayerBackdrop(appearance)
      ? .shared
      : .separate;

  void _clearClipCache() {
    _cachedClipPath = null;
    _cachedClipBounds = null;
    _cachedClipClasses = const [];
    _cachedSeparateBodies = const [];
  }

  @override
  void onTransformChanged() {
    // The clip, backdrop filter, and analytic surface are local to this layer
    // and therefore move with the retained ancestor tree without repainting.
  }

  @override
  void onPreparing() {
    runCompositorPoll();
  }

  @override
  void onReadingAlone() => _sharedRig.fillSlot(_sharedRig.clip);

  @override
  void onCompositorTranslationMissed() => _refreshRetainedFrame();

  // Paint is over for this frame: draws the retained slot again in place.
  void _refreshRetainedFrame() {
    final slot = _retainedFrameSlot.layer;
    assert(
      slot != null,
      'Every paint makes the retained slot and only dispose drops it, and a '
      'site is asked only after it painted.',
    );
    GlassFrames.trackedPainted(owner!);
    prepareFrameGeometry();
    slot!.removeAllChildren();
    final context = PaintingContext(
      slot,
      paintBounds.shift(retainedPaintOffset),
    );
    _paintFrame(context, retainedPaintOffset);
  }

  void _releaseLayers() {
    _sharedRig.clear();
    for (final rig in _separateRigs.values) {
      rig.clear();
    }
    _separateRigs.clear();
    releaseRetainedEffectLayer();
  }

  @override
  void dispose() {
    _retainedFrameSlot.layer = null;
    _releaseLayers();
    _surfaceShaders.dispose();
    _fieldShaders.dispose();
    _fieldImage.dispose();
    for (final image in _pathImages.values) {
      image.dispose();
    }
    _pathImages.clear();
    for (final images in _joinImages) {
      images.dispose();
    }
    _joinImages.clear();
    super.dispose();
  }
}

// Bodies the shared union clip does not serve that are drawn through one
// filter, the shape at [first] in the frame among them.
typedef _SeparateBody = ({int first, Path outline, Rect bounds});

enum _BackdropClass {
  /// Fading, or a backdrop transfer other than the layer's: a clipped
  /// backdrop pass of its own.
  separate,

  /// Fully visible and covered by the shared union clip.
  shared,
}

/// What the frame's composer reads of a [RenderConsolidatedFakeGlassLayer]
/// and does to it, to draw its shared filter from an image of a copy.
@internal
extension ComposedFakeGlassLayer on RenderConsolidatedFakeGlassLayer {
  /// The rig the shapes that share one filter read their backdrop through.
  FakeBackdropRig get sharedRig => _sharedRig;
}
