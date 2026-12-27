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

/// The clips other than rects that [from] and the layers above it add
/// around [layer], outermost first, up to a layer that draws its children in
/// a pass of their own, a clip that saves a layer among them: a backdrop read
/// under it restarts only that pass, and the clips above cut the pass as it
/// is drawn into the one around it. An opacity is no such layer, as the engine
/// opens none for one that holds the read alone ([LayerDraws.fades]); where it
/// does, a clip above only cuts the read as it cuts the pass. A rect is left
/// out: a read is clipped to a rect of its own, which a rect above cuts in
/// Impeller's coverage all the same.
@internal
List<HeldClip> heldClipsAround(Layer layer, ContainerLayer? from) {
  List<HeldClip>? held;
  var below = layer;
  for (var above = from; above != null; below = above, above = above.parent) {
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

bool _startsPass(LayerDraws draws) => draws.opensPass && !draws.fades;

bool _isHeld(LayerDraws draws) =>
    draws.shape != null && draws.shape is! RectClip;

/// Pushes [held] onto [builder], outermost first: how many layers to pop
/// after the read, and the outermost layer pushed, which a retained add of
/// the reading layer adds again with the read inside.
@internal
({int pushed, ui.EngineLayer? outermost}) pushHeldClips(
  ui.SceneBuilder builder,
  List<HeldClip> held,
) {
  var pushed = 0;
  ui.EngineLayer? outermost;
  for (final clip in held) {
    final moved = !clip.toClip.isIdentity();
    final into = moved ? builder.pushTransform(clip.toLayer.storage) : null;
    final shaped = clip.shape.push(builder, clip.behavior);
    if (moved) builder.pushTransform(clip.toClip.storage);
    outermost ??= into ?? shaped;
    pushed += moved ? 3 : 1;
  }
  return (pushed: pushed, outermost: outermost);
}

/// What the layers above a backdrop read add after it, under the shaped clips
/// above, added again around it: the read restarted the pass, which may have
/// lost them ([HeldClip]). A picture painted after glass in a rounded card, or
/// a decoration over the whole card, filled the card's corners otherwise.
///
/// It goes as the layer it is in paints again. Until then it stays where the
/// glass has turned to a copy, and adds clips that cut what they cut already.
@internal
final class HeldClipsLayer extends ContainerLayer {
  List<HeldClip> _held = const [];

  /// Has all that follows [read] inside the clips held around it lie in such
  /// layers: one in each layer from [read]'s parent up to the outermost clip.
  ///
  /// Runs in the update pass, as it comes to [read] and has yet to come to what
  /// follows, and asks the layers as they are then: the clips a filter adds
  /// around its read are of the last frame whose plan had it, and a plan
  /// leaves out what lies in a layer of no opacity.
  static void standAfter(Layer read) {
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
    if (moved.isEmpty) return;
    final around = standing ?? HeldClipsLayer();
    for (final handle in moved) {
      around.append(handle.layer!..remove());
      handle.layer = null;
    }
    if (standing == null) parent.append(around);
  }

  @override
  void updateSubtreeNeedsAddToScene() {
    final held = heldClipsAround(this, parent);
    if (!listEquals(held, _held)) {
      _held = held;
      markNeedsAddToScene();
    }
    super.updateSubtreeNeedsAddToScene();
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    final (:pushed, :outermost) = pushHeldClips(builder, _held);
    addChildrenToScene(builder);
    for (var i = 0; i < pushed; i++) {
      builder.pop();
    }
    engineLayer = outermost;
  }
}
