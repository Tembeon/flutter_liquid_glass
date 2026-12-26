import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/painting.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_field.dart'
    show ReadField;
import 'package:liquid_glass_renderer/src/painting/liquid_shape.dart'
    show MeasuredPathShape, PathShapeBody;
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';
import 'package:liquid_glass_renderer/src/painting/view_pixels.dart';
import 'package:liquid_glass_renderer/src/rendering/recording_shaders.dart';
import 'package:liquid_glass_renderer/src/rendering/shader_uniforms.dart';
import 'package:liquid_glass_renderer/src/rendering/shaders.dart';
import 'package:meta/meta.dart';

export 'package:liquid_glass_renderer/painting.dart'
    show LiquidGlassContentBend, LiquidGlassOutlineRings;

/// Paints content over a glass shape the way the shape shows it at its
/// rim: every point shows what lies deeper under the rim by the shape's
/// bends, its colors parted the way the glass parts what lies under it, and
/// from where both end everything shows in place.
///
/// The content is drawn once into a picture the size of the shape, which
/// costs one offscreen pass of that size per paint and no filter. The
/// picture lies on the pixels the content would be drawn on, so what the
/// bends and the parting do not reach shows pixel for pixel.
///
/// The middle of the shape, which the bends and the parting leave in place,
/// is the picture drawn as it is, on whole device pixels: a third of a tab
/// bar's lifted lens. Around it, without a parting, the picture is drawn as
/// one mesh whose rings lie at most a logical pixel apart and read it where
/// the bends say. With one a shader draws it twice, first what the content
/// takes of what lies under it and then the content, so each color covers
/// by what its own reads hold, as if the content and what lies under it
/// were parted together. Inside a layer that holds nothing under the
/// content the two draws leave the content covering by its widest color.
/// The shader takes 32 work registers on a Mali, and every pixel it draws
/// seven reads of the picture in each draw. NEAR: a read beside a point
/// follows the outline through the point, a circle or a straight side, and
/// not the one through itself; around a corner of 35 a host capture stays
/// within 12 of 255 of the outline worked out for every read.
///
/// The parting needs its program, which `precacheLiquidGlass` loads; a
/// paint before it has loaded asks for it and parts nothing. It takes at
/// most two bends. The depth is the distance to an outline with circular
/// corners. Keep one of these per shape, paint through it each frame the
/// shape bends its content, and [dispose] it with the shape.
final class LiquidGlassBentContent {
  ui.Image? _image;
  ui.ImageShader? _shader;
  ui.Vertices? _vertices;
  final _parting = RecordingShaders(ShaderProgram.bentContent);

  /// Releases the picture and the mesh of the last paint, and the parting's
  /// shaders.
  void dispose() {
    _releasePaint();
    _parting.dispose();
  }

  void _releasePaint() {
    _vertices?.dispose();
    _shader?.dispose();
    _image?.dispose();
    _vertices = null;
    _shader = null;
    _image = null;
  }

  // Rings near the rim lie closer: a bend is steepest there.
  static const List<double> _rimDepths = [0, 0.1, 0.25, 0.5, 0.75, 1, 1.5, 2];

