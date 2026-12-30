import 'package:liquid_glass_renderer/src/rendering/consolidated_fake_glass_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/painted_glass_layer.dart';
import 'package:liquid_glass_renderer/src/widgets/painted_glass_layer.dart';
import 'package:meta/meta.dart';

/// A layer that draws its shapes as fake glass.
@internal
class ConsolidatedFakeGlassLayer extends PaintedGlassLayer {
  const ConsolidatedFakeGlassLayer({
    required super.link,
    required super.settings,
    required super.lens,
    required super.blur,
    required super.defaultAppearance,
    required super.shadows,
    required super.field,
    required super.child,
    super.key,
  });

  @override
  RenderPaintedGlassLayer create(double devicePixelRatio) =>
      RenderConsolidatedFakeGlassLayer(
        devicePixelRatio: devicePixelRatio,
        link: link,
        settings: settings,
        defaultAppearance: defaultAppearance,
        defaultShadows: shadows,
      );
}
