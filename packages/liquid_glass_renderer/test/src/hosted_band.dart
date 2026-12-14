import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/rendering/backdrop_filter_layer.dart';

/// A leaf that hosts its own [LiquidGlassBackdropFilterLayer] of [effect]
/// over its whole size, as a widget library's filter or band does.
class HostedBand extends LeafRenderObjectWidget {
  const HostedBand(
    this.effect, {
    super.key,
    this.repaintBoundary = false,
    this.fill,
  });

  final LiquidGlassBackdropEffect effect;

  /// Whether the band is a repaint boundary of its own.
  final bool repaintBoundary;

  /// A colour painted inside the layer, over what it filters.
  final Color? fill;

  @override
  RenderHostedBand createRenderObject(BuildContext context) =>
      RenderHostedBand(effect, repaintBoundary: repaintBoundary, fill: fill);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderHostedBand renderObject,
  ) => renderObject.effect = effect;
}

class RenderHostedBand extends RenderBox with LiquidGlassBackdropFilterHost {
  RenderHostedBand(this._effect, {required this.repaintBoundary, this.fill});

  final bool repaintBoundary;
  final Color? fill;

  LiquidGlassBackdropEffect _effect;
  LiquidGlassBackdropEffect get effect => _effect;
  set effect(LiquidGlassBackdropEffect value) {
    if (value == _effect) return;
    _effect = value;
    markNeedsPaint();
  }

  final _layer = LayerHandle<LiquidGlassBackdropFilterLayer>();

  @override
  LiquidGlassBackdropFilterLayer? get backdropFilterLayer => _layer.layer;

  @override
  bool get sizedByParent => true;

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  bool get isRepaintBoundary => repaintBoundary;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      constraints.biggest;

  @override
  void paint(PaintingContext context, Offset offset) {
    final layer =
        (_layer.layer ??= LiquidGlassBackdropFilterLayer(
            effect: _effect,
            clip: offset & size,
          ))
          ..effect = _effect
          ..clip = offset & size;
    final fill = this.fill;
    context.pushLayer(layer, (context, offset) {
      if (fill != null) {
        context.canvas.drawRect(offset & size, Paint()..color = fill);
      }
    }, offset);
  }

  @override
  void dispose() {
    _layer.layer = null;
    super.dispose();
  }
}
