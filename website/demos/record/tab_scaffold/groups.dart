import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 7.4,
  still: 4.9,
  steps: [
    Tap(0.5, find.text('Albums')),
    Tap(1.8, find.text('Albums')),
    Press(3.2, 4.3, find.text('Lakes')),
    Tap(5.7, find.byType(GridView).first, at: const Alignment(0.6, 0.6)),
  ],
);
