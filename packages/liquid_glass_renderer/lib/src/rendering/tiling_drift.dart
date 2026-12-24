import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:liquid_glass_renderer/painting.dart';
import 'package:liquid_glass_renderer/src/painting/rects.dart';
import 'package:liquid_glass_renderer/src/painting/view_pixels.dart';
import 'package:liquid_glass_renderer/src/rendering/geometry_tiling.dart';
import 'package:liquid_glass_renderer/src/rendering/shape_set.dart';

/// The tiling of a glass layer's latest atlas, kept while its shapes only
/// drift: shapes that move a little from encode to encode keep the tiling
/// of an earlier one, in that one's buffer, and only the pass runs again.
@internal
final class TilingDrift {
  Tiling? _tiling;
  Rect _bounds = Rect.zero;
  double _ratio = 0;

  // How many encodes running found the shapes of the one before only moved.
  int _driftingEncodes = 0;

  // How far, in device pixels, a drifting shape may move at most before
  // its layer is tiled again.
  static const double _tilingSlack = 3;

  /// The tiling of the latest atlas, or null since [reset].
  Tiling? get tiling => _tiling;

  /// The layer-local bounds of the latest atlas's buffer.
  Rect get bounds => _bounds;

  /// Whether the latest atlas leaves out the far end of a layer longer than
  /// one atlas holds.
  bool get cut => _cut;
  bool _cut = false;

  /// Forgets the tiling: the layer's geometry is no atlas now.
  void reset() {
    _tiling = null;
    _driftingEncodes = 0;
  }

  /// The tiling of an atlas of [shapes], whose layer-local [bounds] grown by
  /// [padding] and snapped to pixels give its buffer, at [devicePixelRatio]:
  /// the latest one where it still holds them, else a new one, with slack
  /// around shapes seen to drift. [bounds] then gives its buffer. [bodies] are
  /// the outlines of the paths among [shapes]; their layer is tiled each time.
  Tiling advance(
    ShapeSet shapes, {
    required Rect bounds,
    required double padding,
    required double devicePixelRatio,
    required LiquidGlassField? field,
    required List<PathBody> bodies,
    required GlassReach reach,
    required ShapeLooks? looks,
  }) {
    final dpr = devicePixelRatio;
    final pixels = ViewPixels(dpr);
    var buffer = pixels.bufferOf(bounds, padding);
    Tiling? tiling;
    ShapeSet? inLast;
    var slack = 0.0;
    final last = _tiling;
    if (last != null &&
        last.bodies.isEmpty &&
        field == null &&
        bodies.isEmpty &&
        _ratio == dpr) {
      inLast = ShapeSet.join([(shapes, -_bounds.topLeft * dpr)]);
      final motion = last.motionTo(inLast);
      if (motion == null) {
        _driftingEncodes = 0;
      } else {
        if (encloses(_bounds, buffer)) {
          tiling = last.held(inLast, reach: reach, looks: looks);
        }
        // Slack rings a few more tiles, so only shapes seen to move slowly
        // twice running are tiled with it, and with no more than serves
        // them for about six frames. Shapes encoded again where they were,
        // for a new look, say nothing of how they move.
        if (motion > 0) {
          if (motion <= _tilingSlack / 2 && _driftingEncodes > 0) {
            slack = (6 * motion).clamp(1, _tilingSlack);
          }
          _driftingEncodes++;
        }
      }
    } else {
      _driftingEncodes = 0;
    }
    if (tiling != null) {
      buffer = _bounds;
    } else if (slack > 0) {
      buffer = pixels.bufferOf(bounds, padding + slack / dpr);
    }
    if (tiling == null) {
      final origin = buffer.topLeft * dpr;
      final inBuffer = inLast != null && buffer == _bounds
          ? inLast
          : ShapeSet.join([(shapes, -origin)]);
      Tiling tile(Size size) {
        final (:width, :height) = pixels.pixelsOf(size);
        return switch (field) {
          final field? => Tiling.field(
            BufferField(
              field,
              layerToBuffer: (dpr, 0, 0, dpr, -origin.dx, -origin.dy),
            ),
            width: width,
            height: height,
            reach: reach,
            shapes: inBuffer,
            looks: looks,
          ),
          null when bodies.isNotEmpty => Tiling.bodies(
            inBuffer,
            [
              for (final body in bodies)
                BufferField(
                  body.field,
                  layerToBuffer: body.toBuffer(dpr, origin),
                ),
            ],
            width: width,
            height: height,
            reach: reach,
            looks: looks,
          ),
          null => Tiling.shapes(
            inBuffer,
            width: width,
            height: height,
            reach: reach,
            looks: looks,
            slack: slack,
          ),
        };
      }

      final whole = buffer.size;
      final longest = Tiling.longestSide / dpr;
      var size = Size(
        min(whole.width, longest),
        min(whole.height, longest),
      );
      var tiled = tile(size);
      while (!tiled.fits) {
        size = size.width > size.height
            ? Size(pixels.whole(size / 2).width, size.height)
            : Size(size.width, pixels.whole(size / 2).height);
        tiled = tile(size);
      }
      tiling = tiled;
      _cut = size != whole;
      buffer = buffer.topLeft & size;
    }
    _tiling = tiling;
    _bounds = buffer;
    _ratio = dpr;
    return tiling;
  }
}
