import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/src/rendering/backdrop_filter_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/full_glass.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_blur.dart';
import 'package:liquid_glass_renderer/src/rendering/opacity_pass_seed.dart';

/// Whether an opacity over glass starts on a copy of what lies under it
/// ([SeededOpacityLayer]): on Skia, which the web draws with. On Impeller an
/// `OpacityPassSeed` or a copy reads past the opacity by itself.
@internal
bool debugSeedsOpacities = !FullGlass.shaderFilters;

/// Stands between an [OpacityLayer] that holds glass and its parent, and
/// draws the opacity in its place.
///
/// The web's engine draws an opacity into a pass of its own, which starts
/// transparent, so glass in it finds nothing to blur: it would show its
/// surface alone over the sharp page, and its body all at once when the fade
/// ends. The pass this layer opens starts on a copy of what lies under it,
/// and keeps the opacity's share of all it holds: the same as an opacity
/// where what lies under is opaque.
///
/// The layer stays while its opacity does, and adds the opacity as it is
/// where that is whole or nothing in it reads its backdrop.
@internal
final class SeededOpacityLayer extends ContainerLayer {
  SeededOpacityLayer._();

  ui.Picture? _erase;
  int? _erases;

  /// Has each opacity above [layer] that is part way start on its backdrop.
  /// Runs between paint and the scene, which a paint above an opacity takes
  /// this layer out for.
  static void seedAbove(Layer layer) {
    for (var above = layer.parent; above != null; above = above.parent) {
      if (above.runtimeType != OpacityLayer) continue;
      final fade = above as OpacityLayer;
      final parent = fade.parent;
      if (parent == null || parent is SeededOpacityLayer || !_isPart(fade)) {
        continue;
      }
      _standIn(parent, fade);
    }
  }

  static bool _isPart(OpacityLayer fade) => switch (fade.alpha) {
    null || 0 || 255 => false,
    _ => true,
  };

  static void _standIn(ContainerLayer parent, OpacityLayer fade) {
    // A parent only appends, and a layer no handle holds goes as it is
    // removed.
    final moved = [
      for (Layer? at = fade; at != null; at = at.nextSibling)
        LayerHandle<Layer>(at),
    ];
    for (final handle in moved) {
      handle.layer!.remove();
    }
    parent.append(SeededOpacityLayer._()..append(fade));
    for (final handle in moved.skip(1)) {
      parent.append(handle.layer!);
    }
    for (final handle in moved) {
      handle.layer = null;
    }
  }

  // Whether something under [layer] reads its backdrop, and nothing is a
  // platform view, which only the engine's own opacity fades.
  static bool _needsSeed(ContainerLayer layer) {
    var reads = false;
    bool walk(ContainerLayer layer) {
      for (var at = layer.firstChild; at != null; at = at.nextSibling) {
        if (at is PlatformViewLayer) return false;
        reads =
            reads ||
            at is BackdropFilterLayer && at is! OpacitySeedLayer ||
            at is LiquidGlassBackdropFilterLayer && at.drawsInOwnPass;
        if (at is ContainerLayer && !walk(at)) return false;
      }
      return true;
    }

    return walk(layer) && reads;
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    final fade = firstChild;
    if (fade is! OpacityLayer || !_isPart(fade) || !_needsSeed(fade)) {
      _dropErase();
      addChildrenToScene(builder);
      return;
    }
    final alpha = fade.alpha!;
    final offset = fade.offset;
    builder
      ..pushBackdropFilter(identityColorFilter)
      ..pushOffset(offset.dx, offset.dy);
    fade.addChildrenToScene(builder);
    // Kept until the next one: the web draws the scene's own picture.
    if (alpha != _erases) {
      _dropErase();
      _erase = _recordErase(alpha);
      _erases = alpha;
    }
    builder
      ..pop()
      ..addPicture(Offset.zero, _erase!)
      ..pop();
  }

  static ui.Picture _recordErase(int alpha) {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(
      Color.fromARGB(255 - alpha, 0, 0, 0),
      BlendMode.dstOut,
    );
    return recorder.endRecording();
  }

  void _dropErase() {
    _erase?.dispose();
    _erase = null;
    _erases = null;
  }

  @override
  void dispose() {
    _dropErase();
    super.dispose();
  }
}
