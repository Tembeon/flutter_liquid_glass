import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show PathOperation, lerpDouble;

import 'package:flutter/painting.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_field.dart';
import 'package:liquid_glass_renderer/src/painting/rects.dart';
import 'package:meta/meta.dart';

part 'package:liquid_glass_renderer/src/painting/liquid_path_shape.dart';

/// Represents a shape that can be used by a `LiquidGlass` widget.
///
/// The set of shapes is closed and sealed: use [LiquidRoundedSuperellipse],
/// [LiquidOval] or [LiquidRoundedRectangle], and [LiquidPathShape] for any
/// other outline. Where a parameter takes a [LiquidShape], a dot shorthand
/// makes one: `shape: const .roundedSuperellipse(radius: 24)`, `.oval()`,
/// `.roundedRectangle(radius: 8)`, `.path(bubble)` or `.capsule`.
///
/// `switch`es over a [LiquidShape] are exhaustive, and adding a shape in a
/// future release is a compile-time error for them rather than a silent
/// fall-through.
///
/// Every shape is also an [OutlinedBorder], so it can be used wherever Flutter
/// accepts a [ShapeBorder], and two shapes of one kind lerp into each other,
/// as a [LiquidPathShape] does with any of them.
/// The glass renderer ignores [side]; it is only painted when the shape is
/// used as a regular border, for example in a [ShapeDecoration].
///
/// Corner radii are plain numbers, not a [BorderRadiusGeometry]: glass draws
/// circular corners, and nothing else a border radius can say.
sealed class LiquidShape extends OutlinedBorder {
  const LiquidShape({super.side = BorderSide.none});

  /// A [LiquidRoundedSuperellipse] with four corners of [radius].
  const factory LiquidShape.roundedSuperellipse({
    required double radius,
    BorderSide side,
  }) = LiquidRoundedSuperellipse;

  /// A [LiquidOval].
  const factory LiquidShape.oval({BorderSide side}) = LiquidOval;

  /// A [LiquidRoundedRectangle] with four corners of [radius].
  const factory LiquidShape.roundedRectangle({
    required double radius,
    BorderSide side,
  }) = LiquidRoundedRectangle;

  /// A [LiquidPathShape] of the outline that [pathOf] gives in a box of some
  /// size.
  const factory LiquidShape.path(
    Path Function(Size size) pathOf, {
    BorderSide side,
  }) = LiquidPathShape;

  /// A capsule. A corner radius past half the box's shorter side draws as
  /// half of it, so these corners are as round as any box allows.
  static const capsule = LiquidRoundedSuperellipse(radius: 10000);

  OutlinedBorder get _equivalentOutlinedBorder;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) {
    return _equivalentOutlinedBorder.getInnerPath(
      rect,
      textDirection: textDirection,
    );
  }

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    return _equivalentOutlinedBorder.getOuterPath(
      rect,
      textDirection: textDirection,
    );
  }

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    _equivalentOutlinedBorder.paint(canvas, rect, textDirection: textDirection);
  }

  /// Fills the shape over [rect] with the canvas's own primitive for it
  /// (a rounded superellipse, an oval or a rounded rectangle), which draws
  /// and blurs faster than its path.
  @override
  void paintInterior(
    Canvas canvas,
    Rect rect,
    Paint paint, {
    TextDirection? textDirection,
  }) => _equivalentOutlinedBorder.paintInterior(
    canvas,
    rect,
    paint,
    textDirection: textDirection,
  );

  @override
  bool get preferPaintInterior => true;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other.runtimeType == runtimeType &&
          other is LiquidShape &&
          other.side == side;

  @override
  int get hashCode => side.hashCode;
}

/// Represents a squircle shape that can be used by a `LiquidGlass` widget.
///
/// Works like a [RoundedSuperellipseBorder], with one radius for all four
/// corners, one for the two top corners and another for the two bottom ones
/// ([LiquidRoundedSuperellipse.vertical]), like a floating iOS sheet (38 pt on
/// top, 54 pt below on an iPhone 16 Pro), or one for each
/// ([LiquidRoundedSuperellipse.only]).
///
/// Glass whose left corners differ from its right ones takes its outline from a
/// grid, as a [LiquidPathShape] does, worked out anew for each size and radius
/// it takes.
final class LiquidRoundedSuperellipse extends LiquidShape {
  /// Creates a new [LiquidRoundedSuperellipse] with four corners of [radius].
  ///
  /// The glass ignores [side]; see [LiquidShape].
  const LiquidRoundedSuperellipse({
    required double radius,
    super.side = BorderSide.none,
  }) : topLeft = radius,
       topRight = radius,
       bottomLeft = radius,
       bottomRight = radius;

