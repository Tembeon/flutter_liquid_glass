import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/src/painting/screen_place.dart';
import 'package:liquid_glass_renderer/src/painting/view_pixels.dart';
import 'package:liquid_glass_renderer/src/rendering/follower_transform.dart';
import 'package:liquid_glass_renderer/src/rendering/layer_draws.dart';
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
/// corners: in its place and as large, with sides that stay parallel. With a
/// corner behind the eye, which is seen nowhere, it is the flat glass that
/// lies along it in its middle.
@internal
Matrix4? layerSeenAt(Matrix4 toScreen, Rect? bounds) {
  final at = toScreen.storage;
  double depthOf(Offset point) => at[3] * point.dx + at[7] * point.dy + at[15];
  final perspective = at[3] != 0 || at[7] != 0;
  if (!perspective ||
      bounds == null ||
      bounds.isEmpty ||
      depthOf(bounds.center) <= 0) {
    return invertPlane(toScreen);
  }
  Offset seen(Offset point) => MatrixUtils.transformPoint(toScreen, point);

  final Rect(:center, :topLeft, :topRight, :bottomLeft, :bottomRight) = bounds;
  final Offset x;
  final Offset y;
  final Offset middle;
  if ([topLeft, topRight, bottomLeft, bottomRight].every(
    (corner) => depthOf(corner) > 0,
  )) {
    final left = seen(topLeft) + seen(bottomLeft);
    final right = seen(topRight) + seen(bottomRight);
    final top = seen(topLeft) + seen(topRight);
    final bottom = seen(bottomLeft) + seen(bottomRight);
    x = (right - left) / (2 * bounds.width);
    y = (bottom - top) / (2 * bounds.height);
    middle = (left + right) / 4;
  } else {
    middle = seen(center);
    final depth = depthOf(center);
    x = (Offset(at[0], at[1]) - middle * at[3]) / depth;
    y = (Offset(at[4], at[5]) - middle * at[7]) / depth;
  }
  final origin = middle - x * center.dx - y * center.dy;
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

/// Whether a layer above [layer] draws what it holds in a pass of its own, in
/// which nothing of the frame lies under [layer].
@internal
bool drawnInPass(Layer layer) {
  for (var above = layer.parent; above != null; above = above.parent) {
    if (layerDraws(above).opensPass) return true;
  }
  return false;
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
    if (layerDraws(above).opensPass) {
      return passOriginIn(above, devicePixelRatio);
    }
  }
  return Offset.zero;
}

/// A pixel that shows nothing, which a backdrop read adds to the pass it runs
/// in ([passCornerAround]), and where in the reading layer's coordinates.
@internal
typedef PassCorner = ({Offset at, ui.Picture picture});

/// The pixel a backdrop read of [layer] adds to the pass it runs in, or null
/// where that is the screen's own.
///
/// The engine begins a pass at what is drawn in it: a read whose filter counts
/// from there ([passOriginAround]) puts the pixel at its corner. A read that
/// does not, without [countsFromPass], needs one only where the engine might
/// leave the pass out ([drawPassCorner]), and puts it at its own corner, where
/// the pass grows by nothing.
@internal
PassCorner? passCornerAround(
  ContainerLayer layer,
  double devicePixelRatio, {
  bool countsFromPass = true,
}) {
  for (var above = layer.parent; above != null; above = above.parent) {
    final draws = layerDraws(above);
    if (!draws.opensPass) continue;
    if (!countsFromPass && !draws.savesClip) return null;
    final toLayer = invertPlane(layerToScreenNow(layer, devicePixelRatio));
    if (toLayer == null) return null;
    final corner = passOriginIn(
      countsFromPass ? above : layer,
      devicePixelRatio,
    );
    return (
      at: MatrixUtils.transformPoint(toLayer, corner),
      picture: draws.savesClip ? _keptPassCorner : _passCorner,
    );
  }
  return null;
}

final ui.Picture _passCorner = _drawPixel(Offset.zero, times: 1);
final ui.Picture _keptPassCorner = _drawPixel(Offset.zero, times: 2);

/// Draws the pixel that has [pass] begin at [corner], in a picture of its own.
///
/// Up to Flutter 3.47 the engine leaves out the pass of a clip that saves a
/// layer where no two draws in it overlap, as where a backdrop read that holds
/// nothing is alone in it. The read then ran in the pass around, which was not
/// made to be read: the page around the clip was lost, and glass in it was
/// drawn as far off as the clip lay from the corner of the screen. In such a
/// pass the pixel is drawn twice, over itself.
@internal
ui.Picture drawPassCorner(ContainerLayer pass, Offset corner) =>
    _drawPixel(corner, times: layerDraws(pass).savesClip ? 2 : 1);

// The engine leaves out a draw of no color, but not one of an image, whose
// pixels it does not know.
ui.Picture _drawPixel(Offset at, {required int times}) {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  for (var i = 0; i < times; i++) {
    canvas.drawImage(transparentPixel, at, Paint());
  }
  return recorder.endRecording();
}

/// Where on the screen, in logical pixels, the pass begins that [pass] draws
/// its children in: Impeller bounds it by the screen and the clips around it,
/// rounded out to device pixels.
@internal
Offset passOriginIn(ContainerLayer pass, double devicePixelRatio) {
  Rect? clip;
  for (ContainerLayer? above = pass; above != null; above = above.parent) {
    final bounds = layerDraws(above).cutsTo;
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
