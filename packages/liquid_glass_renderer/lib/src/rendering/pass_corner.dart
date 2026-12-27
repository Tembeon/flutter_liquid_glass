import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:liquid_glass_renderer/src/painting/screen_place.dart';
import 'package:liquid_glass_renderer/src/rendering/filter_pass_transform.dart';
import 'package:liquid_glass_renderer/src/rendering/follower_transform.dart';
import 'package:liquid_glass_renderer/src/rendering/layer_draws.dart';
import 'package:meta/meta.dart';

/// Has the pass that a layer reads its backdrop in begin where
/// [passOriginAround] says it does, where a clip inside the pass keeps the
/// layer from drawing at its corner itself ([passCornerAround]).
///
/// The engine begins a pass at what is drawn in it. Cut off by the clip, the
/// layer's own pixel at the corner held nothing there: glass in a clip under a
/// color filter, a mask or a blur read its backdrop as far off as the pass
/// began further in, up to 163 levels off (clip_under_filter_test). So the
/// pass itself is given that pixel, as long as a layer in it asks.
@internal
final class PassCornerPin {
  static final _corners = Expando<_PassCorner>();

  // The corners nobody asks for any more, still in their pass.
  static final _idle = <_PassCorner>{};

  static void _sweep() {
    if (_idle.isEmpty) return;
    for (final corner in _idle) {
      corner.leave();
    }
    _idle.clear();
  }

  _PassCorner? _pinned;

  /// Whether the layer left the tree with its pass pinned ([leave]) and has
  /// not asked for the pin again.
  bool get isLost => _isLost;
  bool _isLost = false;

  /// Pins the pass that [layer] reads its backdrop in where it needs it, or
  /// lets go of it. Runs between paint and the scene.
  void pin(Layer layer, double devicePixelRatio) {
    _isLost = false;
    final pass = _cutPassAround(layer, devicePixelRatio);
    if (!identical(pass, _pinned?.pass)) release();
    _sweep();
    if (pass == null) return;
    (_pinned ??= (_corners[pass] ??= _PassCorner(
      pass,
    )).._users.add(this)).place(devicePixelRatio);
  }

  /// Lets go of the pass: its corner goes with the last that asks for it.
  ///
  /// A layer may leave while a list it is in is walked, so the corner goes as
  /// the next layer asks for one, or once the frame is over.
  void release() {
    _isLost = false;
    final pinned = _pinned;
    if (pinned == null) return;
    _pinned = null;
    pinned._users.remove(this);
    if (pinned._users.isNotEmpty) return;
    if (_idle.isEmpty) {
      // After the frame: what is let go of is taken out, and shows nothing.
      SchedulerBinding.instance.addPostFrameCallback(
        (_) => _sweep(),
        debugLabel: 'PassCornerPin.release',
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
    final lost = _isLost || _pinned != null;
    release();
    _isLost = lost;
  }

  // The pass [layer] reads its backdrop in, where a layer between the two cuts
  // off the corner the pass begins at.
  static ContainerLayer? _cutPassAround(Layer layer, double devicePixelRatio) {
    List<ContainerLayer>? clips;
    for (var above = layer.parent; above != null; above = above.parent) {
      final draws = layerDraws(above);
      if (draws.opensPass) {
        if (clips == null) return null;
        final corner =
            passOriginIn(above, devicePixelRatio) &
            Size.square(1 / devicePixelRatio);
        final cuts = clips.any((clip) {
          final kept = MatrixUtils.transformRect(
            layerToScreenNow(clip, devicePixelRatio),
            layerDraws(clip).cutsTo!,
          );
          return kept.left > corner.left ||
              kept.top > corner.top ||
              kept.right < corner.right ||
              kept.bottom < corner.bottom;
        });
        return cuts ? above : null;
      }
      if (draws.cutsTo != null) (clips ??= []).add(above);
    }
    return null;
  }
}

// The unseen pixel at the corner of [pass].
final class _PassCorner {
  _PassCorner(this.pass);

  final ContainerLayer pass;
  final _users = Set<PassCornerPin>.identity();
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
    final bounds = at & const Size.square(1);
    final held = _layer.layer;
    // A pass painted again holds what it painted alone.
    if (held?.parent == pass && held!.canvasBounds == bounds) return;
    held?.remove();
    pass.append(
      _layer.layer = PictureLayer(bounds)..picture = drawPassCorner(pass, at),
    );
  }

  void leave() {
    if (_users.isNotEmpty) return;
    if (_layer.layer case final layer? when layer.parent == pass) {
      layer.remove();
    }
    _layer.layer = null;
  }
}