  /// Creates a new [LiquidRoundedSuperellipse] whose two top corners have
  /// the radius [top] and whose two bottom corners the radius [bottom], as
  /// [BorderRadius.vertical] does.
  ///
  /// The glass ignores [side]; see [LiquidShape].
  const LiquidRoundedSuperellipse.vertical({
    required double top,
    required double bottom,
    super.side = BorderSide.none,
  }) : topLeft = top,
       topRight = top,
       bottomLeft = bottom,
       bottomRight = bottom;

  /// Creates a new [LiquidRoundedSuperellipse] with a radius for each corner,
  /// as [BorderRadius.only] does: a corner without one is sharp.
  ///
  /// The glass ignores [side]; see [LiquidShape].
  const LiquidRoundedSuperellipse.only({
    this.topLeft = 0,
    this.topRight = 0,
    this.bottomLeft = 0,
    this.bottomRight = 0,
    super.side = BorderSide.none,
  });

  LiquidRoundedSuperellipse._lerp(
    LiquidRoundedSuperellipse a,
    LiquidRoundedSuperellipse b,
    double t,
  ) : topLeft = lerpDouble(a.topLeft, b.topLeft, t)!,
      topRight = lerpDouble(a.topRight, b.topRight, t)!,
      bottomLeft = lerpDouble(a.bottomLeft, b.bottomLeft, t)!,
      bottomRight = lerpDouble(a.bottomRight, b.bottomRight, t)!,
      super(side: BorderSide.lerp(a.side, b.side, t));

  /// The radius of the top left corner.
  final double topLeft;

  /// The radius of the top right corner.
  final double topRight;

  /// The radius of the bottom left corner.
  final double bottomLeft;

  /// The radius of the bottom right corner.
  final double bottomRight;

  /// The four corners as a [BorderRadius], for Flutter's clips and paths of
  /// the same outline.
  BorderRadius get borderRadius => BorderRadius.only(
    topLeft: Radius.circular(topLeft),
    topRight: Radius.circular(topRight),
    bottomLeft: Radius.circular(bottomLeft),
    bottomRight: Radius.circular(bottomRight),
  );

  @override
  OutlinedBorder get _equivalentOutlinedBorder =>
      RoundedSuperellipseBorder(borderRadius: borderRadius, side: side);

  @override
  LiquidRoundedSuperellipse copyWith({
    BorderSide? side,
    double? topLeft,
    double? topRight,
    double? bottomLeft,
    double? bottomRight,
  }) {
    return LiquidRoundedSuperellipse.only(
      side: side ?? this.side,
      topLeft: topLeft ?? this.topLeft,
      topRight: topRight ?? this.topRight,
      bottomLeft: bottomLeft ?? this.bottomLeft,
      bottomRight: bottomRight ?? this.bottomRight,
    );
  }

  @override
  LiquidRoundedSuperellipse scale(double t) {
    return LiquidRoundedSuperellipse.only(
      topLeft: topLeft * t,
      topRight: topRight * t,
      bottomLeft: bottomLeft * t,
      bottomRight: bottomRight * t,
      side: side.scale(t),
    );
  }

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) =>
      a is LiquidRoundedSuperellipse
      ? LiquidRoundedSuperellipse._lerp(a, this, t)
      : super.lerpFrom(a, t);

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) =>
      b is LiquidRoundedSuperellipse
      ? LiquidRoundedSuperellipse._lerp(this, b, t)
      : super.lerpTo(b, t);

  @override
  bool operator ==(Object other) =>
      super == other &&
      other is LiquidRoundedSuperellipse &&
      other.topLeft == topLeft &&
      other.topRight == topRight &&
      other.bottomLeft == bottomLeft &&
      other.bottomRight == bottomRight;

  @override
  int get hashCode =>
      Object.hash(side, topLeft, topRight, bottomLeft, bottomRight);

  @override
  String toString() {
    if (topLeft != topRight || bottomLeft != bottomRight) {
      return 'LiquidRoundedSuperellipse.only(topLeft: $topLeft, '
          'topRight: $topRight, bottomLeft: $bottomLeft, '
          'bottomRight: $bottomRight, side: $side)';
    }
    return topLeft == bottomLeft
        ? 'LiquidRoundedSuperellipse(radius: $topLeft, side: $side)'
        : 'LiquidRoundedSuperellipse.vertical(top: $topLeft, '
              'bottom: $bottomLeft, side: $side)';
  }
}

