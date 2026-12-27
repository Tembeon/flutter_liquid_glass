import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:liquid_glass_renderer/painting.dart';
import 'package:liquid_glass_renderer/src/painting/drawn_shape.dart';
import 'package:liquid_glass_renderer/src/painting/glass_recipe.dart';
import 'package:liquid_glass_renderer/src/painting/glass_recipe_groups.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_shadow.dart';
import 'package:liquid_glass_renderer/src/painting/rounded_superellipse_parameters.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';
import 'package:liquid_glass_renderer/src/rendering/appearance.dart';
import 'package:liquid_glass_renderer/src/rendering/drawn_values.dart';
import 'package:liquid_glass_renderer/src/rendering/fake_glass_color.dart';
import 'package:liquid_glass_renderer/src/rendering/recording_shaders.dart';
import 'package:liquid_glass_renderer/src/rendering/shader_uniforms.dart';
import 'package:meta/meta.dart';

/// How far past its shape fake glass wearing [model] in [look] draws, in
/// logical pixels: a pixel past what [outsideReachOf] gives.
double fakeGlassSurfaceOutset(FakeGlassLook look, WornColorModel model) =>
    outsideReachOf(model, look.system) + 1;

// How far past the silhouette the outer band's clip reaches: a pixel past
// the surface's own outset, which a clip wider than the band never shows.
double _bandReach(FakeGlassLook look, WornAppearance appearance) =>
    fakeGlassSurfaceOutset(look, appearance.colorModel) + 1;

final _noSuperellipse = List<double>.filled(SquircleLane.values.length, 0);

/// The tint fake glass in [look] and [appearance] lays over its backdrop,
/// faded by its visibility.
Color fakeGlassSurfaceTint(FakeGlassLook look, WornAppearance appearance) {
  final tint = fakeGlassTint(look, appearance.colorModel, appearance.tint);
  return tint.withValues(
    alpha: tint.a * appearance.visibility,
  );
}

// Fake glass without its surface program, as on the web until it has loaded:
// the tint it lays over its backdrop, inside [outline], so its first frame
// already shows its color.
void _paintTint(
  Canvas canvas,
  Path outline,
  FakeGlassLook look,
  WornAppearance appearance, {
  LeftOut leftOut = const [],
}) {
  final tint = fakeGlassSurfaceTint(look, appearance);
  if (tint.a == 0) return;
  canvas
    ..save()
    ..clipPath(outline);
  _drawQuad(
    canvas,
    outline.getBounds().inflate(1),
    Paint()..color = tint,
    leftOut: leftOut,
  );
  canvas.restore();
}

/// The channels of [color] as the shader's vec4 takes them, each rounded to
/// 8 bits as the surface was tuned with.
List<double> _color8(Color color) => [
  for (final channel in [color.r, color.g, color.b, color.a])
    (channel * 255).round().clamp(0, 255) / 255,
];

/// The outlines, in a surface's coordinates, of what others draw of it.
typedef LeftOut = List<List<Offset>>;

/// Paints a fake glass surface's body and, when the glass lights its rim, its
/// light on top, each with the next of [shaders], but for what is [leftOut].
void paintFakeGlassSurfaceWithLight(
  Canvas canvas, {
  required RecordingShaders shaders,
  required Size size,
  required LiquidShape shape,
  required FakeGlassLook look,
  required WornAppearance appearance,
  required double devicePixelRatio,
  LeftOut leftOut = const [],
}) {
  if (!shaders.ready()) {
    _paintTint(
      canvas,
      shape.getOuterPath(Offset.zero & size),
      look,
      appearance,
      leftOut: leftOut,
    );
    return;
  }
  paintFakeGlassSurface(
    canvas,
    shader: shaders.next(),
    size: size,
    shape: shape,
    look: look,
    appearance: appearance,
    devicePixelRatio: devicePixelRatio,
    leftOut: leftOut,
  );
  if (_drawsLight(look, appearance)) {
    paintFakeGlassSurface(
      canvas,
      shader: shaders.next(),
      size: size,
      shape: shape,
      look: look,
      appearance: appearance,
      devicePixelRatio: devicePixelRatio,
      pass: FakeSurfacePass.light,
      leftOut: leftOut,
    );
  }
}

/// A pass of a fake glass surface.
@internal
enum FakeSurfacePass {
  /// The face, and where the surface is not clipped to its shape, the band
  /// outside it too.
  body,

