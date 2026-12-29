import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/src/rendering/backdrop_filter_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/clip_shape.dart';
import 'package:liquid_glass_renderer/src/rendering/fade_seed_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/full_glass.dart';
import 'package:liquid_glass_renderer/src/rendering/idle_backdrop_filter_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/opacity_pass_seed.dart';
import 'package:liquid_glass_renderer/src/rendering/retained_glass_clip.dart';
import 'package:liquid_glass_renderer/src/rendering/seeded_mask_layer.dart';
import 'package:meta/meta.dart';

/// What a layer of an app's own type, or of another package's, adds to the
/// scene around its children, as `LiquidGlassUnderlay.registerLayer` was
/// told, outermost first: a transform, a rounded clip in the transformed
/// coordinates, an opacity from 0 to 255 and a blur.
@internal
typedef LayerEffects = ({
  Matrix4 transform,
  RRect? clip,
  int? alpha,
  double blurSigma,
});

/// What the layers of each registered type add, by exactly that type.
@internal
final registeredLayers = <Type, LayerEffects Function(Layer layer)>{};

/// What [layer] adds around its children, or null for one of a type nobody
/// registered.
@internal
LayerEffects? layerEffectsOf(Layer layer) =>
    registeredLayers[layer.runtimeType]?.call(layer);

/// Whether the engine keeps [filter]: a layer that filters what it holds by it
/// then draws that in a pass of its own.
///
/// The engine drops a filter that changes nothing, as a blur of no sigma, the
/// identity matrix or a tint of no color, and draws what the layer holds
/// straight into the pass around it. Which ones it drops neither it nor the
/// filter says. But a paint records its filter into a picture only where the
/// engine kept it, and the picture says how large it is.
@internal
bool engineKeeps(ui.ImageFilter? filter) {
  if (filter == null) return false;
  // Skia's pictures say nothing of it, and only a shader filter, which it does
  // not draw, reads where its pass begins.
  if (!FullGlass.shaderFilters) return true;
  return _kept[filter] ??= _bytesPaintedBy(filter) != _bytesUnfiltered;
}

/// Whether a layer that blurs what it holds by [sigma] draws it in a pass of
/// its own ([engineKeeps]): a blur on its way to nothing does not, before
/// it gets there.
@internal
bool blurOpensPass(double sigma) {
  if (sigma <= 0) return false;
  if (sigma >= _leastKept || !FullGlass.shaderFilters) return true;
  final keeps = engineKeeps(ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma));
  if (keeps) _leastKept = sigma;
  return keeps;
}

/// Whether [layer] is Flutter's own backdrop filter with one the engine drops
/// ([engineKeeps]), as an app's blur is before it begins.
///
/// The engine still draws what the layer holds in a pass, which then starts
/// transparent: glass in it had no backdrop to read. Drawn over what lies
/// under the pass, it is what the same children draw with no pass, so around
/// glass they do ([IdleBackdropFilterLayer]). One that composites by another
/// blend mode needs its pass and is none.
@internal
bool isIdleBackdropFilter(Layer layer) =>
    layer is BackdropFilterLayer &&
    layer.runtimeType == BackdropFilterLayer &&
    layer.blendMode == BlendMode.srcOver &&
    !engineKeeps(layer.filter);

// The smallest blur the engine was found to keep, which keeps each larger one:
// a blur that changes in every frame is not drawn in every frame to find out.
double _leastKept = double.infinity;

final _kept = Expando<bool>('filters the engine keeps');
final int _bytesUnfiltered = _bytesPaintedBy(null);

int _bytesPaintedBy(ui.ImageFilter? filter) {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(
    const Rect.fromLTWH(0, 0, 1, 1),
    Paint()..imageFilter = filter,
  );
  final picture = recorder.endRecording();
  final bytes = picture.approximateBytesUsed;
  picture.dispose();
  return bytes;
}

