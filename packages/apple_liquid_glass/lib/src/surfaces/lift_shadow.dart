import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// The shadow of what a finger lifted, black at [opacity] with a [blur], so far
/// [down].
@internal
enum LiftShadow({
  required final double opacity,
  required final double blur,
  required final double down,
}) {
  /// Of a row a list moves, and of what a drag carries, as UIKit's lift view
  /// has it (list API passport).
  carried(opacity: 0.2, blur: 16, down: 2),

  /// Of a list's row over the page its context menu dims (measured on the iOS
  /// 27.3 simulator, light and dark).
  held(opacity: 0.3, blur: 20, down: 0);

  /// Paints it around the [outline] of a [box] lifted by [lift], above 0 and up
  /// to 1, on a canvas drawn [scale] times its size.
  ///
  /// It stays out of the outline, which may show what lies under it.
  void paint(
    Canvas canvas,
    Rect box,
    Path Function(Rect box) outline,
    double lift, {
    double scale = 1,
  }) {
    final blur = this.blur / scale;
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(box.inflate(blur * 3))
      ..addPath(outline(box), Offset.zero);
    final shadow = Paint();
    shadow.color = Color.fromRGBO(0, 0, 0, opacity * lift);
    shadow.maskFilter = MaskFilter.blur(BlurStyle.normal, blur * lift);
    canvas
      ..save()
      ..clipPath(outside)
      ..drawPath(outline(box.shift(Offset(0, down / scale * lift))), shadow)
      ..restore();
  }
}