  /// The light on the rim, added over the body: the direct model's glint, an
  /// iOS 27 recipe's rim highlight.
  light,

  /// The band outside the shape alone: the direct model's contour, an iOS 27
  /// recipe's dark specular.
  outerBand,
}

/// Paints one analytic fake glass surface in [look], its widths logical
/// pixels as real glass takes them.
void paintFakeGlassSurface(
  Canvas canvas, {
  required ui.FragmentShader shader,
  required Size size,
  required LiquidShape shape,
  required FakeGlassLook look,
  required WornAppearance appearance,
  required double devicePixelRatio,
  FakeSurfacePass pass = FakeSurfacePass.body,
  LeftOut leftOut = const [],
}) {
  final pair = shape.isPair
      ? roundedSuperellipsePairParameters(
          size,
          shape.cornerRadius,
          shape.bottomCornerRadius,
        )
      : null;
  final cornerRadius = pair?.topRadius ?? shape.cornerRadius;
  var at = putFloats(shader, 0, [size.width, size.height]);
  at = putLanes(shader, at, FakeSurfaceLane.values, {
    ..._litLanes(
      look,
      appearance,
      devicePixelRatio: devicePixelRatio,
      pass: pass,
    ),
    FakeSurfaceLane.shapeType: [shape.rawType.shaderIndex],
    FakeSurfaceLane.cornerRadius: [cornerRadius],
    FakeSurfaceLane.bottomRadius: [pair?.bottomRadius ?? -1],
  });
  putFloats(shader, at, [
    ...?pair?.top.floats,
    ...?pair?.bottom.floats,
    if (pair == null) ...[
      ...shape.rawType == RawShapeType.squircle
          ? roundedSuperellipseParameters(size, cornerRadius).floats
          : _noSuperellipse,
      ..._noSuperellipse,
    ],
  ]);
  final contourOutset = fakeGlassSurfaceOutset(look, appearance.colorModel);
  final quad = shaderQuad(
    (Offset.zero & size).inflate(
      pass == FakeSurfacePass.light ? 0 : contourOutset,
    ),
    canvas,
  );
  final paint = _surfacePaint(shader, pass);
  final middle = leftOut.isEmpty && shape.rawType != RawShapeType.ellipse
      ? _middleOf(
          size,
          corner: pair == null
              ? math.min(cornerRadius, size.shortestSide / 2)
              : math.max(pair.topRadius, pair.bottomRadius),
          depth: _edgeDepth(look, appearance, pass) + 1 / devicePixelRatio,
        )
      : Rect.zero;
  if (middle.width * middle.height * devicePixelRatio * devicePixelRatio <
      _leastMiddle) {
    _drawQuad(canvas, quad, paint, leftOut: leftOut);
    return;
  }
  canvas
    ..save()
    ..clipRect(middle, clipOp: ui.ClipOp.difference, doAntiAlias: false);
  _drawQuad(canvas, quad, paint, leftOut: const []);
  canvas.restore();
  if (pass == FakeSurfacePass.light) return;
  final tint = fakeGlassSurfaceTint(look, appearance);
  if (tint.a == 0) return;
  final [r, g, b, a] = _color8(tint);
  canvas.drawRect(
    middle,
    Paint()
      ..color = Color.from(alpha: a, red: r, green: g, blue: b)
      ..isAntiAlias = false,
  );
}

// The fewest device pixels in the middle of a surface it is worth a clip and
// a rect to keep its shader off.
//
// NEAR: a guess, a control of 44 points as wide as three such.
const _leastMiddle = 16384;

// Where the ring shadow's fall ends, in its sigmas (gaussianTail in
// recipe_edges.glsl).
const double _ringEnd = 2 / 0.7071;

// How deep inside fake glass all that [pass] draws but the tint ends, in
// logical pixels.
double _edgeDepth(
  FakeGlassLook look,
  WornAppearance appearance,
  FakeSurfacePass pass,
) {
  final light = pass == FakeSurfacePass.light;
  final depth = switch (appearance.colorModel) {
    WornDirect() when light =>
      GlassRim.glintWidth * math.max(1, GlassGlint.bleedReach),
    WornDirect() => GlassRim.bevelShadowDepth + GlassRim.bevelShadowOffset,
    WornRecipe(look: final worn) => _recipeDepth(
      recipeOf(worn, look.system),
      light: light,
    ),
  };
  return math.max(depth, fakeBoxDepth);
}

