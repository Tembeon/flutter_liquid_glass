import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 5.5,
  steps: [
    Drag(
      0.5,
      4.6,
      find.byType(GlassSurface),
      by: const Offset(170, 0),
      curve: const _ThereAndBack(),
    ),
  ],
);

/// Back to where the edge set off with the finger, past the slop of its drag.
class const _ThereAndBack() extends Curve {
  static const _slop = kTouchSlop / 170;

  @override
  double transform(double t) => t < 0.5
      ? Curves.easeInOut.transform(t * 2)
      : _slop + (1 - _slop) * Curves.easeInOut.transform(2 - t * 2);
}