  /// Paints what [content] paints as a shape that fills [rect] with corners
  /// of [radius] shows it through [bends], applied in order from the one
  /// nearest the eye.
  ///
  /// [rect] and [radius] are the shape's outline with circular corners,
  /// which the bends follow and the content is clipped to. A shape with
  /// another outline, a superellipse's, gives it as [clip], and the content
  /// is clipped to that instead.
  ///
  /// The colors of what the bends show part at the rim as glass with the
  /// lens [parting] parts what lies under it (`LiquidGlassLens.aberration`
  /// over `LiquidGlassLens.aberrationDepth`); `liquidGlassLensOf` gives the
  /// lens of some glass at [rect]'s short side. Without one nothing parts.
  ///
  /// A shape of any outline gives itself as [shape], which stands in for
  /// [radius] and [clip]: the bends follow the outline it has in [rect]. Its
  /// colors do not part; NEAR, the mesh it is drawn with holds a point a
  /// logical pixel, so within that of the rim a bend lags by a fraction of
  /// one.
  ///
  /// [rect] and [clip] are in the coordinates [content] paints in when it
  /// is given [offset], and [content] is drawn at [devicePixelRatio]. With
  /// no bend and no parting the content is painted as it is. Colors part
  /// only through two [bends] at most: past two, the content is bent and not
  /// parted.
  void paint(
    PaintingContext context,
    Offset offset, {
    required Rect rect,
    required double radius,
    required List<LiquidGlassContentBend> bends,
    required double devicePixelRatio,
    required PaintingContextCallback content,
    Path? clip,
    LiquidGlassLens? parting,
    LiquidPathShape? shape,
  }) {
    final body = shape?.bodyIn(rect.size);
    final aberration = parting?.aberration ?? 0;
    final aberrationDepth = parting?.aberrationDepth ?? 0;
    final half = rect.shortestSide / 2;
    var reach = 0.0;
    for (final bend in bends) {
      if (bend.amount != 0) reach = math.max(reach, bend.depth);
    }
    reach = math.min(reach, half);
    final parts =
        body == null &&
        aberration > 0 &&
        aberrationDepth > 0 &&
        bends.length <= 2 &&
        _parting.ready();
    if ((reach <= 0 && !parts) || rect.isEmpty || devicePixelRatio <= 0) {
      return content(context, offset);
    }
    _releasePaint();
    // On the pixels of the layer the content is drawn in, so the picture
    // is read texel for pixel wherever nothing bends.
    final bounds = ViewPixels(devicePixelRatio).outward(rect);
    final layer = OffsetLayer();
    final offscreen = OffscreenContext(layer, bounds);
    content(offscreen, offset);
    offscreen.finish();
    final image = _image = layer.toImageSync(
      bounds,
      pixelRatio: devicePixelRatio,
    );
    layer.dispose();
    // Where the picture lies: as many logical pixels wide as it holds
    // device pixels, which the layer can round up by one past [bounds].
    final picture =
        bounds.topLeft &
        Size(image.width / devicePixelRatio, image.height / devicePixelRatio);
    if (body != null) {
      final field = body.field;
      if (field == null) return;
      _paintField(
        context.canvas,
        image,
        rect: rect,
        picture: picture,
        body: body,
        field: field,
        bends: bends,
        devicePixelRatio: devicePixelRatio,
      );
      return;
    }
    final corners = radius.clamp(0.0, half);
    final outline =
        clip ??
        (Path()
          ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(corners))));
    if (parts) {
      _paintParted(
        context.canvas,
        image,
        rect: rect,
        picture: picture,
        radius: corners,
        clip: outline,
        bends: bends,
        aberration: aberration,
        aberrationDepth: aberrationDepth,
        devicePixelRatio: devicePixelRatio,
      );
    } else {
      _paintMesh(
        context.canvas,
        image,
        rect: rect,
        picture: picture,
        radius: corners,
        clip: outline,
        bends: bends,
        reach: reach,
        devicePixelRatio: devicePixelRatio,
      );
    }
  }

  void _paintParted(
    Canvas canvas,
    ui.Image image, {
    required Rect rect,
    required Rect picture,
    required double radius,
    required Path clip,
    required List<LiquidGlassContentBend> bends,
    required double aberration,
    required double aberrationDepth,
    required double devicePixelRatio,
  }) {
    final origin = picture.topLeft - rect.topLeft;
    final first = bends.isNotEmpty ? bends[0] : null;
    final second = bends.length > 1 ? bends[1] : null;
    canvas
      ..save()
      ..clipPath(clip)
      ..translate(rect.left, rect.top);
    var still = aberrationDepth;
    for (final bend in bends) {
      if (bend.amount != 0) still = math.max(still, bend.depth);
    }
    final middle = _onPixels(_middle(rect.size, radius, still), canvas);
    // The shader draws the picture as it is from [still] deep on.
    _paintMiddle(canvas, image, picture.shift(-rect.topLeft), middle);
    final quad = shaderQuad(Offset.zero & rect.size, canvas);
    _parting.begin();
    // What the content takes of what lies under it, then the content.
    for (final (pass, blend) in const [
      (0.0, BlendMode.modulate),
      (1.0, BlendMode.plus),
    ]) {
      final shader = _parting.next()
        ..setImageSampler(0, image, filterQuality: FilterQuality.low);
      putLanes(shader, 0, BentContentLane.values, {
        BentContentLane.size: [rect.width, rect.height],
        BentContentLane.radius: [radius],
        BentContentLane.pass: [pass],
        BentContentLane.pictureOrigin: [origin.dx, origin.dy],
        BentContentLane.pictureScale: [1 / picture.width, 1 / picture.height],
        BentContentLane.bends: [
          first?.amount ?? 0,
          first?.depth ?? 0,
          second?.amount ?? 0,
          second?.depth ?? 0,
        ],
        BentContentLane.parting: [aberration, aberrationDepth],
        BentContentLane.pixel: [1 / devicePixelRatio],
      });
      canvas.drawRect(
        quad,
        Paint()
          ..shader = shader
          ..blendMode = blend,
      );
    }
    canvas.restore();
  }

  static const int _fieldPoints = 16000;

  // A mesh of even squares over the box, each point showing what lies deeper
  // along the gradient there. Where nothing bends it shows its own place.
  void _paintField(
    Canvas canvas,
    ui.Image image, {
    required Rect rect,
    required Rect picture,
    required PathShapeBody body,
    required LiquidGlassField field,
    required List<LiquidGlassContentBend> bends,
    required double devicePixelRatio,
  }) {
    final side = math.max<double>(
      1,
      math.sqrt(rect.width * rect.height / _fieldPoints),
    );
    final columns = (rect.width / side).ceil() + 1;
    final rows = (rect.height / side).ceil() + 1;
    final positions = Float32List(columns * rows * 2);
    final sources = Float32List(columns * rows * 2);
    final texture = rect.topLeft - picture.topLeft;
    for (var row = 0, at = 0; row < rows; row++) {
      final y = math.min(row * side, rect.height);
      for (var column = 0; column < columns; column++, at += 2) {
        final x = math.min(column * side, rect.width);
        final (distance, gx, gy, half) = field.at(x, y);
        final depth = math.max<double>(-distance, 0);
        final moved =
            math.min(
              LiquidGlassContentBend.shownDepthThrough(bends, depth),
              math.max(half, depth),
            ) -
            depth;
        final length = math.sqrt(gx * gx + gy * gy);
        final along = length > 0 ? moved / length : 0.0;
        positions[at] = rect.left + x;
        positions[at + 1] = rect.top + y;
        sources[at] = (texture.dx + x - gx * along) * devicePixelRatio;
        sources[at + 1] = (texture.dy + y - gy * along) * devicePixelRatio;
      }
    }
    final indices = Uint16List((columns - 1) * (rows - 1) * 6);
    var next = 0;
    for (var row = 0; row < rows - 1; row++) {
      for (var column = 0; column < columns - 1; column++) {
        final corner = row * columns + column;
        indices
          ..[next++] = corner
          ..[next++] = corner + 1
          ..[next++] = corner + columns
          ..[next++] = corner + 1
          ..[next++] = corner + columns + 1
          ..[next++] = corner + columns;
      }
    }
    final vertices = _vertices = ui.Vertices.raw(
      ui.VertexMode.triangles,
      positions,
      textureCoordinates: sources,
      indices: indices,
    );
    final shader = _shader = _pictureShader(image);
    canvas
      ..save()
      ..clipPath(body.path.shift(rect.topLeft))
      ..drawVertices(vertices, BlendMode.srcOver, Paint()..shader = shader)
      ..restore();
  }

  static ui.ImageShader _pictureShader(ui.Image image) => ui.ImageShader(
    image,
    TileMode.decal,
    TileMode.decal,
    Matrix4.identity().storage,
    filterQuality: FilterQuality.low,
  );

  static Rect _onPixels(Rect rect, Canvas canvas) =>
      onWholeDevicePixels(
        rect,
        Matrix4.fromFloat64List(canvas.getTransform()),
        inward: true,
      ) ??
      Rect.zero;

  /// Draws [image], which lies over [picture], as it is inside [middle],
  /// and leaves [canvas] clipped to the rest. On whole pixels the two clips
  /// split no pixel between them.
  static void _paintMiddle(
    Canvas canvas,
    ui.Image image,
    Rect picture,
    Rect middle,
  ) {
    if (middle.isEmpty) return;
    canvas
      ..save()
      ..clipRect(middle, doAntiAlias: false)
      ..drawImageRect(
        image,
        Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
        picture,
        Paint()..filterQuality = FilterQuality.low,
      )
      ..restore()
      ..clipRect(middle, clipOp: ui.ClipOp.difference, doAntiAlias: false);
  }

  /// The largest rect, centered in a box of [size] with corners of
  /// [radius], whose every point lies at least [depth] inside the box's
  /// outline; empty where that is under a tenth of the box, which a clip
  /// of its own would not repay.
  static Rect _middle(Size size, double radius, double depth) {
    final halfWidth = size.width / 2 - depth;
    final halfHeight = size.height / 2 - depth;
    if (halfWidth <= 0 || halfHeight <= 0) return Rect.zero;
    // The points that deep fill a box with corners of what is left of
    // the radius; the rect touches one of those corners.
    final round = math.max(radius - depth, 0).toDouble();
    var width = 0.0;
    var height = 0.0;
    for (var step = 0; step <= 8; step++) {
      final angle = step * math.pi / 16;
      final x = halfWidth - round + round * math.cos(angle);
      final y = halfHeight - round + round * math.sin(angle);
      if (x * y > width * height) {
        width = x;
        height = y;
      }
    }
    if (width * height * 4 < size.width * size.height / 10) return Rect.zero;
    return Rect.fromCenter(
      center: size.center(Offset.zero),
      width: width * 2,
      height: height * 2,
    );
  }

  void _paintMesh(
    Canvas canvas,
    ui.Image image, {
    required Rect rect,
    required Rect picture,
    required double radius,
    required Path clip,
    required List<LiquidGlassContentBend> bends,
    required double reach,
    required double devicePixelRatio,
  }) {
    final half = rect.shortestSide / 2;
    final depths = <double>[
      // One ring outside, so the clip and not the mesh draws the edge.
      -1,
      for (final depth in _rimDepths)
        if (depth < reach) depth,
      for (var depth = 3.0; depth < reach; depth++) depth,
      reach,
      if (reach < half) half,
    ];
    final outline = LiquidGlassOutlineRings(rect.size, radius);
    final columns = outline.columns;
    final positions = Float32List(columns * depths.length * 2);
    final sources = Float32List(columns * depths.length * 2);
    final texture = rect.topLeft - picture.topLeft;
    for (var ring = 0; ring < depths.length; ring++) {
      final depth = depths[ring];
      final shown = math.min(
        LiquidGlassContentBend.shownDepthThrough(
          bends,
          math.max<double>(depth, 0),
        ),
        half,
      );
      final first = ring * columns * 2;
      outline.moveTo(depth);
      for (var c = 0; c < columns; c++) {
        positions[first + c * 2] = rect.left + outline.x[c];
        positions[first + c * 2 + 1] = rect.top + outline.y[c];
      }
      outline.moveTo(shown);
      for (var c = 0; c < columns; c++) {
        sources[first + c * 2] = (texture.dx + outline.x[c]) * devicePixelRatio;
        sources[first + c * 2 + 1] =
            (texture.dy + outline.y[c]) * devicePixelRatio;
      }
    }
    final vertices = _vertices = ui.Vertices.raw(
      ui.VertexMode.triangles,
      positions,
      textureCoordinates: sources,
      indices: outline.indices(depths.length),
    );
    final shader = _shader = _pictureShader(image);
    canvas
      ..save()
      ..clipPath(clip);
    // The mesh reads the picture as it is from [reach] deep on, through
    // triangles a sampler need not read texel for pixel.
    _paintMiddle(
      canvas,
      image,
      picture,
      _onPixels(_middle(rect.size, radius, reach).shift(rect.topLeft), canvas),
    );
    canvas
      ..drawVertices(vertices, BlendMode.srcOver, Paint()..shader = shader)
      ..restore();
  }
}

/// A painting context outside a render tree, recording into its container
/// layer until [finish].
@internal
final class OffscreenContext extends PaintingContext {
  /// A context that records into [containerLayer].
  OffscreenContext(super.containerLayer, super.estimatedBounds);

  /// Ends the picture being recorded.
  void finish() => stopRecordingIfNeeded();
}
