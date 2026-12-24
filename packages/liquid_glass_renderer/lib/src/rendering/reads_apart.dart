import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/src/rendering/backdrop_filter_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/opacity_pass_seed.dart';

/// Whether every read takes a backdrop of its own, whatever [BackdropKey] it
/// has: on the web, whose engine drops the key. A frame's plan then decides
/// nothing, as no copy is read there either.
@internal
bool debugReadsApart = kIsWeb;

/// Whether something under [layer] reads the backdrop: a backdrop filter of
/// the app's, or glass or a filter of the package's that reads its own.
@internal
bool readsBackdropUnder(ContainerLayer layer) {
  for (var at = layer.firstChild; at != null; at = at.nextSibling) {
    if (readsBackdropAt(at) || at is ContainerLayer && readsBackdropUnder(at)) {
      return true;
    }
  }
  return false;
}

/// Whether [layer] itself reads the backdrop.
@internal
bool readsBackdropAt(Layer layer) => switch (layer) {
  OpacitySeedLayer(:final seeded) => seeded,
  BackdropFilterLayer() => true,
  LiquidGlassBackdropFilterLayer(:final drawsInOwnPass) => drawsInOwnPass,
  _ => false,
};
