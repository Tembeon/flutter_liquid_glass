import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/script.dart';

Finder _cover(int i) => find.byType(Image).at(i);

final script = Script(
  seconds: 4.4,
  still: 1.2,
  steps: [
    Tap(0.5, _cover(1)),
    Tap(1.6, _cover(3)),
    Tap(1.85, _cover(2)),
    Tap(3.2, _cover(2)),
  ],
);
