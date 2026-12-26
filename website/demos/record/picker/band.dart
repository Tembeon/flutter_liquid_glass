import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 4.6,
  steps: [
    Drag(0.5, 1.2, find.byType(GlassPicker), by: const Offset(0, -64)),
    Drag(2.7, 3.4, find.byType(GlassPicker), by: const Offset(0, 64)),
  ],
);
