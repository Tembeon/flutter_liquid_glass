import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/src/surfaces/lift_shadow.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// What fills the box of [child] under it and belongs to it, as a list row's
/// piece of its card: a context menu that lifts the whole box takes the fill
/// along, as UIKit lifts a cell with its background.
@internal
class const HeldGround({
  /// The fill.
  required final Color color,

  /// The fill once lifted: UIKit's of the elevated level, and over the color of
  /// the page where it shows what lies under it.
  required final Color liftedColor,

  /// How much of the fill is glass where it lies, from 0 to 1, or null where
  /// none is.
  required final ValueListenable<double>? glass,

  /// The corners of the fill where it lies.
  required final BorderRadius corners,

  /// Its corners once lifted, on the screen.
  required final BorderRadius liftedCorners,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// The corners of the ground around [context], square in none.
  static BorderRadius cornersOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HeldGround>()?.corners ??
      BorderRadius.zero;

  /// The ground around [context], or null.
  static HeldGround? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HeldGround>();

  /// Whether a view as large as [held] at [context] is all that lies on the
  /// ground around it, rather than a part of what does.
  static bool isFilledBy(BuildContext context, Size held) {
    final ground = context
        .getElementForInheritedWidgetOfExactType<HeldGround>()
        ?.findRenderObject();
    return ground is RenderBox && ground.hasSize && ground.size == held;
  }

  /// The fill [lift] of the way from where it lies to lifted, in a copy that a
  /// hold had lifted with a shadow as dark as [hold], or that none had.
  ///
  /// An opaque fill covers the one it lies on from the start. One that shows
  /// what lies under it, or a glass one, comes as the copy lifts, so that it is
  /// never drawn twice where that lands. A hold has the first there at once,
  /// and the glass one, which has no color to be there in, as its shadow comes:
  /// NEAR, a row on glass is not measured.
  Color colorAt(double lift, {required double? hold}) {
    final seeThrough = color.a < 1;
    final through = seeThrough ? 1.0 : glass?.value ?? 0;
    final shown = switch (hold) {
      null => lift,
      _ when seeThrough => 1.0,
      final shadow => lerpDouble(shadow, 1, lift)!,
    };
    final fill = seeThrough
        ? liftedColor
        : Color.lerp(color, liftedColor, lift)!;
    return fill.withValues(alpha: fill.a * (1 - through * (1 - shown)));
  }

  @override
  bool updateShouldNotify(HeldGround oldWidget) =>
      color != oldWidget.color ||
      liftedColor != oldWidget.liftedColor ||
      !identical(glass, oldWidget.glass) ||
      corners != oldWidget.corners ||
      liftedCorners != oldWidget.liftedCorners;
}

/// Tells the lifted copy in [child] how far it is lifted, for what stands
/// beside others where it lies, such as the line under a row.
@internal
class const HeldLift({
  /// From 0 where the held view lies to 1 in the open menu.
  required final ValueListenable<double> lift,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// The lift of the copy [context] is in, or null in none.
  static ValueListenable<double>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HeldLift>()?.lift;

  @override
  bool updateShouldNotify(HeldLift oldWidget) =>
      !identical(lift, oldWidget.lift);
}

/// The shadow around a lifted ground with [corners], drawn [scale] times its
/// size.
@internal
class const HeldShadow({
  /// The corners of the ground.
  required final BorderRadius corners,

  /// How dark it is, up to 1.
  required final double strength,

  /// How much larger than its size the ground is drawn.
  required final double scale,
}) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    if (strength <= 0 || scale <= 0) return;
    final BorderRadius(:topLeft, :topRight, :bottomLeft, :bottomRight) =
        corners;
    final radius = (topLeft + topRight + bottomLeft + bottomRight) / 4;
    LiftShadow.held.paint(
      canvas,
      Offset.zero & size,
      RoundedSuperellipseBorder(borderRadius: corners).getOuterPath,
      strength,
      scale: scale,
      // Impeller blurs a rectangle with corners of one radius by a formula, and
      // another outline in passes, which draw it another shadow: the same one
      // from square to round has no jump as the first corner turns.
      cast: (box) => Path()..addRRect(RRect.fromRectAndRadius(box, radius)),
    );
  }

  @override
  bool shouldRepaint(HeldShadow oldDelegate) =>
      strength != oldDelegate.strength ||
      scale != oldDelegate.scale ||
      corners != oldDelegate.corners;

  @override
  bool hitTest(Offset position) => false;
}
