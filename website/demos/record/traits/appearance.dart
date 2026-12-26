import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/script.dart';

final _slider = find.byType(GlassSlider);

final script = Script(
  seconds: 6,
  still: 1.7,
  steps: [
    Drag(
      0.5,
      1.9,
      _slider,
      at: const Alignment(-0.53, 0),
      by: const Offset(135, 0),
      lift: 0.3,
    ),
    Tap(2.4, find.text('Dark')),
    Drag(
      3.2,
      4.4,
      _slider,
      // The thumb trails the finger: it stands short of where that let go.
      at: const Alignment(0.14, 0),
      by: const Offset(-135, 0),
      lift: 0.3,
    ),
    Tap(4.8, find.text('System')),
  ],
);
