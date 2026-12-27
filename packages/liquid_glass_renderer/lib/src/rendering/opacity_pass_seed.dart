import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/src/rendering/fade_seed_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/filter_pass_transform.dart';
import 'package:liquid_glass_renderer/src/rendering/follower_transform.dart';
import 'package:liquid_glass_renderer/src/rendering/full_glass.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_blur.dart';
import 'package:liquid_glass_renderer/src/rendering/held_clips.dart';
import 'package:liquid_glass_renderer/src/rendering/idle_backdrop_filter_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/layer_draws.dart';
import 'package:liquid_glass_renderer/src/rendering/pass_corner.dart';

/// Lets glass inside a fractional `Opacity` or `FadeTransition` read what
/// lies under the fade.
///
/// The engine draws a fade's content into a pass of its own, which starts
/// transparent, unless that content is one layer that takes the fade's
/// opacity itself. The seed is such a layer around the glass, an identity
/// backdrop filter: the engine draws it with the fade's opacity over the
/// real backdrop, so the glass inside blurs and refracts what is actually
/// behind it. A fade that holds more than this glass gets its pass all the
/// same, and is seeded around all it holds ([FadeSeedLayer]).
///
/// The seed and the glass read a backdrop of their own each: the glass reads
/// what the seed drew, in the pass it lies in. A backdrop shared by the two
/// would be the page's, which Impeller lays from the corner of the glass's
/// pass and not from the page's.
///
/// Where the opacity itself starts on its backdrop ([debugSeedsOpacities])
/// the glass finds it there, and nothing is seeded here.
@internal
class OpacityPassSeed {
  final _layer = LayerHandle<OpacitySeedLayer>();

  /// The layer the owner paints in ([paint]), or null before it painted.
  Layer? get layer => _layer.layer;

  /// Whether the owner paints inside a fractional opacity, and so in a pass
  /// that a backdrop read needs seeded, also while [suppressed] leaves it
  /// unseeded.
  bool get insideOpacityPass => _insideOpacityPass || _insideSeededFade;
  bool _insideOpacityPass = false;

  // Whether the fade around the owner is seeded as a whole ([FadeSeedLayer]).
  bool _insideSeededFade = false;

  bool get _seeds => _insideOpacityPass && !_suppressed && !debugSeedsOpacities;

  /// Where on the screen, in logical pixels, the pass begins that the
  /// owner's backdrop reads run in: the one the seed opens, also while
  /// [suppressed] leaves it unseeded, or the one around the owner. What
  /// paints above the owner's repaint boundary counts once the layers of the
  /// frame are together, after paint.
  Offset passOriginAt(double devicePixelRatio) => switch (_layer.layer) {
    null => Offset.zero,
    final seed when _insideOpacityPass => passOriginIn(seed, devicePixelRatio),
    final seed => passOriginAround(seed, devicePixelRatio),
  };

  /// Leaves the pass unseeded while the owner reads no backdrop.
  bool get suppressed => _suppressed;
  bool _suppressed = false;
  set suppressed(bool value) {
    if (value == _suppressed) return;
    _suppressed = value;
    _layer.layer
      ?..seeded = _seeds
      ..holdsClips = !value;
  }

  /// Paints [painter] inside the seed layer, which seeds only while
  /// [syncOpacityPass] finds a fractional opacity above.
  void paint(
    PaintingContext context,
    Offset offset,
    PaintingContextCallback painter,
  ) {
    final layer = _layer.layer ??= OpacitySeedLayer();
    context.pushLayer(layer, painter, offset);
  }

