import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 5,
  still: 1.6,
  steps: [
    Tap(0.4, find.byType(GlassButton)),
    Tap(1.9, find.text('Change servings')),
    Tap(3.4, find.text('Four')),
  ],
);
