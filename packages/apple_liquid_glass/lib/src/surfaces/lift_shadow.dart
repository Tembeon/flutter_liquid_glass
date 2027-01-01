import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// The shadow of what a finger lifted, black at [opacity] with a [blur], so far
/// [down].
///
/// It [spreads] as the thing lifts, or lies as wide from the start and only
/// darkens.
@internal
enum LiftShadow({
  required final double opacity,
  required final double blur,
  required final double down,
  required final bool spreads,
}) {
  /// Of a row a list moves, and of what a drag carries, as UIKit's lift view
  /// has it (list API passport).
  carried(opacity: 0.2, blur: 16, down: 2, spreads: true),

  /// Of a list's row that a hold lifts, over the page its context menu dims
  /// (measured on the iOS 27.3 simulator, light and dark).
  held(opacity: 0.3, blur: 20, down: 0, spreads: false);

  /// Paints it around the [outline] of a [box] lifted by [lift], above 0 and up
  /// to 1, on a canvas drawn [scale] times its size, as the shadow of a [cast]
  /// or else of the outline.
  ///
  /// It stays out of the outline, which may show what lies under it.
  void paint(
    Canvas canvas,
    Rect box,
    Path Function(Rect box) outline,
    double lift, {
    double scale = 1,
    Path Function(Rect box)? cast,
  }) {
    final blur = this.blur / scale;
    final spread = spreads ? lift : 1.0;
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(box.inflate(blur * 3))
      ..addPath(outline(box), Offset.zero);
    final shadow = Paint();
    shadow.color = Color.fromRGBO(0, 0, 0, opacity * lift);
    shadow.maskFilter = MaskFilter.blur(BlurStyle.normal, blur * spread);
    canvas
      ..save()
      ..clipPath(outside)
      ..drawPath(
        (cast ?? outline)(box.shift(Offset(0, down / scale * spread))),
        shadow,
      )
      ..restore();
  }
}