/// Represents an ellipse shape that can be used by a `LiquidGlass` widget.
///
/// Works like an [OvalBorder].
final class LiquidOval extends LiquidShape {
  /// Creates a new [LiquidOval] with the given [side].
  ///
  /// The glass ignores [side]; see [LiquidShape].
  const LiquidOval({super.side = BorderSide.none});

  @override
  OutlinedBorder get _equivalentOutlinedBorder => OvalBorder(side: side);

  @override
  LiquidOval copyWith({BorderSide? side}) {
    return LiquidOval(
      side: side ?? this.side,
    );
  }

  @override
  LiquidOval scale(double t) {
    return LiquidOval(
      side: side.scale(t),
    );
  }

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) => a is LiquidOval
      ? LiquidOval(side: BorderSide.lerp(a.side, side, t))
      : super.lerpFrom(a, t);

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) => b is LiquidOval
      ? LiquidOval(side: BorderSide.lerp(side, b.side, t))
      : super.lerpTo(b, t);

  @override
  String toString() => 'LiquidOval(side: $side)';
}

/// Represents a rounded rectangle shape that can be used by a `LiquidGlass`
/// widget.
///
/// Works like a [RoundedRectangleBorder] with four circular corners of one
/// radius.
final class LiquidRoundedRectangle extends LiquidShape {
  /// Creates a new [LiquidRoundedRectangle] with four corners of [radius].
  ///
  /// The glass ignores [side]; see [LiquidShape].
  const LiquidRoundedRectangle({
    required this.radius,
    super.side = BorderSide.none,
  });

  LiquidRoundedRectangle._lerp(
    LiquidRoundedRectangle a,
    LiquidRoundedRectangle b,
    double t,
  ) : radius = lerpDouble(a.radius, b.radius, t)!,
      super(side: BorderSide.lerp(a.side, b.side, t));

  /// The radius of the corners.
  final double radius;

  /// The four corners as a [BorderRadius], for Flutter's clips and paths of
  /// the same outline.
  BorderRadius get borderRadius => BorderRadius.all(Radius.circular(radius));

  @override
  OutlinedBorder get _equivalentOutlinedBorder =>
      RoundedRectangleBorder(borderRadius: borderRadius, side: side);

  @override
  LiquidRoundedRectangle copyWith({
    BorderSide? side,
    double? radius,
  }) {
    return LiquidRoundedRectangle(
      side: side ?? this.side,
      radius: radius ?? this.radius,
    );
  }

  @override
  LiquidRoundedRectangle scale(double t) {
    return LiquidRoundedRectangle(
      radius: radius * t,
      side: side.scale(t),
    );
  }

  @override
  ShapeBorder? lerpFrom(ShapeBorder? a, double t) => a is LiquidRoundedRectangle
      ? LiquidRoundedRectangle._lerp(a, this, t)
      : super.lerpFrom(a, t);

  @override
  ShapeBorder? lerpTo(ShapeBorder? b, double t) => b is LiquidRoundedRectangle
      ? LiquidRoundedRectangle._lerp(this, b, t)
      : super.lerpTo(b, t);

  @override
  bool operator ==(Object other) =>
      super == other &&
      other is LiquidRoundedRectangle &&
      other.radius == radius;

  @override
  int get hashCode => Object.hash(side, radius);

  @override
  String toString() => 'LiquidRoundedRectangle(radius: $radius, side: $side)';
}
