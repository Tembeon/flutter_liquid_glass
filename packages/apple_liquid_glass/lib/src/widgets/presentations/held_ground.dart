import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// What fills the box of [child] under it and belongs to it, as a list row's
/// piece of its card: a context menu that lifts the whole box takes the fill
/// along, as UIKit lifts a cell with its background.
@internal
class const HeldGround({
  /// The fill.
  required final Color color,

  /// How much of the fill is glass where it lies, from 0 to 1, or null where
  /// none is.
  required final ValueListenable<double>? glass,

  /// The corners of the fill where it lies.
  required final BorderRadius corners,

  /// Its corners once lifted.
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

  /// The fill [lift] of the way from where it lies to lifted.
  ///
  /// An opaque fill covers the one it lies on from the start. One that shows
  /// what lies under it, or a glass one, comes as it lifts, so that it is
  /// never drawn twice.
  Color colorAt(double lift) {
    final through = color.a < 1 ? 1.0 : glass?.value ?? 0;
    return color.withValues(alpha: color.a * (1 - through * (1 - lift)));
  }

  @override
  bool updateShouldNotify(HeldGround oldWidget) =>
      color != oldWidget.color ||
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

/// The outline of a lifted ground in its copy: [inset] of the copy's size in
/// from each of its sides, with [corners].
@internal
@immutable
class const HeldOutline({
  /// The share of the copy's size the outline stands in from each side.
  required final double inset,

  /// The corners of the outline.
  required final BorderRadius corners,
}) extends CustomClipper<RSuperellipse> {
  @override
  RSuperellipse getClip(Size size) => RSuperellipse.fromRectAndCorners(
    Rect.fromLTRB(
      size.width * inset,
      size.height * inset,
      size.width * (1 - inset),
      size.height * (1 - inset),
    ),
    topLeft: corners.topLeft,
    topRight: corners.topRight,
    bottomLeft: corners.bottomLeft,
    bottomRight: corners.bottomRight,
  );

  @override
  bool shouldReclip(HeldOutline oldClipper) =>
      inset != oldClipper.inset || corners != oldClipper.corners;
}
