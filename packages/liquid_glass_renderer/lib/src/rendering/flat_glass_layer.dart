import 'dart:ui';

import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/src/painting/glass_color_model.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_fusion.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_glow.dart';
import 'package:liquid_glass_renderer/src/rendering/appearance.dart';
import 'package:liquid_glass_renderer/src/rendering/drawn_values.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_bodies.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_glow.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_joins.dart';
import 'package:liquid_glass_renderer/src/rendering/liquid_glass_render_object.dart';
import 'package:liquid_glass_renderer/src/rendering/painted_glass_layer.dart';
import 'package:meta/meta.dart';

const double _rimWidth = 0.5;

/// What flat glass fills a body wearing [appearance] with under [system], and
/// the hairline inside its edge: the face of its look ([GlassLook.flatFace])
/// under its tint, faded by its visibility. A tint about as light as the fill
/// keeps the hairline of that, a darker one has the face's tinted one.
@internal
({Color fill, Color rim}) flatGlassColors(
  WornAppearance appearance,
  GlassSystem system,
) {
  final look = switch (appearance.colorModel) {
    WornRecipe(look: (:final look, side: _, greyTint: _)) => look,
    WornDirect(:final blursAs) => blurLookOf(blursAs),
  };
  final (:fill, :rim, :tintedRim) = look.flatFace(system);
  final tint = appearance.tint;
  Color shown(Color color) =>
      color.withValues(alpha: color.a * appearance.visibility);
  return (
    fill: shown(Color.alphaBlend(tint, fill)),
    rim: shown(
      Color.lerp(rim, tintedRim, _darkerUnder(tint, fill).clamp(0.0, 1.0))!,
    ),
  );
}

// How far [tint] darkens [fill], 1 where by half of the way from black to white
// or more: a body that light is lost on a light page without the hairline of
// its untinted fill, and a darker one parts from it by itself.
double _darkerUnder(Color tint, Color fill) {
  final ground = fill.withValues(alpha: 1);
  return 2 *
      (ground.computeLuminance() -
          Color.alphaBlend(tint, ground).computeLuminance());
}

/// The flat glass layer: each body its shapes form a fill and a hairline, and
/// their shadows. It reads nothing of what lies under it and draws with no
/// shader, so it costs what plain boxes do. A touch glow is light added to the
/// fill ([LiquidGlassGlow.lightOver]).
@internal
class RenderFlatGlassLayer extends RenderPaintedGlassLayer {
  /// Creates a flat glass layer that draws the shapes [link] gathers.
  RenderFlatGlassLayer({
    required super.devicePixelRatio,
    required super.link,
    required super.settings,
    required super.defaultAppearance,
    super.defaultShadows,
  });

  final _joins = GlassJoins();

  @override
  List<GlassJoin> get joins => _joins.all;

  @override
  @protected
  bool get readsInSlot => true;

  @override
  void onReadingAlone() {}

  @override
  double get materialOutset => 0;

  @override
  @protected
  ImageFilter? get filterOverPaint => blur > 0
      ? ImageFilter.blur(
          sigmaX: blur,
          sigmaY: blur,
          tileMode: TileMode.decal,
        )
      : null;

  @override
  @protected
  bool get paintsUnderFilter => true;

  @override
  bool drawsAlike(GlassOptics a, GlassOptics b) =>
      a.drawnSystem == b.drawnSystem;

  @override
  void reassemble() {
    _joins.clear();
    super.reassemble();
  }

  @override
  void paintGlass(PaintingContext context, Offset offset) {
    final field = this.field;
    if (field == null) {
      _joins.update(frameShapes.drawn, outset: 0);
    } else {
      _joins.clear();
    }
    GlassBodies bodiesOf({double grown = 0}) => GlassBodies(
      frameShapes.drawn,
      joins: debugPaintFlatGlassApart ? const [] : joins,
      field: field,
      grown: grown,
    );
    final bodies = bodiesOf();
    final bounds = bodies.bounds;
    if (bounds == null) {
      effectPaintBounds = Offset.zero & size;
      releaseRetainedEffectLayer();
      return;
    }
    effectPaintBounds = expandEffectBounds(bounds);
    paintRetainedEffect(context, offset, (context, offset) {
      if (recordGlassShadows(offset) case final shadows?) {
        context.addLayer(shadows);
      }
      final canvas = context.canvas
        ..save()
        ..translate(offset.dx, offset.dy);
      _paintBodies(canvas, bodies, bodiesOf(grown: -_rimWidth / 2));
      canvas.restore();
    });
  }

  void _paintBodies(Canvas canvas, GlassBodies bodies, GlassBodies edges) {
    final system = settings.drawnSystem;
    final colors = [
      for (final drawn in frameShapes.drawn)
        flatGlassColors(drawn.shape.appearance, system),
    ];
    for (final body in _bodies(bodies)) {
      bodies.fillEach(canvas, body, (place) => colors[place].fill);
      final rims = <Color, List<int>>{};
      for (final place in body) {
        (rims[colors[place].rim] ??= []).add(place);
      }
      for (final MapEntry(key: rim, value: places) in rims.entries) {
        if (rim.a == 0) continue;
        final paint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _rimWidth
          ..color = rim;
        if (rims.length == 1) {
          edges.stroke(canvas, body, paint);
          continue;
        }
        canvas
          ..save()
          ..clipPath(bodies.outlineOf(places));
        edges.stroke(canvas, body, paint);
        canvas.restore();
      }
    }
    paintFlatGlows(
      canvas,
      frameShapes.drawn,
      fills: [for (final color in colors) color.fill],
      body: field?.edge,
    );
  }

  // The drawn shapes apart by the bodies they form, in the order they paint:
  // a field's one body is drawn as its first.
  List<List<int>> _bodies(GlassBodies bodies) => field != null
      ? const [
          [0],
        ]
      : (bodies.apart(
          List.generate(frameShapes.drawn.length, (place) => place),
        )..sort((a, b) => a.first.compareTo(b.first)));
}
