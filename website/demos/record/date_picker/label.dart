import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 5.4,
  still: 1.6,
  fade: 0.4,
  steps: [
    Tap(0.5, find.byType(GlassCompactDatePicker)),
    Tap(2.2, find.text('19')),
    Tap(3.6, find.byType(Overlay), at: const Alignment(0.95, 0.95)),
  ],
);
