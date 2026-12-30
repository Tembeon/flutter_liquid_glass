import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_frames.dart';
import 'package:liquid_glass_renderer/src/rendering/liquid_glass_render_object.dart';
import 'package:liquid_glass_renderer/src/rendering/transform_tracking_render_object_mixin.dart';
import 'package:meta/meta.dart';

/// Glass painted straight from its shapes, with no geometry encoded: fake glass
/// and flat glass.
///
/// What it paints of the glass lies in a slot of its own, so that a shape that
/// moved between paint and the scene is painted again in place.
@internal
abstract class RenderPaintedGlassLayer extends LiquidGlassRenderObject
    with TransformTrackingRenderObjectMixin {
  /// Creates a layer that paints the shapes [link] gathers.
  RenderPaintedGlassLayer({
    required super.devicePixelRatio,
    required super.link,
    required super.settings,
    required super.defaultAppearance,
    super.defaultShadows,
  });

  final _retainedFrameSlot = LayerHandle<ContainerLayer>();

  // The glass paints its shapes straight from their geometry, so a fully
  // hidden frame retains nothing that must stay compositor-only.
  @override
  bool get encodesGeometry => false;

  @override
  void paintFrame(
    PaintingContext context,
    Offset offset,
    Rect? geometryBounds,
  ) {
    context.pushLayer(
      _retainedFrameSlot.layer ??= ContainerLayer(),
      paintGlass,
      offset,
    );
  }

  /// Paints the glass of the committed shapes, whose layer's origin lies at
  /// [offset].
  @protected
  void paintGlass(PaintingContext context, Offset offset);

  @override
  void onTransformChanged() {
    // What it paints is local to this layer, so it moves with the retained
    // ancestor tree without repainting.
  }

  @override
  void onPreparing() {
    runCompositorPoll();
  }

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
    paintGlass(context, retainedPaintOffset);
  }

  @override
  void dispose() {
    _retainedFrameSlot.layer = null;
    super.dispose();
  }
}
