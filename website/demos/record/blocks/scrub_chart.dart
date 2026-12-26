import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/blocks/scrub_chart.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 7,
  still: 2.9,
  fade: 0.4,
  // The bars spring up as the page opens.
  before: (tester) async {},
  steps: [
    Drag(
      0.6,
      2.6,
      find.byType(DayChart),
      at: const Alignment(0.86, 0.2),
      by: const Offset(-250, 0),
    ),
    Tap(3.2, find.text('Last week')),
    Tap(4.8, find.text('This week')),
    Tap(5.8, find.byType(DayChart), at: const Alignment(0.86, 0.2)),
  ],
);