double _recipeDepth(GlassRecipe recipe, {required bool light}) {
  if (light) {
    final RimHighlightRecipe(:width, :diffuseWidth) = recipe.rimHighlight;
    return math.max(width, diffuseWidth);
  }
  final ring = recipe.ringShadow;
  return math.max(
    ring.draws
        ? ring.offset + ring.strokeWidth + _ringEnd * ring.blurRadius
        : 0,
    _specularOf(recipe)?.inset ?? 0,
  );
}

// The largest of three rects whose points lie at least [depth] inside a box of
// [size] with corners rounded by [corner], or an empty one: as near the sides
// as they may be, the top and the bottom, or all four alike.
Rect _middleOf(Size size, {required double corner, required double depth}) {
  final room = math.max(corner - depth, 0);
  var largest = Rect.zero;
  for (final (double x, double y) in const <(double, double)>[
    (1, 0),
    (0, 1),
    (math.sqrt1_2, math.sqrt1_2),
  ]) {
    final dx = math.max(corner - room * x, depth);
    final dy = math.max(corner - room * y, depth);
    if (2 * dx >= size.width || 2 * dy >= size.height) continue;
    final rect = Rect.fromLTRB(dx, dy, size.width - dx, size.height - dy);
    if (rect.width * rect.height > largest.width * largest.height) {
      largest = rect;
    }
  }
  return largest;
}

// Draws [quad] with [paint], but for what is [leftOut]. What covers that
// draws the pixels, or the samples of one, whose centers lie in it, and this
// the rest: antialiased, both would cover a pixel their border crosses in
// part, and leave a line along it.
void _drawQuad(
  Canvas canvas,
  Rect quad,
  Paint paint, {
  required LeftOut leftOut,
}) {
  if (leftOut.isEmpty) {
    canvas.drawRect(quad, paint);
    return;
  }
  final path = Path()
    ..fillType = PathFillType.evenOdd
    ..addRect(quad);
  for (final outline in leftOut) {
    path.addPolygon(outline, true);
  }
  canvas
    ..save()
    ..clipRect(quad, doAntiAlias: false)
    ..drawPath(path, paint..isAntiAlias = false)
    ..restore();
}

/// Paints the fake glass body [field] describes, shaded from [nodes], its
/// FakeGlassFieldImage, in the field's coordinates: its surface and
/// glint inside the field's edge and its contour outside it,
/// each with the next of [shaders], but for what is [leftOut].
void paintFakeGlassFieldBody(
  Canvas canvas, {
  required RecordingShaders shaders,
  required ui.Image nodes,
  required LiquidGlassField field,
  required FakeGlassLook look,
  required WornAppearance appearance,
  required double devicePixelRatio,
  LeftOut leftOut = const [],
}) {
  final edge = field.edge;
  if (!shaders.ready()) {
    _paintTint(canvas, edge, look, appearance, leftOut: leftOut);
    return;
  }
  final bounds = edge.getBounds();
  Paint paintOf(FakeSurfacePass pass) => _fieldPaint(
    shaders.next(),
    nodes: nodes,
    field: field,
    look: look,
    appearance: appearance,
    devicePixelRatio: devicePixelRatio,
    pass: pass,
  );
  void draw(FakeSurfacePass pass, double outset) => _drawQuad(
    canvas,
    bounds.inflate(outset),
    paintOf(pass),
    leftOut: leftOut,
  );

  canvas
    ..save()
    ..clipPath(edge);
  draw(FakeSurfacePass.body, 1);
  if (_drawsLight(look, appearance)) draw(FakeSurfacePass.light, 1);
  canvas.restore();
  if (!fakeGlassDrawsOuterBand(look, appearance)) return;
  final reach = fakeGlassSurfaceOutset(look, appearance.colorModel);
  canvas
    ..save()
    ..clipPath(
      LiquidGlassSilhouette.path(
        edge,
      ).outside(bounds.inflate(_bandReach(look, appearance))),
    );
  if (leftOut.isEmpty) {
    canvas.drawPath(
      edge,
      paintOf(FakeSurfacePass.outerBand)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * reach,
    );
  } else {
    draw(FakeSurfacePass.outerBand, reach);
  }
  canvas.restore();
}

