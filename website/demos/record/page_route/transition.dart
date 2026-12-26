import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/script.dart';

const _edge = Alignment(-0.98, 0.2);

final script = Script(
  seconds: 6.4,
  still: 0.72,
  steps: [
    Tap(0.5, find.text('Low water')),
    Drag(
      1.9,
      3.4,
      find.byType(GlassPageScaffold).last,
      by: const Offset(150, 0),
      at: _edge,
      lift: 0.2,
      curve: Curves.easeOut,
    ),
    Drag(
      4.3,
      5.3,
      find.byType(GlassPageScaffold).last,
      by: const Offset(330, 0),
      at: _edge,
      lift: 0.2,
      curve: Curves.easeInOutSine,
    ),
  ],
);
