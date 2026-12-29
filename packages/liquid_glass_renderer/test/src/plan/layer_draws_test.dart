// What glass that reads its backdrop takes a layer for (`layerDraws`), and how
// the composer replays it in a copy (its node), say the same of every layer.
@Tags(['composer'])
library;

import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/rendering.dart';
import 'package:liquid_glass_renderer/src/composer/glass_form.dart';
import 'package:liquid_glass_renderer/src/rendering/clip_shape.dart';
import 'package:liquid_glass_renderer/src/rendering/held_clips.dart';
import 'package:liquid_glass_renderer/src/rendering/layer_draws.dart';
import 'package:liquid_glass_renderer/src/rendering/retained_glass_clip.dart';

import '../shared.dart';

const _rect = Rect.fromLTWH(10, 20, 100, 60);
final _rounded = RRect.fromRectXY(_rect, 8, 8);
final _path = Path()..addOval(_rect);

ui.Picture _picture() {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(_rect, Paint());
  return recorder.endRecording();
}

ui.Gradient _shader() => ui.Gradient.linear(Offset.zero, const Offset(0, 9), [
  const Color(0xFF000000),
  const Color(0x00000000),
]);

class _AppLayer extends ContainerLayer {
  _AppLayer({this.clip, this.alpha, this.blur = 0});

  final RRect? clip;
  final int? alpha;
  final double blur;
}

NativeClipLayer _nativeClip({
  required bool enabled,
  Clip behavior = Clip.antiAlias,
}) => NativeClipLayer()
  ..enabled = enabled
  ..clipBehavior = behavior
  ..shape = RRectClip(_rounded);

void main() {
  const behaviors = [
    Clip.none,
    Clip.hardEdge,
    Clip.antiAlias,
    Clip.antiAliasWithSaveLayer,
  ];
  final layers = <String, ContainerLayer Function()>{
    'a container': ContainerLayer.new,
    'an offset': () => OffsetLayer(offset: const Offset(3, 4)),
    'a transform': () =>
        TransformLayer(transform: Matrix4.diagonal3Values(2, 2, 1)),
    'a leader': () => LeaderLayer(link: LayerLink()),
    'an annotation': () => AnnotatedRegionLayer<int>(1),
    for (final alpha in [1, 128, 254, 255])
      'an opacity of $alpha': () => OpacityLayer(alpha: alpha),
    'an image filter': () => ImageFilterLayer(
      imageFilter: ui.ImageFilter.blur(sigmaX: 2, sigmaY: 2),
    ),
    'a color filter': () => ColorFilterLayer(
      colorFilter: const ColorFilter.mode(Color(0x30FF0000), BlendMode.srcATop),
    ),
    for (final MapEntry(key: name, value: filter)
        in droppedFilters.entries) ...{
      '$name, as an image filter': () => ImageFilterLayer(imageFilter: filter),
      '$name, as a backdrop filter': () => BackdropFilterLayer(filter: filter),
      if (filter is ColorFilter)
        '$name, as a color filter': () => ColorFilterLayer(colorFilter: filter),
    },
    'a shader mask': () => ShaderMaskLayer(
      shader: _shader(),
      maskRect: _rect,
      blendMode: BlendMode.dstIn,
    ),
    'a seeded mask of no fades': LiquidGlassSeededMaskLayer.new,
    'what follows a read': HeldClipsLayer.new,
    for (final behavior in behaviors) ...{
      if (behavior != Clip.none)
        'a rect clip, $behavior': () =>
            ClipRectLayer(clipRect: _rect, clipBehavior: behavior),
      if (behavior != Clip.none)
        'a rounded clip, $behavior': () =>
            ClipRRectLayer(clipRRect: _rounded, clipBehavior: behavior),
      if (behavior != Clip.none)
        'a superellipse clip, $behavior': () => ClipRSuperellipseLayer(
          clipRSuperellipse: RSuperellipse.fromRectXY(_rect, 8, 8),
          clipBehavior: behavior,
        ),
      if (behavior != Clip.none)
        'a path clip, $behavior': () =>
            ClipPathLayer(clipPath: _path, clipBehavior: behavior),
      'a clip of a glass, $behavior': () =>
          _nativeClip(enabled: true, behavior: behavior),
      'a clip of a glass that is off, $behavior': () =>
          _nativeClip(enabled: false, behavior: behavior),
    },
    "an app's layer that does nothing": _AppLayer.new,
    "an app's layer that clips": () => _AppLayer(clip: _rounded),
    "an app's layer that fades": () => _AppLayer(alpha: 128),
    "an app's layer that blurs": () => _AppLayer(blur: 2),
    "an app's layer that blurs too little to draw": () => _AppLayer(blur: 1e-5),
    "an app's layer that clips, fades and blurs": () =>
        _AppLayer(clip: _rounded, alpha: 128, blur: 2),
  };

  for (final MapEntry(key: name, value: make) in layers.entries) {
    test('$name is replayed as it is read through', () {
      LiquidGlassUnderlay.registerLayer<_AppLayer>(
        (layer) => LiquidGlassUnderlayEffects(
          transform: Matrix4.translationValues(5, 6, 0),
          clip: layer.clip,
          alpha: layer.alpha,
          blurSigma: layer.blur,
        ),
      );
      addTearDown(LiquidGlassUnderlay.unregisterLayer<_AppLayer>);
      final layer = make();
      // An opacity over one picture hands it down in place of a pass.
      for (var i = 0; i < 2; i++) {
        layer.append(PictureLayer(_rect)..picture = _picture());
      }
      final form = GlassForm()
        ..lower(
          ContainerLayer()..append(layer),
          1,
          const Rect.fromLTWH(0, 0, 400, 400),
        );
      final node = form.nodeAt(1) as OpenNode;
      expect(node, isNot(isA<ForeignNode>()));
      final draws = layerDraws(layer);
      expect(node.passes(flat: false) > 0, draws.opensPass);
      expect(node.world.state.fades, draws.alpha < 255);
      if (layer is ImageFilterLayer || layer is ColorFilterLayer) {
        expect(node.world.state.keepsOpaque, !draws.isolates);
      }
      if (layer is ImageFilterLayer) {
        expect(node.world.spread, draws.isolates ? double.infinity : 0);
      }
      if (node.world.spread == 0) expect(node.world.clip, draws.cutsTo);
      expect(draws.readsBackdrop, isFalse);
    });
  }
}
