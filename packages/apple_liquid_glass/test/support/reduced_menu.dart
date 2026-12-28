import 'dart:math' as math;

import '../motion_laws/support/onset.dart';

/// How present the source of a menu is under Reduce Motion in the frame in
/// which the menu that opens over it is as present as [menu]: both set out
/// together, the menu on a spring of 0.5 s and the source on one of 0.4 s, each
/// as a square.
double sourceUnderReducedMenu(double menu) {
  var (early, late) = (0.0, 5.0);
  for (var i = 0; i < 60; i++) {
    final t = (early + late) / 2;
    if (criticalStep(0.5, t) < math.sqrt(menu)) {
      early = t;
    } else {
      late = t;
    }
  }
  final left = 1 - criticalStep(0.4, early);
  return left * left;
}
