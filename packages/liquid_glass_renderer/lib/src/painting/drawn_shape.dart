import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_shape.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';
import 'package:meta/meta.dart';

/// A [LiquidShape] as the shaders take it.
@internal
extension DrawnShape on LiquidShape {
  /// The corner radius in logical pixels, the top corners' of a
  /// [LiquidRoundedSuperellipse]; `0` for an oval, and for a path.
  double get cornerRadius => switch (this) {
    LiquidRoundedSuperellipse(:final topRadius) => topRadius,
    LiquidRoundedRectangle(:final radius) => radius,
    LiquidOval() || LiquidPathShape() => 0,
  };

  /// The radius of the two bottom corners in logical pixels: [cornerRadius]
  /// except on a [LiquidRoundedSuperellipse] with bottom corners of its own.
  double get bottomCornerRadius => switch (this) {
    LiquidRoundedSuperellipse(:final bottomRadius) => bottomRadius,
    _ => cornerRadius,
  };

  /// The corners of a rounded box of [size] that holds this outline at
  /// [size]: an oval's half size, else circles of the smaller corner radius,
  /// at most half the shorter side, inside which a superellipse's corners
  /// lie.
  Radius fenceCornersIn(Size size) => switch (this) {
    LiquidOval() => Radius.elliptical(size.width / 2, size.height / 2),
    _ => Radius.circular(
      math.min(
        math.min(cornerRadius, bottomCornerRadius),
        size.shortestSide / 2,
      ),
    ),
  };

  /// The box with round corners that this outline fills in [bounds], or that
  /// holds it: a superellipse lies in the circles of its radii, and a path
  /// counts as its box.
  RRect roundBoxIn(Rect bounds) => switch (this) {
    LiquidOval() => RRect.fromRectXY(
      bounds,
      bounds.width / 2,
      bounds.height / 2,
    ),
    _ => RRect.fromRectAndCorners(
      bounds,
      topLeft: Radius.circular(cornerRadius),
      topRight: Radius.circular(cornerRadius),
      bottomLeft: Radius.circular(bottomCornerRadius),
      bottomRight: Radius.circular(bottomCornerRadius),
    ),
  };

  /// Whether the bottom corners differ from the top ones: the one rule that
  /// tells a [LiquidRoundedSuperellipse] drawn as two halves from one drawn
  /// whole.
  bool get isPair => bottomCornerRadius != cornerRadius;

  /// The kind of shape the shaders tell this one by.
  RawShapeType get rawType => switch (this) {
    LiquidRoundedSuperellipse() =>
      isPair ? RawShapeType.squirclePair : RawShapeType.squircle,
    LiquidOval() => RawShapeType.ellipse,
    LiquidRoundedRectangle() => RawShapeType.roundedRectangle,
    LiquidPathShape() => RawShapeType.path,
  };
}