/// What a layer does to what it holds, as its fields say now: all that glass
/// which reads its backdrop asks of the layers around it.
@internal
@immutable
final class const LayerDraws({
  /// The opacity it gives what it holds, 0 to 255.
  final int alpha = 255,

  /// The clip it adds, or cuts the pass it opens to, as the layer holds it: a
  /// [Rect], [RRect], [RSuperellipse], [Path] or [ClipShape], in the
  /// coordinates of its children. Null for none.
  final Object? clip,

  /// The behavior it adds [clip] with.
  final Clip behavior = Clip.none,

  /// Whether it draws what it holds in a pass of its own for another reason
  /// than its opacity or its clip.
  final bool isolates = false,

  /// Whether the layer itself reads the backdrop.
  final bool readsBackdrop = false,

  /// Whether the pass it draws what it holds in starts on what lies under it
  /// once something in it reads the backdrop, by the time the scene is built.
  final bool seedsReads = false,

  /// How it moves its children and [clip], or null where it adds the clip in
  /// the coordinates it lies in.
  final Matrix4? moves,
}) {
  /// Describes a layer; what is left out it does not do.
  this;

  /// The shape of [clip] where it cuts anything.
  ClipShape? get shape => behavior == Clip.none ? null : shapeOfLayerClip(clip);

  /// Whether it draws what it holds in a pass of its own.
  bool get opensPass => isolates || alpha != 255 || savesClip;

  /// Whether it draws what it holds in a pass of its own to cut that to [clip].
  bool get savesClip => clip != null && behavior == Clip.antiAliasWithSaveLayer;

  /// Whether nothing but its opacity has it draw what it holds in a pass of its
  /// own: the engine opens none where what it holds can take that opacity
  /// itself, as a backdrop read can, and nothing in it lies over anything else.
  bool get fades => alpha != 255 && !isolates && !savesClip;

  /// The bounds it cuts what it holds to, in the coordinates it lies in, or
  /// null where it cuts nothing.
  Rect? get cutsTo => switch ((shape?.bounds, moves)) {
    (final bounds?, final moves?) => MatrixUtils.transformRect(moves, bounds),
    (final bounds, _) => bounds,
  };
}

/// What [layer] does to what it holds: the one list of the layers that clip,
/// fade, draw what they hold in a pass of its own or read the backdrop.
///
/// A subclass of a listed type does what its parent's fields say, the best
/// guess there is, and a layer of another type nobody registered does none of
/// it. A copy trusts neither: which layers it replays, and how, is for the
/// composer's node of a layer to say, and `layer_draws_test.dart` holds each
/// node to this table.
@internal
LayerDraws layerDraws(Layer layer) => switch (layer) {
  OpacityLayer(:final alpha) => LayerDraws(alpha: alpha ?? 255),
  FadeSeedLayer(:final fades, :final seeded) => LayerDraws(
    isolates: fades,
    readsBackdrop: seeded,
    seedsReads: fades,
  ),
  OpacitySeedLayer(:final seeded) => LayerDraws(
    isolates: seeded,
    readsBackdrop: seeded,
  ),
  LiquidGlassBackdropFilterLayer(:final clip, drawsInOwnPass: true) =>
    LayerDraws(
      clip: clip,
      behavior: Clip.hardEdge,
      isolates: true,
      readsBackdrop: true,
    ),
  LiquidGlassSeededMaskLayer(:final seedClip, fades: [_, ...]) => LayerDraws(
    clip: seedClip,
    behavior: Clip.hardEdge,
    isolates: true,
    seedsReads: true,
  ),
  ImageFilterLayer(imageFilter: final filter) ||
  ColorFilterLayer(
    colorFilter: final ui.ImageFilter? filter,
  ) => LayerDraws(isolates: engineKeeps(filter)),
  ShaderMaskLayer() => const LayerDraws(isolates: true),
  BackdropFilterLayer() when isIdleBackdropFilter(layer) => const LayerDraws(),
  BackdropFilterLayer() => const LayerDraws(
    isolates: true,
    readsBackdrop: true,
  ),
  ClipRectLayer(clipRect: final Object? clip, :final clipBehavior) ||
  ClipRRectLayer(clipRRect: final Object? clip, :final clipBehavior) ||
  ClipRSuperellipseLayer(
    clipRSuperellipse: final Object? clip,
    :final clipBehavior,
  ) ||
  ClipPathLayer(clipPath: final Object? clip, :final clipBehavior) ||
  NativeClipLayer(
    drawnShape: final Object? clip,
    :final clipBehavior,
  ) => LayerDraws(clip: clip, behavior: clipBehavior),
  _ => switch (layerEffectsOf(layer)) {
    (:final transform, :final clip, :final alpha, :final blurSigma) =>
      LayerDraws(
        alpha: alpha ?? 255,
        clip: clip,
        behavior: Clip.antiAlias,
        isolates: blurSigma > 0,
        moves: transform,
      ),
    null => const LayerDraws(),
  },
};

/// The shape of a clip as a layer holds it ([LayerDraws.clip]), or null for
/// none.
@internal
ClipShape? shapeOfLayerClip(Object? clip) => switch (clip) {
  final Rect rect => RectClip(rect),
  final RRect rrect => RRectClip(rrect),
  final RSuperellipse rse => RSuperellipseClip(rse),
  final Path path => PathClip(path),
  final ClipShape shape => shape,
  _ => null,
};
