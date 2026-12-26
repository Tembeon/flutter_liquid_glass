import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/motion_scroll/week.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 6.4,
  still: 2.6,
  steps: [
    Drag(
      0.5,
      0.85,
      find.byType(WeekStrip),
      at: const Alignment(0.3, 0),
      by: const Offset(-130, 0),
      curve: Curves.easeIn,
      lift: 0.05,
    ),
    Drag(
      3.4,
      3.75,
      find.byType(WeekStrip),
      at: const Alignment(-0.3, 0),
      by: const Offset(130, 0),
      curve: Curves.easeIn,
      lift: 0.05,
    ),
  ],
);
