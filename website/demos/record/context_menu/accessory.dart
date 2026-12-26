import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 4.4,
  still: 2,
  fade: 0.4,
  steps: [
    Press(0.4, 1.5, find.byType(GlassContextMenu)),
    Tap(2.6, find.bySemanticsLabel('Love')),
  ],
);
