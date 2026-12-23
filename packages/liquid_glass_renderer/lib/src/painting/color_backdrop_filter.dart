import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:vector_math/vector_math_64.dart' show Matrix4;

// The image filter of each color filter on the web, made once.
final _colorFilters = Expando<ui.ImageFilter>('color filters');

/// [color] as the filter of a backdrop read.
///
/// The web's engine keeps the native filter of a bare color filter for the
/// next frame, but disposes it with an object of the frame that made it: from
/// the next garbage collection on, the read draws no backdrop at all. A
/// composed filter keeps its own.
@internal
ui.ImageFilter colorBackdropFilter(ui.ColorFilter color) => kIsWeb
    ? _colorFilters[color] ??= ui.ImageFilter.compose(
        outer: color,
        inner: ui.ImageFilter.matrix(Matrix4.identity().storage),
      )
    : color;
