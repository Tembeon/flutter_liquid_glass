import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 5,
  still: 1.7,
  fade: 0.4,
  steps: [
    Drag(
      0.4,
      1.9,
      find.text('Ginger'),
      by: const Offset(-40, 110),
      lift: 0.7,
    ),
    Drag(
      2.3,
      3.8,
      find.text('Verbena'),
      by: const Offset(-60, 160),
      lift: 0.7,
    ),
  ],
);
