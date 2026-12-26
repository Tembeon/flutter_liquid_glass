import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/blocks/first_minute.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 8,
  still: 1.4,
  steps: [
    // Pulled over halfway, back a little, and on.
    Drag(
      0.5,
      2.6,
      find.byType(FirstMinute),
      at: const Alignment(0.7, 0.2),
      by: const Offset(-260, 0),
    ),
    Drag(
      3.6,
      4.1,
      find.byType(FirstMinute),
      at: const Alignment(0.5, 0.2),
      by: const Offset(-200, 0),
      curve: Curves.easeIn,
    ),
    for (final start in [5.4, 6.3])
      Drag(
        start,
        start + 0.35,
        find.byType(FirstMinute),
        at: const Alignment(-0.5, 0.2),
        by: const Offset(220, 0),
        curve: Curves.easeIn,
        lift: 0.05,
      ),
  ],
);
