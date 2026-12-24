import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:liquid_glass_renderer/src/painting/color_backdrop_filter.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_backdrop_effect.dart';
import 'package:meta/meta.dart';

/// What a glass's frost blur reads past the backdrop's edge.
@internal
const glassBlurTileMode = TileMode.mirror;

/// The glass's backdrop filter: its frost blur by [sigma], in the pixels
/// the filter draws into, then the glass's [shader]; the shader alone where
/// it does not blur.
@internal
ui.ImageFilter glassBackdropFilter(ui.ImageFilter shader, double sigma) =>
    sigma > 0
    ? ui.ImageFilter.compose(
        inner: ui.ImageFilter.blur(
          sigmaX: sigma,
          sigmaY: sigma,
          tileMode: glassBlurTileMode,
        ),
        outer: shader,
      )
    : shader;

/// Has [builder] open a pass that starts on the backdrop as it is.
@internal
void pushSeededPass(ui.SceneBuilder builder) => builder.pushBackdropFilter(
  nearReadOf(identityColorFilter)?.read ?? identityColorFilter,
);

/// A filter that leaves what it filters as it is.
@internal
final ui.ImageFilter identityColorFilter = colorBackdropFilter(
  const ui.ColorFilter.matrix(identityColorMatrix),
);
