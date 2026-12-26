import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 7.4,
  still: 2.4,
  fade: 0.4,
  steps: [
    for (final side in [-1.0, 1.0]) ...[
      Drag(
        0.5,
        1.9,
        find.byType(CustomScrollView),
        at: Alignment(0.8 * side, 0),
        by: Offset(-70 * side, 0),
        lift: 0.1,
      ),
      Drag(
        5.1,
        6.5,
        find.byType(CustomScrollView),
        at: Alignment(0.35 * side, 0),
        by: Offset(75 * side, 0),
        lift: 0.1,
      ),
    ],
    Tap(2.7, find.glassBarItem(r'Under $50')),
    Tap(3.9, find.glassBarItem(r'Under $50')),
  ],
);
