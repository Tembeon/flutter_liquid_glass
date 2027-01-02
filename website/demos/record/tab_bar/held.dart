import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:glass_docs_demos/script.dart';

Finder _tab(String label) => find.descendant(
  of: find.byType(GlassTabBar),
  matching: find.text(label),
);

final script = Script(
  seconds: 6,
  still: 2.2,
  fade: 0.4,
  steps: [
    Press(0.4, 1.9, _tab('Library')),
    Tap(2.6, find.text('Lakes')),
    Tap(4.4, _tab('Library')),
  ],
);
