import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/src/painting/view_pixels.dart';
import 'package:liquid_glass_renderer/src/rendering/filter_pass_transform.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_site.dart';
import 'package:liquid_glass_renderer/src/rendering/layer_draws.dart';
import 'package:liquid_glass_renderer/src/rendering/opacity_pass_seed.dart';
import 'package:meta/meta.dart';

/// Holds all that a fade holds where a backdrop read is not alone in it, and
/// has that start on what lies under the fade.
///
/// The engine draws such a fade into a pass of its own, which starts empty: a
/// filter beside a label, or two buttons that fade in together, found nothing
/// to blur. With one layer in it that takes the opacity on itself, the fade
/// opens none. Glass alone in its fade lies in such a layer anyway
/// ([OpacityPassSeed]).
///
/// It goes as the fade's content paints again, and adds what it holds alone
/// while nothing in it reads its backdrop.
@internal
final class FadeSeedLayer extends OpacitySeedLayer {
  FadeSeedLayer._();

  /// Whether the layer it is in is part way through a fade: a whole one opens
  /// no pass, and leaves none to seed.
  bool get fades {
    final around = parent;
    return around != null && _isPartWay(layerDraws(around));
  }

  static bool _isPartWay(LayerDraws draws) => draws.fades && draws.alpha != 0;

  static FadeSeedLayer _putIn(ContainerLayer fade) {
    final seed = FadeSeedLayer._();
    // A layer no handle holds is disposed as it is removed.
    final held = [
      for (var at = fade.firstChild; at != null; at = at.nextSibling)
        LayerHandle<Layer>(at),
    ];
    for (final handle in held) {
      seed.append(handle.layer!..remove());
      handle.layer = null;
    }
    fade.append(seed);
    return seed;
  }

  void _seed(double devicePixelRatio, {required bool seeds}) {
    this
      ..seeded = seeds
      ..holdsClips = seeds
      ..placeCorner(
        seeds ? passAround(this) : null,
        devicePixelRatio,
        countsFromPass: false,
      );
  }

  bool _isDisposed = false;

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}

/// The fades that have to start on what lies under them for [reader] to read
/// its backdrop there, from the innermost out: each one that holds more than
/// the read, or the [FadeSeedLayer] that stands in it.
@internal
Iterable<ContainerLayer> fadesToSeed(Layer reader) sync* {
  for (
    var around = passAround(reader);
    around != null;
    around = passAround(around.layer)
  ) {
    final pass = around.layer;
    final draws = layerDraws(pass);
    if (pass is FadeSeedLayer) {
      yield pass;
    } else if (draws.fades) {
      if (draws.alpha == 0) return;
      yield pass;
    } else if (!draws.readsBackdrop && !draws.seedsReads) {
      return;
    }
  }
}

/// The fades of one view that backdrop reads share with other content, which
/// start on what lies under them ([FadeSeedLayer]).
@internal
final class FadeSeeds {
  Set<FadeSeedLayer> _seeding = {};

  /// Has each fade around what [sites] read of the backdrop start on it, and no
  /// other. Runs once the frame's plan says which of them read theirs, before
  /// the update pass.
  void place(Iterable<FrameSite> sites, ViewPixels view) {
    final seeds = <FadeSeedLayer>{};
    final put = <FadeSeedLayer>{};
    final moved = <FrameSite>{};
    for (final site in sites) {
      final reader = site.reader;
      if (reader == null) continue;
      for (final fade in fadesToSeed(reader)) {
        if (fade is FadeSeedLayer) {
          seeds.add(fade);
          if (put.contains(fade)) moved.add(site);
        } else {
          final seed = FadeSeedLayer._putIn(fade);
          seeds.add(seed);
          put.add(seed);
          moved.add(site);
        }
      }
    }
    // They took the fade for the pass their read runs in, or seeded it alone.
    for (final site in moved) {
      site
        ..prepare(view)
        ..endFrame();
    }
    final dpr = view.devicePixelRatio;
    for (final seed in _seeding) {
      if (!seed._isDisposed && !seeds.contains(seed)) {
        seed._seed(dpr, seeds: false);
      }
    }
    for (final seed in seeds) {
      seed._seed(dpr, seeds: true);
    }
    _seeding = seeds;
  }
}
