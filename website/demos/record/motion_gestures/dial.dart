import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/motion_gestures/dial.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 7,
  still: 1.2,
  fade: 0.4,
  steps: [
    Drag(
      0.4,
      1.5,
      find.byType(GoalDial),
      at: const Alignment(-0.45, -0.7),
      by: const Offset(100, 0),
      lift: 0.2,
    ),
    Drag(
      2.4,
      2.75,
      find.byType(GoalDial),
      at: const Alignment(0.7, -0.4),
      by: const Offset(-40, -40),
      curve: Curves.easeIn,
      lift: 0.05,
    ),
  ],
);
