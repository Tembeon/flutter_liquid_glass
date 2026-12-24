import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/src/painting/color_backdrop_filter.dart';
import 'package:meta/meta.dart';

/// A [BackdropFilterLayer] that reads no more of the backdrop than its clip
/// and its blur take where the engine would read all of it ([NearRead]).
@internal
class NearBackdropFilterLayer extends BackdropFilterLayer {
  /// Creates the layer.
  NearBackdropFilterLayer();

  @override
  void addToScene(ui.SceneBuilder builder) {
    final near = nearReadOf(filter!);
    if (near == null) return super.addToScene(builder);
    final (:read, :color) = near;
    engineLayer = builder.pushBackdropFilter(read, blendMode: blendMode);
    if (color != null) {
      // In place of what was read: over it, a backdrop part transparent
      // would show twice.
      builder.pushBackdropFilter(color, blendMode: BlendMode.src);
    }
    addChildrenToScene(builder);
    if (color != null) builder.pop();
    builder.pop();
  }
}
