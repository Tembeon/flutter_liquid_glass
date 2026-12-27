import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_blur.dart';
import 'package:liquid_glass_renderer/src/rendering/held_clips.dart';
import 'package:liquid_glass_renderer/src/rendering/opacity_pass_seed.dart';

/// One fade of a [LiquidGlassSeededMaskLayer]: its [shader], placed at the top
/// left of its [rect], erases what the layer holds inside the rect as far as
/// the shader's alpha reaches, as a [ShaderMaskLayer] in [BlendMode.dstOut]
/// does.
@immutable
final class const LiquidGlassMaskFade({
  /// Where the fade erases, in the layer's coordinates.
  required final Rect rect,

  /// What it erases, by its alpha.
  required final Shader shader,
}) {
  /// Creates a fade.
  this;

  @override
  bool operator ==(Object other) =>
      other is LiquidGlassMaskFade &&
      other.rect == rect &&
      other.shader == shader;

  @override
  int get hashCode => Object.hash(rect, shader);

  @override
  String toString() => 'LiquidGlassMaskFade($rect, $shader)';
}

/// Fades what it holds by its [fades], and keeps the fill of what reads the
/// backdrop inside it.
///
/// The engine draws a shader mask's content into a pass of its own, which
/// starts transparent: a backdrop filter inside it, Flutter's
/// `BackdropFilter` or a `LiquidGlassBackdropFilter`, reads that pass rather
/// than what lies under the mask, and a fill that reads its backdrop draws
/// nothing. While something inside reads its backdrop, this layer seeds its
/// pass from the backdrop under [seedClip] (an identity backdrop filter),
/// draws what it holds over the seed and erases each fade from the whole.
/// Otherwise it pushes a shader mask for each fade, one pass each.
///
/// It decides as the scene is built, once every glass inside knows what it
/// reads this frame: where a composer is installed
/// (`installLiquidGlassComposer`), glass and filters it serves from copies
/// read past the mask's pass and need no seed, whatever else inside does. A
/// copy of what lies under glass over the layer replays its masks, never its
/// seed.
///
/// The seed's pass takes the place of the masks' passes, and adds a read of
/// the backdrop under [seedClip] (Measured on a Pixel 6a, under a floating
/// sheet's scroll edge band: about one pass and 0.2 ms a frame). The plan's
/// pass budget leaves it out, as it leaves out the passes the screen's own
/// masks and Flutter's `BackdropFilter` take (a copy that replays a mask
/// counts its pass): the budget counts the plan's reads, to move copies to
/// images while a frame issues too many, and no image removes a seed, which
/// only what reads the backdrop brings, one a layer.
///
/// While it seeds, what it holds beyond [seedClip] is cut: give it the
/// bounds what it holds is clipped to, such as a scroll view's viewport.
///
/// Near where what lies under it is translucent. With what lies under it of
/// color B and alpha b (premultiplied), what it holds of C and c, and a
/// fade's alpha m, a mask draws C(1 - m) over B. The seeded pass holds
/// (C over B)(1 - m), drawn over B again, which adds B(1 - b)(1 - c)(1 - m):
/// exact where what lies under is opaque, where what it holds is, and where
/// the fade erases all of it. Inside another pass, such as a fading
/// presentation, the seed reads that pass: exact over an opaque surface
/// drawn in it, and where the pass is empty under the layer, only what
/// reads a copy past it keeps its fill.
class LiquidGlassSeededMaskLayer extends ContainerLayer {
  /// Creates a layer of no fades, which draws what it holds as it is.
  LiquidGlassSeededMaskLayer();

  /// The fades, in no order: each erases what lies inside its rect.
  List<LiquidGlassMaskFade> get fades => _fades;
  List<LiquidGlassMaskFade> _fades = const [];
  set fades(List<LiquidGlassMaskFade> value) {
    if (listEquals(value, _fades)) return;
    _fades = List.unmodifiable(value);
    _erase?.dispose();
    _erase = null;
    markNeedsAddToScene();
  }

  /// The rect the seed reads the backdrop in, and cuts what the layer holds
  /// to while it seeds, in the layer's coordinates.
  Rect get seedClip => _seedClip;
  Rect _seedClip = Rect.zero;
  set seedClip(Rect value) {
    if (value == _seedClip) return;
    _seedClip = value;
    if (_seeded) markNeedsAddToScene();
  }

  /// Whether the layer seeded its pass from the backdrop in the last scene it
  /// was in: something inside read its backdrop there.
  bool get seeded => _seeded;
  bool _seeded = false;

  ui.Picture? _erase;
  List<HeldClip> _held = const [];

  @override
  void updateSubtreeNeedsAddToScene() {
    // First what it holds: glass in a scene no view's glass planned decides
    // here what it reads.
    super.updateSubtreeNeedsAddToScene();
    final seeded = _fades.isNotEmpty && readsBackdropUnder(this);
    final held = seeded ? heldClipsAround(this, parent) : const <HeldClip>[];
    if (seeded != _seeded || !listEquals(held, _held)) {
      _seeded = seeded;
      _held = held;
      markNeedsAddToScene();
    }
    if (held.isNotEmpty) HeldClipsLayer.standAfter(this);
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    if (_fades.isEmpty) {
      engineLayer = null;
      addChildrenToScene(builder);
      return;
    }
    if (!_seeded) {
      ui.EngineLayer? outermost;
      for (final fade in _fades) {
        final mask = builder.pushShaderMask(
          fade.shader,
          fade.rect,
          BlendMode.dstOut,
        );
        outermost ??= mask;
      }
      addChildrenToScene(builder);
      for (var i = 0; i < _fades.length; i++) {
        builder.pop();
      }
      engineLayer = outermost;
      return;
    }
    final (:pushed, :outermost) = pushHeldClips(builder, _held);
    final clip = builder.pushClipRect(_seedClip);
    builder.pushBackdropFilter(passSeedFilter);
    addChildrenToScene(builder);
    builder
      ..addPicture(Offset.zero, _erase ??= _recordErase())
      ..pop()
      ..pop();
    for (var i = 0; i < pushed; i++) {
      builder.pop();
    }
    engineLayer = outermost ?? clip;
  }

  // Each fade as the engine draws a shader mask's: the shader at the rect's
  // top left, not anti-aliased.
  ui.Picture _recordErase() {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    for (final fade in _fades) {
      canvas
        ..save()
        ..translate(fade.rect.left, fade.rect.top)
        ..drawRect(
          Offset.zero & fade.rect.size,
          Paint()
            ..shader = fade.shader
            ..blendMode = BlendMode.dstOut
            ..isAntiAlias = false,
        )
        ..restore();
    }
    return recorder.endRecording();
  }

  @override
  void dispose() {
    _erase?.dispose();
    _erase = null;
    super.dispose();
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(IntProperty('fades', _fades.length))
      ..add(DiagnosticsProperty<Rect>('seedClip', _seedClip))
      ..add(FlagProperty('seeded', value: _seeded, ifTrue: 'seeded'));
  }
}
