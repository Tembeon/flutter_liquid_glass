import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:liquid_glass_renderer/src/painting/screen_place.dart';
import 'package:liquid_glass_renderer/src/rendering/filter_pass_transform.dart';
import 'package:liquid_glass_renderer/src/rendering/follower_transform.dart';
import 'package:liquid_glass_renderer/src/rendering/layer_draws.dart';
import 'package:meta/meta.dart';

/// The pixel that has the pass a layer reads its backdrop in be there, and
/// begin where [passOriginAround] says it does.
///
/// The engine begins a pass at what is drawn in it, so a read whose filter
/// counts from there needs a pixel at the pass's corner. A read that does not
/// needs one only where the engine might leave the pass out
/// ([drawPassCorner]), and has it at its own corner, where the pass grows by
/// nothing. The pixel shows nothing.
///
/// The layer adds it ([addTo]) but in two cases, in which the pass itself is
/// given it, as long as a layer in it asks. Where a clip inside the pass cuts
/// its corner off, the layer's own pixel there would hold nothing: glass in a
/// clip under a color filter, a mask or a blur read its backdrop as far off as
/// the pass began further in, up to 163 levels off (clip_under_filter_test).
/// And beside a pixel, a layer faded into the pass ([PassAround]) would no
/// longer be all that the opacity holds, which would then open a pass that
/// starts empty.
@internal
final class PassCorner {
  static final _pins = Expando<_PinnedCorner>();

  // The corners nobody asks for any more, still in their pass.
  static final _idle = <_PinnedCorner>{};

  static void _sweep() {
    if (_idle.isEmpty) return;
    for (final corner in _idle) {
      corner.leave();
    }
    _idle.clear();
  }

  ({Offset at, ui.Picture picture})? _own;
  _PinnedCorner? _pinned;

  /// Whether the layer left the tree with its pass holding the pixel
  /// ([leave]) and has not asked for it again.
  bool get isLost => _isLost;
  bool _isLost = false;

  /// Has the pass [around] a backdrop read of [layer] hold the pixel the read
  /// needs, or lets go of it: whether what [addTo] adds changed. Runs between
  /// paint and the scene.
  ///
  /// Without [countsFromPass] the read needs the pass, wherever it begins.
  bool place(
    PassAround? around,
    ContainerLayer layer,
    double devicePixelRatio, {
    required bool countsFromPass,
  }) {
    _isLost = false;
    ContainerLayer? pinned;
    ({Offset at, ui.Picture picture})? own;
    if (around
        case (
          layer: final pass,
          :final faded,
        )
        when countsFromPass || layerDraws(pass).savesClip) {
      if (faded || countsFromPass && _isCut(pass, layer, devicePixelRatio)) {
        pinned = pass;
      } else {
        own = _pixelOf(
          layer,
          pass,
          devicePixelRatio,
          atPass: countsFromPass,
        );
      }
    }
    if (!identical(pinned, _pinned?.pass)) _release();
    _sweep();
    if (pinned != null) {
      (_pinned ??= (_pins[pinned] ??= _PinnedCorner(
        pinned,
      )).._users.add(this)).place(devicePixelRatio);
    }
    if (own == _own) return false;
    _own = own;
    return true;
  }

  /// Adds the pixel where the layer draws it itself.
  void addTo(ui.SceneBuilder builder) {
    if (_own case (:final at, :final picture)?) builder.addPicture(at, picture);
  }

  // The pixel [layer] draws in [pass]: at the pass's corner, or at its own.
  static ({Offset at, ui.Picture picture})? _pixelOf(
    ContainerLayer layer,
    ContainerLayer pass,
    double devicePixelRatio, {
    required bool atPass,
  }) {
    final toLayer = invertPlane(layerToScreenNow(layer, devicePixelRatio));
    if (toLayer == null) return null;
    final corner = passOriginIn(atPass ? pass : layer, devicePixelRatio);
    return (
      at: MatrixUtils.transformPoint(toLayer, corner),
      picture: passCornerPicture(pass),
    );
  }

  // Lets go of the pass: its corner goes with the last that asks for it.
  //
  // A layer may leave while a list it is in is walked, so the corner goes as
  // the next layer asks for one, or once the frame is over.
  void _release() {
    final pinned = _pinned;
    if (pinned == null) return;
    _pinned = null;
    pinned._users.remove(this);
    if (pinned._users.isNotEmpty) return;
    if (_idle.isEmpty) {
      // After the frame: what is let go of is taken out, and shows nothing.
      SchedulerBinding.instance.addPostFrameCallback(
        (_) => _sweep(),
        debugLabel: 'PassCorner.release',
      );
    }
    _idle.add(pinned);
  }

  /// Lets go of the pass as the layer leaves the tree.
  ///
  /// It leaves also where the pass is painted again around it, which throws
  /// the corner out, and is then back with nothing in it changed: it has to
  /// ask again all the same ([isLost]).
  void leave() {
    if (_pinned != null) _isLost = true;
    _release();
  }

  // Whether a layer between [pass] and [layer] cuts off the corner the pass
  // begins at.
  static bool _isCut(
    ContainerLayer pass,
    Layer layer,
    double devicePixelRatio,
  ) {
    late final corner =
        passOriginIn(pass, devicePixelRatio) &
        Size.square(1 / devicePixelRatio);
    for (var above = layer.parent!; above != pass; above = above.parent!) {
      final cutsTo = layerDraws(above).cutsTo;
      if (cutsTo == null) continue;
      final kept = MatrixUtils.transformRect(
        layerToScreenNow(above, devicePixelRatio),
        cutsTo,
      );
      if (kept.left > corner.left ||
          kept.top > corner.top ||
          kept.right < corner.right ||
          kept.bottom < corner.bottom) {
        return true;
      }
    }
    return false;
  }
}

// The unseen pixel at the corner of [pass].
final class _PinnedCorner {
  _PinnedCorner(this.pass);

  final ContainerLayer pass;
  final _users = Set<PassCorner>.identity();
  final _layer = LayerHandle<PictureLayer>();

  void place(double devicePixelRatio) {
    // Where what it holds lies, as the layer that asks does.
    final toPass = invertPlane(
      layerToScreenNow(pass.firstChild!, devicePixelRatio),
    );
    if (toPass == null) return;
    final at = MatrixUtils.transformPoint(
      toPass,
      passOriginIn(pass, devicePixelRatio),
    );
    final held = _layer.layer;
    // A pass painted again holds what it painted alone.
    if (held?.parent == pass && held!.canvasBounds.topLeft == at) return;
    held?.remove();
    pass.append(_layer.layer = passCornerLayer(pass, at));
  }

  void leave() {
    if (_users.isNotEmpty) return;
    if (_layer.layer case final layer? when layer.parent == pass) {
      layer.remove();
    }
    _layer.layer = null;
  }
}
