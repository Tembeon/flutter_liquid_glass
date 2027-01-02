import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_glow.dart';
import 'package:liquid_glass_renderer/src/rendering/drawn_values.dart';
import 'package:liquid_glass_renderer/src/rendering/frame_shapes.dart';
import 'package:meta/meta.dart';

/// Paints the glow of each of [shapes] that glows, cut to its own
/// silhouette, or to [body], the edge of the one body the shapes form, and to
/// what its own clips leave of it ([FrameShape.cut]), with the layer's origin
/// at [offset].
@internal
void paintShapeGlows(
  Canvas canvas,
  Iterable<FrameShape> shapes,
  Offset offset, {
  Path? body,
}) {
  for (final drawn in shapes) {
    final glow = drawn.glow;
    if (glow == null) continue;
    canvas
      ..save()
      ..translate(offset.dx, offset.dy);
    _clipTo(canvas, drawn, body);
    _paintGlow(canvas, glow, visibility: drawn.shape.appearance.visibility);
    canvas.restore();
  }
}

/// Paints the glow of each of [shapes] that glows as flat glass does, as light
/// over its fill ([LiquidGlassGlow.lightOver]), the one at its place in
/// [fills], cut as [paintShapeGlows] cuts it, in the layer's coordinates.
@internal
void paintFlatGlows(
  Canvas canvas,
  List<FrameShape> shapes, {
  required List<Color> fills,
  Path? body,
}) {
  for (final (place, drawn) in shapes.indexed) {
    final light = drawn.glow?.lightOver(
      fills[place],
      visibility: drawn.shape.appearance.visibility,
    );
    if (light == null) continue;
    canvas.save();
    _clipTo(canvas, drawn, body);
    canvas
      ..drawPaint(light)
      ..restore();
  }
}

void _clipTo(Canvas canvas, FrameShape drawn, Path? body) {
  if (body != null) canvas.clipPath(body);
  if (drawn.cut case final cut?) canvas.clipRRect(cut);
  canvas.transform(drawn.toLayer.storage);
  if (body != null) return;
  final box = Offset.zero & drawn.shape.renderObject.paintSize;
  canvas.clipPath(drawn.shape.shape.getOuterPath(box));
}

// Paints [glow] inside the canvas's clip, which the caller sets to the
// glass's silhouette, faded by [visibility].
//
// iOS composes a touch glow over its glass as a plus blend, then a color
// dodge: the wash adds to every channel, and the spot multiplies them by
// `1 + gain exp(-r^2 / (2 sigma^2))`, clamped at white, which is a color
// dodge of white at the level `1 - 1 / multiplier`.
void _paintGlow(
  Canvas canvas,
  DrawnGlow glow, {
  required double visibility,
}) {
  if (visibility == 0) return;
  if (glow.drawsWash) {
    final wash = (glow.wash * visibility).clamp(0.0, 1.0);
    canvas.drawPaint(
      Paint()
        ..color = Color.from(alpha: 1, red: wash, green: wash, blue: wash)
        ..blendMode = BlendMode.plus,
    );
  }
  if (glow.drawsSpot) {
    final image = _spotImage(gain: glow.gain, visibility: visibility);
    final reach = glow.sigma * _spotReach;
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      glow.center - Offset(reach, reach) & Size.square(reach / _spotInset),
      Paint()
        ..blendMode = BlendMode.colorDodge
        ..filterQuality = FilterQuality.low,
    );
    image.dispose();
  }
}

// What the spot dodges by, in the circle that fills the top left half of a
// square.
//
// Impeller draws a dodge as a rectangle of two triangles, and lights the
// pixels along the side they share twice, a line across the glass where the
// GPU reads what its pass has drawn (framebuffer_blend_contents.cc). The side
// runs from the top right corner to the bottom left one, past the circle here.
// A gradient is cut to the screen first, which would move the side onto it,
// and is dithered by two levels, which the dodge would show; an image keeps
// the rectangle it is given.
ui.Image _spotImage({required double gain, required double visibility}) {
  int white(int ring) {
    final d = ring / _spotRings * _spotReach;
    final multiplier = 1 + gain * math.exp(-0.5 * d * d);
    final level = ring == _spotRings
        ? 0
        : (255 * visibility * (1 - 1 / multiplier)).round();
    return 0xFF000000 | level * 0x010101;
  }

  final colors = Int32List(_spotPoints.length ~/ 2)..fillRange(0, 1, white(0));
  for (var ring = 1; ring <= _spotRings; ring++) {
    final first = 1 + (ring - 1) * _spotSpokes;
    colors.fillRange(first, first + _spotSpokes, white(ring));
  }
  final vertices = ui.Vertices.raw(
    VertexMode.triangles,
    _spotPoints,
    colors: colors,
    indices: _spotTriangles,
  );
  final recorder = ui.PictureRecorder();
  Canvas(recorder)
    ..drawColor(const Color(0xFF000000), BlendMode.src)
    ..drawVertices(vertices, BlendMode.dst, Paint());
  vertices.dispose();
  final picture = recorder.endRecording();
  final image = picture.toImageSync(_spotTexels, _spotTexels);
  picture.dispose();
  return image;
}

// The spot ends three and a half sigmas out, where it lifts a channel by
// less than a level.
const double _spotReach = 3.5;

// A circle that touches two sides of a square and the line between the corners
// they end in stands this share of the side in from both.
const double _spotInset = 1 - 1 / math.sqrt2;

// Ten texels a sigma: between them the spot is within a third of a level of
// its Gaussian.
const int _spotTexels = 128;

// Sixteen even rings hold the spot within a level of its Gaussian at gains up
// to 2.
const int _spotRings = 16;
const int _spotSpokes = 48;

// The center, then each ring's corners from the inside out.
final Float32List _spotPoints = Float32List.fromList([
  _spotInset * _spotTexels,
  _spotInset * _spotTexels,
  for (var ring = 1; ring <= _spotRings; ring++)
    for (var spoke = 0; spoke < _spotSpokes; spoke++)
      for (final along in [math.cos, math.sin])
        _spotInset *
            _spotTexels *
            (1 + ring / _spotRings * along(spoke * 2 * math.pi / _spotSpokes)),
]);

final Uint16List _spotTriangles = () {
  int at(int ring, int spoke) =>
      ring == 0 ? 0 : 1 + (ring - 1) * _spotSpokes + spoke % _spotSpokes;
  return Uint16List.fromList([
    for (var ring = 0; ring < _spotRings; ring++)
      for (var spoke = 0; spoke < _spotSpokes; spoke++) ...[
        at(ring, spoke),
        at(ring + 1, spoke),
        at(ring + 1, spoke + 1),
        if (ring > 0) ...[
          at(ring, spoke),
          at(ring + 1, spoke + 1),
          at(ring, spoke + 1),
        ],
      ],
  ]);
}();
