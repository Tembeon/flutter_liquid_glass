import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/src/painting/screen_place.dart';
import 'package:liquid_glass_renderer/src/rendering/clip_shape.dart';
import 'package:liquid_glass_renderer/src/rendering/follower_transform.dart';
import 'package:liquid_glass_renderer/src/rendering/full_glass.dart';
import 'package:liquid_glass_renderer/src/rendering/layer_draws.dart';

/// A clip of a layer above a backdrop read, added again around the read:
/// its shape in the clip's coordinates, and the transforms between those
/// and the reading layer's.
///
/// Impeller reads a backdrop in a pass it restarts, into which it adds again
/// the clips it still holds; once a clip that cut nothing (a scroll view's
/// rect the size of a rounded sheet) is restored inside a rounded clip, the
/// rounded one is no longer among them, and the read fills its corners
/// (up to Flutter 3.51). Added again around the read, it is among them, and
/// so it is around what follows the read in the pass ([HeldClipsLayer]).
@internal
typedef HeldClip = ({
  ClipShape shape,
  Clip behavior,
  Matrix4 toClip,
  Matrix4 toLayer,
});

bool _startsPass(LayerDraws draws) => draws.opensPass && !draws.fades;

bool _isHeld(LayerDraws draws) =>
    draws.shape != null && draws.shape is! RectClip;

/// The clips above a layer that reads its backdrop, which the layer adds again
/// around all it draws of the read.
///
/// They go up to a layer that draws its children in a pass of their own, a clip
/// that saves a layer among them: a backdrop read under it restarts only that
/// pass, and the clips above cut the pass as it is drawn into the one around
/// it. An opacity is no such layer, as the engine opens none for one that holds
/// the read alone ([LayerDraws.fades]); where it does, a clip above only cuts
/// the read as it cuts the pass. A rect is left out: a read is clipped to a
/// rect of its own, which a rect above cuts in Impeller's coverage all the
/// same.
@internal
final class HeldClips {
  List<HeldClip> _clips = const [];

  // Outermost first.
  static List<HeldClip> _around(Layer layer) {
    List<HeldClip>? held;
    var below = layer;
    for (
      var above = layer.parent;
      above != null;
      below = above, above = above.parent
    ) {
      final draws = layerDraws(above);
      if (_startsPass(draws)) break;
      if (!_isHeld(draws)) continue;
      final toClip = layerToAncestorNow(layer, below);
      final toLayer = invertPlane(toClip);
      if (toLayer == null) continue;
      (held ??= []).add((
        shape: draws.shape!,
        behavior: draws.behavior,
        toClip: toClip,
        toLayer: toLayer,
      ));
    }
    return held?.reversed.toList() ?? const [];
  }

  /// Works out the clips around [layer], or none while it does not read
  /// ([reads]): whether they changed, and [layer] has to be added again.
  ///
  /// Runs in the update pass, before what follows [layer] is updated: that is
  /// put inside the clips as well ([HeldClipsLayer]) where the read of [layer]
  /// [restartsPass].
  bool update(
    ContainerLayer layer, {
    required bool reads,
    bool restartsPass = true,
  }) {
    final clips = reads ? _around(layer) : const <HeldClip>[];
    if (restartsPass && clips.isNotEmpty) HeldClipsLayer._standAfter(layer);
    if (listEquals(clips, _clips)) return false;
    _clips = clips;
    return true;
  }

  /// Has [add] add to [builder] inside the clips, outermost first: the
  /// outermost layer pushed, which a retained add of the reading layer adds
  /// again with the read inside, or null where there are none.
  ui.EngineLayer? addAround(ui.SceneBuilder builder, VoidCallback add) {
    var pushed = 0;
    ui.EngineLayer? outermost;
    for (final clip in _clips) {
      final moved = !clip.toClip.isIdentity();
      final into = moved ? builder.pushTransform(clip.toLayer.storage) : null;
      final shaped = clip.shape.push(builder, clip.behavior);
      if (moved) builder.pushTransform(clip.toClip.storage);
      outermost ??= into ?? shaped;
      pushed += moved ? 3 : 1;
    }
    add();
    for (var i = 0; i < pushed; i++) {
      builder.pop();
    }
    return outermost;
  }
}

/// What the layers above a backdrop read add after it, under the shaped clips
/// above, added again around it: the read restarted the pass, which may have
/// lost them ([HeldClip]). A picture painted after glass in a rounded card, or
/// a decoration over the whole card, filled the card's corners otherwise.
///
/// It goes as the layer it is in paints again. Until then it stays where the
/// glass has turned to a copy, and adds what it holds alone: the pass is as it
/// was, and each clip costs its whole area once more.
@internal
final class HeldClipsLayer extends ContainerLayer {
  final _held = HeldClips();

  // Whether a read before it restarts the pass this frame, which each such
  // read says in the update pass, ahead of what follows it.
  bool _followsRead = false;

  // Has all that follows [read] inside the clips held around it lie in such
  // layers: one in each layer from [read]'s parent up to the outermost clip.
  static void _standAfter(Layer read) {
    if (!FullGlass.shaderFilters) return;
    ContainerLayer? outermost;
    for (var above = read.parent; above != null; above = above.parent) {
      final draws = layerDraws(above);
      if (_startsPass(draws)) break;
      if (_isHeld(draws)) outermost = above;
    }
    if (outermost == null) return;
    for (var at = read; at != outermost; at = at.parent!) {
      _gatherAfter(at, at.parent!);
    }
  }

  // Moves the siblings after [layer] into one layer of this type.
  static void _gatherAfter(Layer layer, ContainerLayer parent) {
    final next = layer.nextSibling;
    final standing = next is HeldClipsLayer ? next : null;
    // A layer no handle holds is disposed as it is removed.
    final moved = [
      for (
        var at = standing == null ? next : standing.nextSibling;
        at != null;
        at = at.nextSibling
      )
        LayerHandle<Layer>(at),
    ];
    if (standing == null && moved.isEmpty) return;
    final around = (standing ?? HeldClipsLayer()).._followsRead = true;
    for (final handle in moved) {
      around.append(handle.layer!..remove());
      handle.layer = null;
    }
    if (standing == null) parent.append(around);
  }

  @override
  void updateSubtreeNeedsAddToScene() {
    final reads = _followsRead;
    _followsRead = false;
    if (_held.update(this, reads: reads, restartsPass: false)) {
      markNeedsAddToScene();
    }
    super.updateSubtreeNeedsAddToScene();
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    engineLayer = _held.addAround(builder, () => addChildrenToScene(builder));
  }
}
