import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 8.4,
  still: 1.7,
  steps: [
    Drag(
      0.5,
      1.4,
      find.byType(ListView),
      by: const Offset(0, -150),
      at: const Alignment(0.4, 0.5),
      lift: 0.1,
    ),
    Tap(2.2, find.text('Beetroot')),
    Drag(
      3.8,
      5,
      find.byType(GlassPageScaffold).last,
      by: const Offset(330, 0),
      at: const Alignment(-0.985, 0.2),
      lift: 0.1,
    ),
    Drag(
      5.8,
      6.6,
      find.byType(ListView),
      by: const Offset(0, 190),
      at: const Alignment(0.4, -0.2),
      lift: 0.1,
    ),
  ],
);