/// A look [paintFakeGlassJoin] mixes into a body by the share its node images
/// hold: `face` for what it lays over the backdrop, `edges` for the light it
/// adds and the band around it.
typedef FakeJoinLook = ({
  WornAppearance appearance,
  ui.Image face,
  ui.Image edges,
});

/// Paints what lies in [quad] of the fake glass body [field] describes, which
/// wears [looks] by the share each has of it, in the field's coordinates.
void paintFakeGlassJoin(
  Canvas canvas, {
  required RecordingShaders shaders,
  required LiquidGlassField field,
  required Rect quad,
  required List<FakeJoinLook> looks,
  required FakeGlassLook look,
  required double devicePixelRatio,
}) {
  if (!shaders.ready()) {
    canvas
      ..save()
      ..clipRect(quad, doAntiAlias: false);
    _paintTint(canvas, field.edge, look, looks.first.appearance);
    canvas.restore();
    return;
  }
  void draw(FakeJoinLook worn, FakeSurfacePass pass) => canvas.drawRect(
    quad,
    _fieldPaint(
      shaders.next(),
      nodes: pass == FakeSurfacePass.body ? worn.face : worn.edges,
      field: field,
      look: look,
      appearance: worn.appearance,
      devicePixelRatio: devicePixelRatio,
      pass: pass,
    )..isAntiAlias = false,
  );

  canvas
    ..save()
    ..clipPath(field.edge);
  for (final worn in looks) {
    draw(worn, FakeSurfacePass.body);
  }
  for (final worn in looks) {
    if (_drawsLight(look, worn.appearance)) draw(worn, FakeSurfacePass.light);
  }
  canvas.restore();
  final banded = [
    for (final worn in looks)
      if (fakeGlassDrawsOuterBand(look, worn.appearance)) worn,
  ];
  if (banded.isEmpty) return;
  canvas
    ..save()
    ..clipPath(
      LiquidGlassSilhouette.path(field.edge).outside(quad.inflate(1)),
    );
  for (final worn in banded) {
    draw(worn, FakeSurfacePass.outerBand);
  }
  canvas.restore();
}

Paint _fieldPaint(
  ui.FragmentShader shader, {
  required ui.Image nodes,
  required LiquidGlassField field,
  required FakeGlassLook look,
  required WornAppearance appearance,
  required double devicePixelRatio,
  required FakeSurfacePass pass,
}) {
  var at = putFloats(shader, 0, [
    nodes.width.toDouble(),
    nodes.height.toDouble(),
  ]);
  at = putLanes(shader, at, FakeSurfaceLane.values, {
    ..._litLanes(
      look,
      appearance,
      devicePixelRatio: devicePixelRatio,
      pass: pass,
    ),
    FakeSurfaceLane.shapeType: [0],
    FakeSurfaceLane.cornerRadius: [0],
    FakeSurfaceLane.bottomRadius: [-1],
  });
  putFloats(shader, at, [field.origin.dx, field.origin.dy, field.step, 0]);
  shader.setImageSampler(0, nodes, filterQuality: FilterQuality.low);
  return _surfacePaint(shader, pass);
}

Paint _surfacePaint(ui.FragmentShader shader, FakeSurfacePass pass) {
  final paint = Paint()..shader = shader;
  if (pass == FakeSurfacePass.light) {
    // Add light on top of the surface instead of replacing it. A translucent
    // fake glass surface can then exceed its premultiplied face (and SDR white
    // on an extended-range target) without raising the surface's alpha.
    paint.blendMode = BlendMode.plus;
  }
  return paint;
}

/// Whether fake glass in [look] and [appearance] draws a light pass: the
/// glint of direct glass, the rim highlight of an iOS 27 recipe.
bool _drawsLight(FakeGlassLook look, WornAppearance appearance) {
  if (!appearance.shows) return false;
  return switch (appearance.colorModel) {
    WornRecipe(look: final worn) => recipeOf(
      worn,
      look.system,
    ).rimHighlight.draws,
    WornDirect(:final rim) => rim.glintStrength > 0,
  };
}

/// Whether fake glass in [look] and [appearance] draws a band outside its
/// shape: the contour of direct glass, the dark specular of an iOS 27
/// recipe.
bool fakeGlassDrawsOuterBand(FakeGlassLook look, WornAppearance appearance) =>
    switch (appearance.colorModel) {
      WornRecipe(look: final worn) =>
        _specularOf(recipeOf(worn, look.system)) != null,
      WornDirect(:final rim) => rim.contourWidth > 0,
    };

