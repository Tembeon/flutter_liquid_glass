import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:vector_math/vector_math_64.dart' show Matrix4;

/// Whether a backdrop read is drawn in two ([nearReadOf]): on the web's
/// CanvasKit.
@internal
bool debugReadsNear = kIsWeb && !kIsWasm;

/// A backdrop read drawn as two: `read` takes the backdrop, and `color`
/// recolors what it took.
///
/// CanvasKit reads the backdrop of a blur in its tile mode, and of any other
/// filter mirrored past the screen's edge, for which Skia copies the whole
/// screen for each read, and blurs all of it where the read reaches past
/// the edge. Read by a clamped blur alone, it copies what the clip and the
/// blur take, as Skwasm does for every filter. Measured in Chromium: the same
/// pixels but for the blur's reach along the screen's edge, where the edge is
/// repeated rather than mirrored.
@internal
typedef NearRead = ({ui.ImageFilter read, ui.ImageFilter? color});

final _nearReads = Expando<NearRead>('near reads');

/// The two reads that draw [filter], or null where it draws as it is.
@internal
NearRead? nearReadOf(ui.ImageFilter filter) =>
    debugReadsNear ? _nearReads[filter] : null;

// Leaves what it reads as it is: Skia draws no blur this narrow, but reads by
// its tile mode.
final _unblurred = ui.ImageFilter.blur(
  sigmaX: _unblurredSigma,
  sigmaY: _unblurredSigma,
  tileMode: ui.TileMode.clamp,
);
const _unblurredSigma = 0.01;

/// The filter of a backdrop read blurred by [sigma] logical pixels and then
/// recolored by [matrix], where there is one. [tileMode] is what the blur
/// reads past the backdrop's edge.
@internal
ui.ImageFilter frostBackdropFilter(
  double sigma, {
  List<double>? matrix,
  ui.TileMode? tileMode,
}) {
  ui.ImageFilter blurBy(ui.TileMode? tileMode) =>
      ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: tileMode);
  final blur = blurBy(tileMode);
  final color = matrix == null ? null : ui.ColorFilter.matrix(matrix);
  final filter = color == null
      ? blur
      : ui.ImageFilter.compose(outer: color, inner: blur);
  if (debugReadsNear) {
    _nearReads[filter] = (
      read: blurBy(ui.TileMode.clamp),
      color: color == null ? null : colorBackdropFilter(color),
    );
  }
  return filter;
}

// The image filter of each color filter on the web, made once.
final _colorFilters = Expando<ui.ImageFilter>('color filters');

/// [color] as the filter of a backdrop read.
///
/// The web's engine keeps the native filter of a bare color filter for the
/// next frame, but disposes it with an object of the frame that made it: from
/// the next garbage collection on, the read draws no backdrop at all. A
/// composed filter keeps its own.
@internal
ui.ImageFilter colorBackdropFilter(ui.ColorFilter color) {
  if (!kIsWeb) return color;
  return _colorFilters[color] ??= () {
    final filter = ui.ImageFilter.compose(
      outer: color,
      inner: ui.ImageFilter.matrix(Matrix4.identity().storage),
    );
    if (debugReadsNear) _nearReads[filter] = (read: _unblurred, color: filter);
    return filter;
  }();
}
