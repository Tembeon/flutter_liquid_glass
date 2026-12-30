import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/painting.dart';
import 'package:liquid_glass_renderer/src/painting/glass_appearance.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_shadow.dart';
import 'package:liquid_glass_renderer/src/rendering/geometry_render_link.dart';
import 'package:liquid_glass_renderer/src/rendering/painted_glass_layer.dart';
import 'package:liquid_glass_renderer/src/widgets/glass_pixel_ratio.dart';
import 'package:meta/meta.dart';

/// A layer of glass that stands in for full glass, which [create] makes.
@internal
abstract class PaintedGlassLayer extends SingleChildRenderObjectWidget {
  const PaintedGlassLayer({
    required this.link,
    required this.settings,
    required this.lens,
    required this.blur,
    required this.defaultAppearance,
    required this.shadows,
    required this.field,
    required super.child,
    super.key,
  });

  final GeometryRenderLink link;
  final GlassOptics settings;
  final GlassOpticsLaw? lens;
  final double blur;
  final GlassAppearance defaultAppearance;
  final List<ShapeShadow> shadows;
  final LiquidGlassField? field;

  /// The render object that draws the glass at [devicePixelRatio].
  @protected
  RenderPaintedGlassLayer create(double devicePixelRatio);

  @override
  RenderObject createRenderObject(BuildContext context) =>
      create(glassDevicePixelRatioOf(context))
        ..lens = lens
        ..blur = blur
        ..field = field;

  @override
  void updateRenderObject(
    BuildContext context,
    RenderPaintedGlassLayer renderObject,
  ) {
    renderObject
      ..devicePixelRatio = glassDevicePixelRatioOf(context)
      ..link = link
      ..lens = lens
      ..blur = blur
      ..settings = settings
      ..defaultAppearance = defaultAppearance
      ..defaultShadows = shadows
      ..field = field;
  }
}
