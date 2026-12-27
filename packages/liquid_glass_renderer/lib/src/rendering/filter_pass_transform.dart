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

/// The pass a backdrop read runs in: the `layer` above that draws its children
/// in it, and whether the read is `faded` into it, by an opacity between the
/// two that opens no pass.
@internal
typedef PassAround = ({ContainerLayer layer, bool faded});

/// The pass a backdrop read of [layer] runs in, or null where that is the
/// screen's own.
///
/// An opacity that holds the read alone opens none: the engine has the read
/// take the opacity on. Whether one that holds more does is for what its
/// pictures draw to say, and is taken for granted: it is given a layer that
/// opens one by itself (`FadeSeedLayer`).
@internal
PassAround? passAround(Layer layer) {
  var held = layer;
  for (var above = layer.parent; above != null; above = above.parent) {
    final draws = layerDraws(above);
    if (!draws.opensPass) continue;
    if (!draws.fades || !_holdsAlone(above, held)) {
      return (layer: above, faded: !identical(held, layer));
    }
    held = above;
  }
  return null;
}

// Whether [held] is all that [above] holds and draws.
bool _holdsAlone(ContainerLayer above, Layer held) {
  for (var on = held; on != above; on = on.parent!) {
    for (var at = on.parent!.firstChild; at != null; at = at.nextSibling) {
      if (!identical(at, on) && _draws(at)) return false;
    }
  }
  return true;
}

bool _draws(Layer layer) {
  if (layer is! ContainerLayer) return !(_isPassCorner[layer] ?? false);
  if (layerDraws(layer).readsBackdrop) return true;
  for (var at = layer.firstChild; at != null; at = at.nextSibling) {
    if (_draws(at)) return true;
  }
  return false;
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
/// read of [layer] runs in ([passAround]): at the corner of the screen, or of
/// the pass a layer above opens.
///
/// An image filter above may have the engine begin its pass earlier, by as
/// much as it spreads what it filters: glass that reads the backdrop in one
/// draws up to that far off.
@internal
Offset passOriginAround(Layer layer, double devicePixelRatio) =>
    switch (passAround(layer)) {
      (layer: final pass, faded: _) => passOriginIn(pass, devicePixelRatio),
      null => Offset.zero,
    };

/// A pixel that shows nothing, which a backdrop read adds to the pass it runs
/// in ([passCornerIn]), and where in the reading layer's coordinates.
@internal
typedef PassCorner = ({Offset at, ui.Picture picture});

/// The pixel a backdrop read of [layer] adds to the pass [around] it, or null
/// where it adds none.
///
/// The engine begins a pass at what is drawn in it: a read whose filter counts
/// from there ([passOriginAround]) puts the pixel at its corner. A read that
/// does not, without [countsFromPass], needs one only where the engine might
/// leave the pass out ([drawPassCorner]), and puts it at its own corner, where
/// the pass grows by nothing.
///
/// A read faded into its pass adds none: beside the pixel it would no longer be
/// all that the opacity holds, and the opacity would open a pass that starts
/// empty. The pass is given the pixel itself (`PassCornerPin`).
@internal
PassCorner? passCornerIn(
  PassAround around,
  ContainerLayer layer,
  double devicePixelRatio, {
  required bool countsFromPass,
}) {
  final (layer: pass, :faded) = around;
  if (faded) return null;
  final savesClip = layerDraws(pass).savesClip;
  if (!countsFromPass && !savesClip) return null;
  final toLayer = invertPlane(layerToScreenNow(layer, devicePixelRatio));
  if (toLayer == null) return null;
  final corner = passOriginIn(countsFromPass ? pass : layer, devicePixelRatio);
  return (
    at: MatrixUtils.transformPoint(toLayer, corner),
    picture: savesClip ? _keptPassCorner : _passCorner,
  );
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
/// pass the pixel is drawn twice, over itself. In the pass of an opacity it is
/// not: what the engine leaves out there reads the page, and in a pass forced
/// open nothing.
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

/// The layer that has [pass] begin at [corner] ([drawPassCorner]), for the pass
/// itself to hold: a read beside it is still all that the layers around the
/// read draw ([passAround]).
@internal
PictureLayer passCornerLayer(ContainerLayer pass, Offset corner) {
  final layer = PictureLayer(corner & const Size.square(1))
    ..picture = drawPassCorner(pass, corner);
  _isPassCorner[layer] = true;
  return layer;
}

final _isPassCorner = Expando<bool>('the layers of a pass corner');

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
