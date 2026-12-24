import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/blocks/poured_page.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 7,
  still: 1.2,
  steps: [
    Drag(
      0.5,
      1.9,
      find.byType(HabitPlate).at(1),
      by: const Offset(0, -330),
    ),
    Drag(
      3.2,
      3.9,
      find.byType(HabitDays),
      by: const Offset(0, -220),
    ),
    Drag(
      4.3,
      5.5,
      find.byType(HabitDays),
      by: const Offset(0, 520),
      at: const Alignment(0, -0.6),
    ),
  ],
);