// Fake glass lays the dark specular over what lies outside it as black of
// the strength its color bias takes away, so a band that keeps or lifts the
// color it covers draws nothing here.
DarkSpecularRecipe? _specularOf(GlassRecipe recipe) {
  final specular = recipe.darkSpecular;
  return specular.draws && specular.colorBias < 0 ? specular : null;
}

Map<FakeSurfaceLane, List<double>> _litLanes(
  FakeGlassLook look,
  WornAppearance appearance, {
  required double devicePixelRatio,
  required FakeSurfacePass pass,
}) {
  final visibility = appearance.visibility;
  final (rim, worn) = switch (appearance.colorModel) {
    WornDirect(:final rim) => (rim, null),
    WornRecipe(:final look) => (DirectRim.none, look),
  };
  final recipe = worn == null ? null : recipeOf(worn, look.system);
  final faceEmission = recipe?.face.fill ?? const Color(0x00000000);
  final directVisibility = recipe == null ? visibility : 0.0;
  final specular = recipe == null ? null : _specularOf(recipe);
  final edges = worn == null
      ? null
      : recipeLanes(
          worn,
          system: look.system,
          devicePixelRatio: 1,
        );
  List<double> edge(RecipeLane lane, {double scale = 1}) {
    if (edges == null) return List.filled(lane.width, 0);
    final at = laneOffset(RecipeLane.values, lane);
    return [for (var i = 0; i < lane.width; i++) edges[at + i] * scale];
  }

  return {
    FakeSurfaceLane.tint: _color8(fakeGlassSurfaceTint(look, appearance)),
    FakeSurfaceLane.glintStrength: [rim.glintStrength * directVisibility],
    FakeSurfaceLane.contourStrength: [rim.contourStrength * directVisibility],
    FakeSurfaceLane.contourWidth: [rim.contourWidth],
    FakeSurfaceLane.contourDirectionality: [rim.contourDirectionality],
    FakeSurfaceLane.bevelShadowStrength: [
      rim.bevelShadowStrength * directVisibility,
    ],
    FakeSurfaceLane.pixelSize: [1 / math.max(devicePixelRatio, 0.01)],
    FakeSurfaceLane.outerBandOnly: [
      if (pass == FakeSurfacePass.outerBand) 1 else 0,
    ],
    FakeSurfaceLane.faceEmission: [
      faceEmission.r * faceEmission.a * visibility,
      faceEmission.g * faceEmission.a * visibility,
      faceEmission.b * faceEmission.a * visibility,
    ],
    FakeSurfaceLane.lightOnly: [if (pass == FakeSurfacePass.light) 1 else 0],
    FakeSurfaceLane.highlightOpacity: edge(
      RecipeLane.highlightOpacity,
      scale: visibility,
    ),
    FakeSurfaceLane.highlightWidth: edge(RecipeLane.highlightWidth),
    FakeSurfaceLane.highlightDiffuseWidth: edge(
      RecipeLane.highlightDiffuseWidth,
    ),
    FakeSurfaceLane.highlightSpread: edge(RecipeLane.highlightSpread),
    FakeSurfaceLane.highlightDiffuseBias: edge(RecipeLane.highlightDiffuseBias),
    FakeSurfaceLane.highlightCurvature: edge(RecipeLane.highlightCurvature),
    FakeSurfaceLane.highlightLift: [
      if (recipe == null) 0 else fakeGlassHighlightLift(recipe),
    ],
    FakeSurfaceLane.ringOpacity: edge(
      RecipeLane.ringOpacity,
      scale: visibility,
    ),
    FakeSurfaceLane.ringOffset: edge(RecipeLane.ringOffset),
    FakeSurfaceLane.ringStroke: edge(RecipeLane.ringStroke),
    FakeSurfaceLane.ringInverseRadius: edge(RecipeLane.ringInverseRadius),
    FakeSurfaceLane.specularStrength: [
      if (specular == null) 0 else -specular.colorBias * visibility,
    ],
    FakeSurfaceLane.specularWidth: edge(RecipeLane.specularWidth),
    FakeSurfaceLane.specularSpread: edge(RecipeLane.specularSpread),
    FakeSurfaceLane.specularBias: edge(RecipeLane.specularBias),
    FakeSurfaceLane.specularInset: edge(RecipeLane.specularInset),
  };
}
