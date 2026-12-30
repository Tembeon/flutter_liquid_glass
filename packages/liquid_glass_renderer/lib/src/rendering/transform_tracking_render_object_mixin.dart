import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/src/painting/view_pixels.dart';
import 'package:liquid_glass_renderer/src/rendering/follower_transform.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_frames.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_site.dart';
import 'package:liquid_glass_renderer/src/rendering/painted_ink.dart';

@internal
mixin TransformTrackingRenderObjectMixin on RenderProxyBox {
  @override
  TransformTrackingLayer? get layer => super.layer as TransformTrackingLayer?;

  @override
  @nonVirtual
  bool get isRepaintBoundary => false;

  @override
  bool get alwaysNeedsCompositing => true;

  @mustCallSuper
  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    GlassFrames.track(owner, this);
  }

  @mustCallSuper
  @override
  void detach() {
    GlassFrames.untrack(owner!, this);
    super.detach();
  }

  /// What the view's planner hangs on this object to draw it from copies.
  PlannerAttachment? attachment;

  // Whether its layer was in the view's scene in the last frame, or painted
  // into it in this one: what holds it may paint after it and leave it out.
  bool _inScene = false;

  /// Notes, once a frame is planned, whether the frame's scene holds this
  /// object's layer.
  void noteScene() {
    final inScene = layer?.attached ?? false;
    if (_inScene && !inScene) onLeftScene();
    _inScene = inScene;
  }

  /// This object's layer left the scene of its view while the object stays
  /// attached, as under a page or past a list's edge.
  @protected
  @mustCallSuper
  void onLeftScene() => attachment?.leftScene();

  /// Whether the planner of the view this is attached to reads copies of
  /// what lies under glass ([GlassFrames.readsCopies]).
  @protected
  bool get plannerReadsCopies => attached && GlassFrames.readsCopies(owner!);

  @mustCallSuper
  @override
  void dispose() {
    attachment?.dispose();
    attachment = null;
    _filterOverPaint.layer = null;
    super.dispose();
  }

  /// This object's transform to the screen. While its layer composites, the
  /// transform the layer read for this frame, without another walk to the
  /// root: nothing moves a render object between paint and the scene.
  Matrix4 transformToScreen() =>
      layer?._composited?.clone() ?? transformToNow(this);

  /// A filter over all this object paints, its tracking layer included, so
  /// the planner finds what it draws under the filter; null for none.
  ///
  /// It is drawn only where this object [paintsUnderFilter].
  @protected
  ui.ImageFilter? get filterOverPaint => null;

  /// Whether what this object paints can lie in a filter's layer: by default
  /// where it reads copies of what lies under it ([plannerReadsCopies]), as
  /// glass that read its backdrop in there would read the filter's empty
  /// layer.
  @protected
  bool get paintsUnderFilter => plannerReadsCopies;

  final _filterOverPaint = LayerHandle<ImageFilterLayer>();

  @mustCallSuper
  @override
  void paint(PaintingContext context, ui.Offset offset) {
    final filter = filterOverPaint;
    if (filter == null || !paintsUnderFilter) {
      _filterOverPaint.layer = null;
      _paintTracked(context, offset);
      return;
    }
    final filtered = (_filterOverPaint.layer ??= ImageFilterLayer())
      ..imageFilter = filter;
    context.pushLayer(filtered, _paintTracked, offset);
  }

  void _paintTracked(PaintingContext context, ui.Offset offset) {
    _inScene = true;
    GlassFrames.trackedPainted(owner!);
    final tracking = (layer ??= TransformTrackingLayer())
      .._tracked = this
      .._paintOffset = offset;
    context.pushLayer(tracking, (context, offset) {}, offset);
    super.paint(context, offset);
  }

  /// What lies in the picture that ends where [cut] begins, the layer of
  /// this object or of the repaint boundary around it, or null where that is
  /// not to be told ([PaintedInkWalk]).
  PaintedInk? inkBefore(
    Layer cut,
    OwnPaint Function(RenderObject object) ownPaintOf,
  ) => PaintedInkWalk(this, cut, layerOf, ownPaintOf).find();

  /// The layer [object] paints in, which only render objects may ask.
  static Layer? layerOf(RenderObject object) => object.layer;

  /// The transform to the screen changed. Runs before paint when the view's
  /// glass polls, where a repaint lands in the same frame, and otherwise
  /// while the layer composites (see [GlassFrames.repaint]).
  void onTransformChanged();

  /// Whether [onTransformChanged] would repaint, so that it must run before
  /// paint for the repaint to land in the same frame.
  bool get repaintsOnMove => false;

  /// Whether, as things stand before paint, this glass would find after
  /// paint that what it retained no longer matches its shapes and could not
  /// take them in place, so that it would paint a frame late.
  ///
  /// The view's [GlassFrames] asks it before paint, at most once a pass,
  /// of a tracked object with a repaint boundary marked under it, and marks
  /// it on yes. It records nothing and may be asked more than once a frame.
  bool paintsLate() => false;

  /// The pass that last asked [paintsLate].
  int paintsLateAsked = 0;

  /// The pass whose [paintsLate] said yes.
  int paintsLateMarked = 0;

  /// Runs every frame, before the frame's plan, including frames where the
  /// tracked transform is unchanged: where the glass polls its retained motion.
  /// Repaints from here go through [GlassFrames.repaint].
  void onPreparing() {}

  /// Has the glass read its own backdrop, for a scene no plan covers
  /// ([FrameSite.readOwnBackdrop]).
  void onReadingAlone() {}

  /// The layer it reads its own backdrop in this frame, or null while it reads
  /// none ([FrameSite.reader]).
  Layer? get backdropReader;

  /// Whether this frame may run [onResting] in place of [onPreparing] when
  /// nothing changed around the object.
  bool get mayRest => true;

  /// Runs in place of [onPreparing] on a frame that changed nothing around the
  /// object: its layers, and so where its glass lies, are as they were.
  void onResting() => onPreparing();
}

