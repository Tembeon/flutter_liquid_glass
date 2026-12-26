import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:glass_docs_demos/script.dart';

final Finder _buttons = find.byType(GlassButton);

final script = Script(
  seconds: 4.4,
  still: 0.86,
  fade: 0.4,
  steps: [
    Tap(0.5, _buttons),
    Tap(1.7, _buttons.at(1)),
    Tap(1.95, _buttons.at(1)),
    Tap(2.2, _buttons.at(1)),
  ],
);
