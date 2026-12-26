import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 8,
  still: 1.8,
  fade: 0.4,
  steps: [
    // Down over a card, which makes room, and back into its column.
    Drag(
      0.4,
      2.6,
      find.text('Pick the first plums'),
      by: const Offset(18, 210),
      lift: 0.7,
    ),
    Drag(
      3.4,
      5.4,
      find.text('Skim the pond'),
      by: const Offset(230, 40),
      lift: 0.7,
    ),
    Drag(
      6,
      7.4,
      find.text('Water the ferns'),
      to: find.text('Compost'),
      lift: 0.7,
    ),
  ],
);
