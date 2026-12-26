import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/script.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

final script = Script(
  seconds: 5,
  still: 2.1,
  steps: [
    Drag(
      0.5,
      2.2,
      find.byType(LiquidGlass).last,
      by: const Offset(62, 0),
      lift: 0.2,
    ),
    Drag(
      2.9,
      4.2,
      find.byType(LiquidGlass).last,
      by: const Offset(-62, 0),
      lift: 0.2,
    ),
  ],
);
