import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Paints the shadow of what a finger lifted by [lift], above 0 and up to 1,
/// around the [outline] of its [box]: a list's row, and what a drag carries.
///
/// It is black at 0.2 with a blur of 16, 2 down, as UIKit's lift view has it
/// (list API passport), and stays out of the outline, which may show what lies
/// under it.
@internal
void paintLiftShadow(
  Canvas canvas,
  Rect box,
  Path Function(Rect box) outline,
  double lift,
) {
  final outside = Path()
    ..fillType = PathFillType.evenOdd
    ..addRect(box.inflate(_blur * 3))
    ..addPath(outline(box), Offset.zero);
  final shadow = Paint();
  shadow.color = Color.fromRGBO(0, 0, 0, _opacity * lift);
  shadow.maskFilter = MaskFilter.blur(BlurStyle.normal, _blur * lift);
  canvas
    ..save()
    ..clipPath(outside)
    ..drawPath(outline(box.shift(Offset(0, _down * lift))), shadow)
    ..restore();
}

const double _opacity = 0.2;
const double _blur = 16;
const double _down = 2;
