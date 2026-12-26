import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/motion_gestures/pinch.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 4.4,
  still: 1.8,
  steps: [
    for (final side in [-1.0, 1.0])
      Drag(
        0.5,
        2.2,
        find.byType(Print),
        at: Alignment(0.25 * side, 0),
        by: Offset(70 * side, 45 * side),
        lift: 0.2,
      ),
  ],
);
