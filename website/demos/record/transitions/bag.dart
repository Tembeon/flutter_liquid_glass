import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 5.2,
  still: 0.64,
  steps: [
    Tap(0.4, find.byType(Icon)),
    Tap(1.5, find.byType(GlassButton)),
    Tap(2.7, find.byType(GlassButton)),
    Tap(2.95, find.byType(GlassButton)),
    Tap(4.2, find.byType(Icon)),
  ],
);
