import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/lenses/loupe.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 4.6,
  still: 1.6,
  steps: [
    Drag(
      0.5,
      3.4,
      find.byType(TideChart),
      at: const Alignment(-0.7, 0),
      by: const Offset(220, 0),
      lift: 0.4,
    ),
  ],
);