  /// Runs while the frame is planned, once its layers are together and before
  /// the update pass.
  ///
  /// Seeds iff a layer between the owner's and the nearest enclosing glass,
  /// backdrop filter of the app's or fade that is seeded as a whole
  /// ([FadeSeedLayer]) has a fractional opacity and none is fully
  /// transparent, whatever pushed it: an opacity widget, a sliver's, or a
  /// render object's own [PaintingContext.pushOpacity], or a layer of a type
  /// registered as one that fades ([layerDraws]).
  ///
  /// Where the glass reads its backdrop in a pass it does not seed, it has the
  /// pass begin where [passOriginAt] says it does; where it seeds one, that the
  /// engine opens the pass around it ([passCornerIn]).
  void syncOpacityPass(double devicePixelRatio) {
    final layer = _layer.layer;
    if (layer == null) return;
    var fractional = false;
    var blocked = false;
    var seededAround = false;
    // Glass nearby shares its path up, and a scroll polls all of it.
    final memo = FrameAncestors.current;
    List<Layer>? opaque;
    // Enclosing glass lies in a seed of its own, a backdrop filter as well.
    for (
      var above = layer.parent;
      above != null &&
          (above is! BackdropFilterLayer ||
              isIdleBackdropFilter(above) ||
              above is FadeSeedLayer);
      above = above.parent
    ) {
      if (above is FadeSeedLayer) {
        if (!above.fades) continue;
        seededAround = true;
        opaque?.clear();
        break;
      }
      final LayerDraws(:alpha) = layerDraws(above);
      if (alpha < 255) {
        if (alpha == 0) {
          blocked = true;
          break;
        }
        fractional = true;
        opaque?.clear();
      }
      if (memo != null && above is OffsetLayer) {
        if (memo.opaqueAbove(above)) break;
        (opaque ??= []).add(above);
      }
    }
    if (memo != null && opaque != null && !blocked) {
      opaque.forEach(memo.noteOpaqueAbove);
    }
    _insideOpacityPass = fractional && !blocked;
    _insideSeededFade = seededAround;
    layer
      ..seeded = _seeds
      ..holdsClips = !_suppressed;
    placePassCorner(devicePixelRatio);
  }

  /// Has the pass the glass reads its backdrop in begin where [passOriginAt]
  /// says it does, or leaves the pass as it is while the glass reads none.
  ///
  /// The frame's plan, made after [syncOpacityPass], may take the glass from
  /// one to the other.
  void placePassCorner(double devicePixelRatio) {
    final layer = _layer.layer;
    if (layer == null) return;
    layer.placeCorner(
      _suppressed ? null : passAround(layer),
      devicePixelRatio,
      countsFromPass: !_insideOpacityPass,
    );
  }

  /// Whether the pass the glass reads its backdrop in was painted again since
  /// [syncOpacityPass] had it begin where it says, and may begin elsewhere.
  bool get lostPass => _layer.layer?.lostPin ?? false;

  /// Releases the retained seed layer.
  void dispose() => _layer.layer = null;
}

/// The layer around a glass's layers that seeds a fractional opacity pass
/// ([OpacityPassSeed]) and, while the glass reads its backdrop, adds the
/// shaped clips above it again around all the glass draws ([HeldClip]): its
/// read, and what it draws after the read restarts the pass. A
/// [HeldClipsLayer] does around what others draw after it.
@internal
class OpacitySeedLayer extends BackdropFilterLayer {
  /// Creates a layer that seeds nothing yet.
  OpacitySeedLayer() : super(filter: identityColorFilter);

  bool _seeded = false;

  /// Whether what it holds is drawn in a pass that starts on the backdrop.
  bool get seeded => _seeded;
  set seeded(bool value) {
    if (value == _seeded) return;
    _seeded = value;
    markNeedsAddToScene();
  }

  /// Whether the glass inside reads its backdrop, and the shaped clips above
  /// are added again around it.
  bool get holdsClips => _holdsClips;
  bool _holdsClips = false;
  set holdsClips(bool value) {
    if (value == _holdsClips) return;
    _holdsClips = value;
    markNeedsAddToScene();
  }

  // The pixel this layer adds to the pass the glass reads its backdrop in.
  PassCorner? _passCorner;
  final _pin = PassCornerPin();

  /// Has the pass [around] the glass be there and, where the glass
  /// [countsFromPass], begin where it has to ([passCornerIn], [PassCornerPin]).
  /// Null where it reads no backdrop, or reads it in the screen's own pass.
  void placeCorner(
    PassAround? around,
    double devicePixelRatio, {
    required bool countsFromPass,
  }) {
    _pin.pin(around, this, devicePixelRatio, countsFromPass: countsFromPass);
    final corner = around == null
        ? null
        : passCornerIn(
            around,
            this,
            devicePixelRatio,
            countsFromPass: countsFromPass,
          );
    if (corner == _passCorner) return;
    _passCorner = corner;
    markNeedsAddToScene();
  }

  /// Whether the pass was painted again since [placeCorner] had it begin there.
  bool get lostPin => _pin.isLost;

  @override
  void detach() {
    _pin.leave();
    super.detach();
  }

  List<HeldClip> _held = const [];

