import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/src/rendering/layer_draws.dart';
import 'package:meta/meta.dart';

/// Stands between an idle backdrop filter ([isIdleBackdropFilter]) that holds
/// glass and its parent, and draws what the filter holds in its place.
///
/// The layer stays until its parent paints again, and adds a filter that is
/// idle no more as it is.
@internal
final class IdleBackdropFilterLayer extends ContainerLayer {
  IdleBackdropFilterLayer._();

  /// Has each idle backdrop filter above [layer] draw what it holds alone.
  /// Runs between paint and the scene.
  static void standInAbove(Layer layer) {
    for (var above = layer.parent; above != null; above = above.parent) {
      if (isIdleBackdropFilter(above) &&
          above.parent is! IdleBackdropFilterLayer) {
        putAround(above, IdleBackdropFilterLayer._());
      }
    }
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    if (firstChild case final ContainerLayer filter
        when isIdleBackdropFilter(filter)) {
      filter.addChildrenToScene(builder);
    } else {
      addChildrenToScene(builder);
    }
  }
}

/// Puts [around] in the place of [layer] under its parent, and [layer] in it.
@internal
void putAround(ContainerLayer layer, ContainerLayer around) {
  final parent = layer.parent!;
  // A parent only appends, and a layer no handle holds goes as it is removed.
  final moved = [
    for (Layer? at = layer; at != null; at = at.nextSibling)
      LayerHandle<Layer>(at),
  ];
  for (final handle in moved) {
    handle.layer!.remove();
  }
  parent.append(around..append(layer));
  for (final handle in moved.skip(1)) {
    parent.append(handle.layer!);
  }
  for (final handle in moved) {
    handle.layer = null;
  }
}