@internal
class TransformTrackingLayer extends OffsetLayer implements FrameSite {
  // The render object whose transform the layer tracks.
  TransformTrackingRenderObjectMixin? _tracked;
  final _walked = _LastTransform();
  final _formed = _LastTransform();
  Matrix4? _lastComposited;
  bool _pollReportedMove = false;
  Matrix4? _composited;
  // Where the render object paints in the coordinates of this layer.
  Offset _paintOffset = Offset.zero;

  @override
  void updateSubtreeNeedsAddToScene() {
    planUnlessPlanned(this);
    super.updateSubtreeNeedsAddToScene();
  }

  /// The render object whose transform the layer tracks.
  TransformTrackingRenderObjectMixin? get tracked => _tracked;

  @override
  void prepare(ViewPixels view, {SiteWalk? walk}) {
    final tracked = _tracked;
    if (tracked == null || !tracked.attached) return;
    final last = _lastComposited;
    if (last != null && tracked.mayRest && (walk?.rests ?? false)) {
      assert(
        _near(transformToNow(tracked), last),
        'A tracked object moved with no layer around it changing.',
      );
      if (!kReleaseMode) GlassFrames.debugRests++;
      _composited = last;
      tracked.onResting();
    } else {
      final inView = isInView(this);
      final fromForm = inView
          ? walk?.screenTransform(_paintOffset)
          : (layerToScreenNow(this, view.devicePixelRatio)
              ..translateByDouble(_paintOffset.dx, _paintOffset.dy, 0, 1));
      assert(
        fromForm == null ||
            !inView ||
            transformToNowOrLast(tracked).last ||
            _near(transformToNow(tracked), fromForm),
        'The form says the tracked object lies elsewhere than its render '
        'objects do.',
      );
      final Matrix4 now;
      final bool moved;
      if (fromForm != null) {
        now = fromForm;
        moved = _formed.moveTo(now);
      } else {
        now = transformToNow(tracked);
        moved = _walked.moveTo(now);
      }
      _composited = now;
      _lastComposited = now;
      if (moved && !_pollReportedMove) tracked.onTransformChanged();
      tracked.onPreparing();
    }
    _pollReportedMove = false;
  }

  static bool _near(Matrix4 a, Matrix4 b) {
    final x = a.storage;
    final y = b.storage;
    for (var i = 0; i < 16; i++) {
      if ((x[i] - y[i]).abs() > 1e-3) return false;
    }
    return true;
  }

  /// Reads the tracked object's transform before paint and reports a
  /// change, so that a repaint it asks for lands in the same frame.
  void pollTransform() {
    final tracked = _tracked;
    if (!attached || tracked == null || !tracked.attached) return;
    final now = transformToNow(tracked);
    if (!_walked.moveTo(now)) return;
    _composited = now;
    tracked.onTransformChanged();
    _composited = null;
    _pollReportedMove = true;
  }

  @override
  void readOwnBackdrop() => _tracked?.onReadingAlone();

  @override
  void endFrame() => _composited = null;

  @override
  Layer? get reader => _tracked?.backdropReader;

  // It draws nothing: where it lies is all a planner reads of it.
  @override
  void addToScene(ui.SceneBuilder builder) {
    if (firstChild != null) super.addToScene(builder);
  }
}

final class _LastTransform {
  Matrix4? _last;

  bool moveTo(Matrix4 now) {
    final moved = !MatrixUtils.matrixEquals(now, _last);
    _last = now;
    return moved;
  }
}
