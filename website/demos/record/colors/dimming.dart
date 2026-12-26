import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 4.4,
  still: 1.8,
  steps: [
    Tap(0.5, find.text('Tides tonight')),
    Tap(2.8, find.byType(Overlay), at: const Alignment(0, -0.6)),
  ],
);
