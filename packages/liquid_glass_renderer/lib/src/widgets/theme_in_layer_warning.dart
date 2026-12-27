import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_theme_data.dart';
import 'package:liquid_glass_renderer/src/rendering/debug_built_by.dart';
import 'package:liquid_glass_renderer/src/widgets/liquid_glass_layer.dart';
import 'package:liquid_glass_renderer/src/widgets/liquid_glass_theme.dart';

/// Names, once and in debug builds, the theme nearest to a shape at [context]
/// that asks for other glass than the shape's layer draws: a layer draws all
/// of its glass under the theme above it, so one below it changes nothing.
///
/// [context] does not rebuild when either changes.
@internal
void debugWarnThemeInLayer(BuildContext context) {
  if (!kDebugMode) return;
  final near = context
      .getElementForInheritedWidgetOfExactType<LiquidGlassTheme>();
  final layer = context.getInheritedWidgetOfExactType<LayerGlass>();
  if (near == null || layer == null || _named[near] != null) return;
  final differ = _differences(
    (near.widget as LiquidGlassTheme).data,
    layer.theme,
  );
  if (differ.isEmpty) return;
  _named[near] = true;
  debugPrint(
    'liquid_glass_renderer: a LiquidGlassTheme between a LiquidGlassLayer and '
    'its LiquidGlass changes nothing, because a layer draws all of its glass '
    'under the theme above it: it asks for ${differ.join(', ')}. Put the theme '
    'above the layer, or give this glass a layer of its own inside the theme. '
    'The glass is in ${debugBuiltBy(DebugCreator(context as Element))}.',
  );
}

final _named = Expando<bool>('themes named');

// What [given] asks for and glass under [drawn] is not. What it leaves to the
// platform it does not ask for.
List<String> _differences(
  LiquidGlassThemeData given,
  LiquidGlassThemeData drawn,
) => [
  for (final (name, wanted, shown) in [
    ('brightness', given.brightness?.name, drawn.brightness?.name),
    ('highContrast', given.highContrast, drawn.highContrast),
    ('sliderPosition', given.sliderPosition, drawn.sliderPosition),
    ('reduceTransparency', given.reduceTransparency, drawn.reduceTransparency),
    ('reduceMotion', given.reduceMotion, drawn.reduceMotion),
    (
      'prefersReducedResourceUsage',
      given.prefersReducedResourceUsage,
      drawn.prefersReducedResourceUsage,
    ),
    ('fallback', given.fallback.name, drawn.fallback.name),
  ])
    if (wanted != null && wanted != shown) '$name $wanted, not $shown',
];
