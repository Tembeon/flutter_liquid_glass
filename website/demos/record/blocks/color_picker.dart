import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/blocks/color_picker.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 6.6,
  still: 2.6,
  steps: [
    Tap(0.5, find.byType(ColorWell)),
    Drag(
      1.5,
      3.4,
      find.byType(ColorGrid),
      at: const Alignment(-0.7, 0),
      by: const Offset(190, 40),
    ),
    Tap(4, find.byType(ColorGrid), at: const Alignment(-0.75, 0.2)),
    Tap(5, find.text('New list')),
  ],
);
