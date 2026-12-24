import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/src/painting/screen_place.dart';
import 'package:liquid_glass_renderer/src/painting/view_pixels.dart';
import 'package:liquid_glass_renderer/src/rendering/ancestor_clip.dart';
import 'package:liquid_glass_renderer/src/rendering/backdrop_filter_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/follower_transform.dart';
import 'package:liquid_glass_renderer/src/rendering/held_clips.dart';
import 'package:liquid_glass_renderer/src/rendering/shader_filter.dart';
import 'package:liquid_glass_renderer/src/rendering/transform_tracking_render_object_mixin.dart';
import 'package:meta/meta.dart';

/// Transform from [owner]'s local coordinates to the logical coordinates of
/// the render pass its image filters run in, plus [translation], retained
/// compositor motion applied below [owner].
///
/// Filter fragment coordinates are local to the innermost enclosing pass,
/// which begins at [passOrigin] on the screen ([passOriginAround]).
@internal
Matrix4 filterPassTransform(
  TransformTrackingRenderObjectMixin owner, {
  required Offset passOrigin,
  required Offset translation,
}) {
  final transform = owner.transformToScreen();
  if (passOrigin != Offset.zero) {
    transform.leftTranslateByDouble(-passOrigin.dx, -passOrigin.dy, 0, 1);
  }
  if (translation != Offset.zero) {
    transform.multiply(
      Matrix4.translationValues(translation.dx, translation.dy, 0),
    );
  }
  return transform;
}

/// The flat transform from a point of the screen to the point of the layer
/// seen there, for a layer [toScreen] places that draws in [bounds], or null
/// where it is seen edge-on or scaled to nothing.
///
/// NEAR: the final shader maps its fragments flat, so glass seen in
/// perspective is drawn as the flat glass that lies nearest to its four
/// corners: in its place and as large, with sides that stay parallel.
@internal
Matrix4? layerSeenAt(Matrix4 toScreen, Rect? bounds) {
  final at = toScreen.storage;
  final perspective = at[3] != 0 || at[7] != 0;
  if (perspective && bounds != null && !bounds.isEmpty) {
    final corners = [
      bounds.topLeft,
      bounds.topRight,
      bounds.bottomLeft,
      bounds.bottomRight,
    ];
    // A corner behind the eye is seen nowhere.
    if (corners.every((c) => at[3] * c.dx + at[7] * c.dy + at[15] > 0)) {
      final [topLeft, topRight, bottomLeft, bottomRight] = [
        for (final corner in corners)
          MatrixUtils.transformPoint(toScreen, corner),
      ];
      final x =
          (topRight + bottomRight - topLeft - bottomLeft) / (2 * bounds.width);
      final y =
          (bottomLeft + bottomRight - topLeft - topRight) / (2 * bounds.height);
      final center = (topLeft + topRight + bottomLeft + bottomRight) / 4;
      final origin = center - x * bounds.center.dx - y * bounds.center.dy;
      return Matrix4.tryInvert(
        Matrix4.identity()
          ..setEntry(0, 0, x.dx)
          ..setEntry(1, 0, x.dy)
          ..setEntry(0, 1, y.dx)
          ..setEntry(1, 1, y.dy)
          ..setEntry(0, 3, origin.dx)
          ..setEntry(1, 3, origin.dy),
      );
    }
  }
  return invertPlane(toScreen);
}

/// Where on the screen, in logical pixels, the pass begins that a backdrop
/// read of [layer] runs in: at the corner of the screen, or of the pass the
/// nearest layer above that draws its children in one opens.
///
/// An image filter above may have the engine begin its pass earlier, by as
/// much as it spreads what it filters: glass that reads the backdrop in one
/// draws up to that far off.
@internal
Offset passOriginAround(Layer layer, double devicePixelRatio) {
  for (var above = layer.parent; above != null; above = above.parent) {
    if (opensPass(above)) return passOriginIn(above, devicePixelRatio);
  }
  return Offset.zero;
}

/// Where the pass that a backdrop read of [layer] runs in begins
/// ([passOriginAround]), in [layer]'s coordinates, or null where that is the
/// screen's own.
///
/// The engine begins a pass at what is drawn in it, and there only once
/// something is drawn there: a reader adds [passCornerPicture] at it.
@internal
Offset? passCornerAround(Layer layer, double devicePixelRatio) {
  for (var above = layer.parent; above != null; above = above.parent) {
    if (!opensPass(above)) continue;
    final toLayer = invertPlane(layerToScreenNow(layer, devicePixelRatio));
    return toLayer == null
        ? null
        : MatrixUtils.transformPoint(
            toLayer,
            passOriginIn(above, devicePixelRatio),
          );
  }
  return null;
}

/// A pixel that shows nothing. The engine leaves out a draw of no color, but
/// not one of an image, whose pixels it does not know.
@internal
final ui.Picture passCornerPicture = () {
  final recorder = ui.PictureRecorder();
  Canvas(recorder).drawImage(transparentPixel, Offset.zero, Paint());
  return recorder.endRecording();
}();

/// Where on the screen, in logical pixels, the pass begins that [pass] draws
/// its children in: Impeller bounds it by the screen and the clips around it,
/// rounded out to device pixels.
@internal
Offset passOriginIn(ContainerLayer pass, double devicePixelRatio) {
  Rect? clip;
  for (ContainerLayer? above = pass; above != null; above = above.parent) {
    final bounds = _clipBoundsOf(above);
    if (bounds == null) continue;
    final onScreen = MatrixUtils.transformRect(
      layerToScreenNow(above, devicePixelRatio),
      bounds,
    );
    clip = clip?.intersect(onScreen) ?? onScreen;
  }
  if (clip == null) return Offset.zero;
  final corner = ViewPixels(devicePixelRatio).cornerOf(clip.topLeft);
  return Offset(math.max(corner.dx, 0), math.max(corner.dy, 0));
}

Rect? _clipBoundsOf(ContainerLayer layer) {
  if (layer is LiquidGlassBackdropFilterLayer) {
    return layer.drawsInOwnPass ? layer.clip : null;
  }
  final (shape, behavior) = clipOfLayer(layer);
  return behavior == Clip.none ? null : shapeOfLayerClip(shape)?.bounds;
}
