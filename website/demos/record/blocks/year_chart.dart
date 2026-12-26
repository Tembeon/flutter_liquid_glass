import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/blocks/year_chart.dart';
import 'package:glass_docs_demos/script.dart';

final Finder _chart = find.byType(YearChart);

final script = Script(
  seconds: 9.4,
  still: 1.6,
  fade: 0.4,
  steps: [
    // One finger reads.
    Drag(
      0.5,
      2.3,
      _chart,
      at: const Alignment(-0.6, 0.1),
      by: const Offset(170, 0),
      lift: 0.4,
    ),
    // Two choose a span.
    for (final (side, by) in [(-0.7, 60.0), (0.3, 80.0)])
      Drag(
        3,
        4.8,
        _chart,
        at: Alignment(side, 0.1),
        by: Offset(by, 0),
        lift: 0.4,
      ),
    // Two that close go to the year.
    for (final (side, by) in [(-0.85, 135.0), (0.85, -135.0)])
      Drag(
        5.4,
        6.9,
        _chart,
        at: Alignment(side, 0.1),
        by: Offset(by, 0),
        lift: 0.02,
        curve: Curves.easeOut,
      ),
    Tap(8, find.text('W')),
  ],
);