  @override
  void updateSubtreeNeedsAddToScene() {
    final held = _holdsClips
        ? heldClipsAround(this, parent)
        : const <HeldClip>[];
    if (!listEquals(held, _held)) {
      _held = held;
      markNeedsAddToScene();
    }
    if (held.isNotEmpty) HeldClipsLayer.standAfter(this);
    super.updateSubtreeNeedsAddToScene();
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    if (_passCorner case final corner?) {
      builder.addPicture(corner.at, corner.picture);
    }
    final (:pushed, :outermost) = pushHeldClips(builder, _held);
    if (_seeded) {
      // The filter's add takes the engine layer as its own to update.
      if (engineLayer is! ui.BackdropFilterEngineLayer?) engineLayer = null;
      super.addToScene(builder);
    } else {
      // Drop the native pass, but keep the retained children.
      engineLayer = null;
      addChildrenToScene(builder);
    }
    for (var i = 0; i < pushed; i++) {
      builder.pop();
    }
    if (outermost != null) engineLayer = outermost;
  }
}

/// Whether an opacity over glass starts on a copy of what lies under it
/// ([SeededOpacityLayer]): on Skia, which the web draws with. On Impeller an
/// `OpacityPassSeed` or a copy reads past the opacity by itself.
@internal
bool debugSeedsOpacities = !FullGlass.shaderFilters;

/// Stands between an [OpacityLayer] that holds glass and its parent, and
/// draws the opacity in its place.
///
/// The web's engine draws an opacity into a pass of its own, which starts
/// transparent, so glass in it finds nothing to blur: it would show its
/// surface alone over the sharp page, and its body all at once when the fade
/// ends. The pass this layer opens starts on a copy of what lies under it,
/// and keeps the opacity's share of all it holds: the same as an opacity
/// where what lies under is opaque.
///
/// The layer stays while its opacity does, and adds the opacity as it is
/// where that is whole or nothing in it reads its backdrop.
@internal
final class SeededOpacityLayer extends ContainerLayer {
  SeededOpacityLayer._();

  ui.Picture? _erase;
  int? _erases;

  /// Has each opacity above [layer] that is part way start on its backdrop.
  /// Runs between paint and the scene, which a paint above an opacity takes
  /// this layer out for.
  static void seedAbove(Layer layer) {
    for (var above = layer.parent; above != null; above = above.parent) {
      if (above.runtimeType != OpacityLayer) continue;
      final fade = above as OpacityLayer;
      final parent = fade.parent;
      if (parent == null || parent is SeededOpacityLayer || !_isPart(fade)) {
        continue;
      }
      putAround(fade, SeededOpacityLayer._());
    }
  }

  static bool _isPart(OpacityLayer fade) => switch (fade.alpha) {
    null || 0 || 255 => false,
    _ => true,
  };

  // Whether something under [layer] reads its backdrop, and nothing is a
  // platform view, which only the engine's own opacity fades.
  static bool _needsSeed(ContainerLayer layer) {
    var reads = false;
    bool walk(ContainerLayer layer) {
      for (var at = layer.firstChild; at != null; at = at.nextSibling) {
        if (at is PlatformViewLayer) return false;
        reads = reads || layerDraws(at).readsBackdrop;
        if (at is ContainerLayer && !walk(at)) return false;
      }
      return true;
    }

    return walk(layer) && reads;
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    final fade = firstChild;
    if (fade is! OpacityLayer || !_isPart(fade) || !_needsSeed(fade)) {
      _dropErase();
      addChildrenToScene(builder);
      return;
    }
    final alpha = fade.alpha!;
    final offset = fade.offset;
    builder
      ..pushBackdropFilter(passSeedFilter)
      ..pushOffset(offset.dx, offset.dy);
    fade.addChildrenToScene(builder);
    // Kept until the next one: the web draws the scene's own picture.
    if (alpha != _erases) {
      _dropErase();
      _erase = _recordErase(alpha);
      _erases = alpha;
    }
    builder
      ..pop()
      ..addPicture(Offset.zero, _erase!)
      ..pop();
  }

  static ui.Picture _recordErase(int alpha) {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(
      Color.fromARGB(255 - alpha, 0, 0, 0),
      BlendMode.dstOut,
    );
    return recorder.endRecording();
  }

  void _dropErase() {
    _erase?.dispose();
    _erase = null;
    _erases = null;
  }

  @override
  void dispose() {
    _dropErase();
    super.dispose();
  }
}

/// Whether something under [layer] reads the backdrop: a backdrop filter of
/// the app's, or glass or a filter of the package's that reads its own.
@internal
bool readsBackdropUnder(ContainerLayer layer) {
  for (var at = layer.firstChild; at != null; at = at.nextSibling) {
    if (layerDraws(at).readsBackdrop ||
        at is ContainerLayer && readsBackdropUnder(at)) {
      return true;
    }
  }
  return false;
}
