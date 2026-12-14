import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// Matches what a [Finder] of a navigator paints while a page zooms over the
/// page below: a rect of [size] in the color of [dim], at least [strength]
/// of its alpha.
PaintPattern dimsThePageBelow(
  Color dim, {
  Size size = const Size(402, 874),
  double strength = 0,
}) => paints
  ..something((method, arguments) {
    if (method != #drawRect) return false;
    final color = (arguments[1]! as Paint).color;
    return (arguments[0]! as Rect).size == size &&
        color.withValues(alpha: dim.a) == dim &&
        color.a > dim.a * strength;
  });
