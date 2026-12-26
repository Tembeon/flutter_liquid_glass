import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 9,
  still: 0.2,
  steps: [
    Drag(
      0.5,
      1.7,
      find.byType(GlassSlider),
      at: const Alignment(0.2, 0),
      by: const Offset(-90, 0),
    ),
    Tap(2.3, find.text('Glass')),
    Drag(
      3.3,
      4.5,
      find.byType(GlassSlider),
      at: const Alignment(-0.35, 0),
      by: const Offset(90, 0),
    ),
    Tap(5.2, find.text('Ink')),
    Press(6.2, 6.9, find.byType(GlassButton).first),
    Tap(7.3, find.byType(GlassSwitch)),
    Tap(8.1, find.byType(GlassSwitch)),
  ],
);
