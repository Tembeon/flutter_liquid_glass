import 'dart:ui' show lerpDouble;

import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass/src/foundation/transform_between.dart';
import 'package:apple_liquid_glass/src/surfaces/lift_shadow.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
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
    final ground = _boxOf(context);
    return ground != null && ground.hasSize && ground.size == held;
  }

  static RenderBox? _boxOf(BuildContext context) =>
      context
              .getElementForInheritedWidgetOfExactType<HeldGround>()
              ?.findRenderObject()
          as RenderBox?;

  /// The fill [lift] of the way from where it lies to lifted.
  ///
  /// It leaves the card with the view, and is the one that lay there at the
  /// start. A glass one stays in its card: the lifted one comes over it, as it
  /// does where the view lies on no fill.
  Color colorAt(double lift) {
    final fill = lerpDouble(color.a, liftedColor.a, lift)!;
    final lifted = fill <= 0 ? 0.0 : liftedColor.a * lift / fill;
    final glass = this.glass?.value ?? 0;
    return Color.lerp(
      color,
      liftedColor,
      lifted,
    )!.withValues(alpha: fill * (1 - glass * (1 - lift)));
  }

  @override
  bool updateShouldNotify(HeldGround oldWidget) =>
      color != oldWidget.color ||
      liftedColor != oldWidget.liftedColor ||
      !identical(glass, oldWidget.glass) ||
      corners != oldWidget.corners ||
      liftedCorners != oldWidget.liftedCorners;
}

/// The piece of a card under a view that fills its [HeldGround]: it leaves the
/// card with the view while a presentation hides that, and what the card lies
/// on shows there, as the page does where UIKit has lifted a cell.
///
/// NEAR: a piece of glass stays in its card. What shows where a row has left
/// the list of a sheet is not measured.
@internal
final class HeldPiece._({
  required super.source,
  required final RenderBox _ground,
  required final List<HeldCard> _cards,
}) extends MotionSourceView {
  /// The piece under the view of [source] at [context], which fills [ground].
  factory HeldPiece.of(
    BuildContext context, {
    required HeldGround ground,
    required MotionSource source,
  }) {
    final box = HeldGround._boxOf(context)!;
    final cards = <HeldCard>[];
    if ((ground.glass?.value ?? 0) == 0) {
      // A row has a card of its own or one with the others of its section, or
      // both, and the section may itself lie in a row.
      var inSection = false;
      for (var at = box.parent; at != null; at = at.parent) {
        if (at is RenderSliver) {
          inSection = true;
        } else if (inSection) {
          break;
        }
        if (at is HeldCard) cards.add(at);
      }
    }
    return HeldPiece._(source: source, ground: box, cards: cards);
  }

  // The view itself says where the source is.
  @override
  SourceGeometry? get geometry => null;

  @override
  void leaseChanged() {
    for (final card in _cards) {
      if (card.attached) card.markNeedsPaint();
    }
  }

  @override
  void join() {
    super.join();
    for (final card in _cards) {
      card._pieces.add(this);
    }
    leaseChanged();
  }

  @override
  void leave() {
    super.leave();
    for (final card in _cards) {
      card._pieces.remove(this);
    }
    leaseChanged();
  }
}

/// A card that views lie on which a menu lifts with their [HeldPiece] of it.
@internal
mixin HeldCard on RenderObject {
  final Set<HeldPiece> _pieces = {};

  /// Where pieces are out of the card, in its coordinates.
  List<Rect> get holes => _pieces.isEmpty
      ? const []
      : [
          for (final HeldPiece(:source, _ground: ground) in _pieces)
            if (source.isHidden && ground.attached)
              MatrixUtils.transformRect(
                transformBetween(ground, this),
                Offset.zero & ground.size,
              ),
        ];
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

/// The shadow around the [outline] of a ground lifted by [lift], in a copy
/// drawn [scale] times its size.
@internal
class const HeldShadow({
  /// The outline.
  required final HeldOutline outline,

  /// From 0 where the held view lies to 1 in the open menu.
  required final double lift,

  /// How much larger than its size the copy is drawn.
  required final double scale,
}) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    if (lift <= 0 || scale <= 0) return;
    final ground = outline.getClip(size);
    LiftShadow.held.paint(
      canvas,
      ground.outerRect,
      (box) => Path()
        ..addRSuperellipse(
          ground.shift(box.topLeft - ground.outerRect.topLeft),
        ),
      lift,
      scale: scale,
    );
  }

  @override
  bool shouldRepaint(HeldShadow oldDelegate) =>
      lift != oldDelegate.lift ||
      scale != oldDelegate.scale ||
      outline.shouldReclip(oldDelegate.outline);

  @override
  bool hitTest(Offset position) => false;
}
