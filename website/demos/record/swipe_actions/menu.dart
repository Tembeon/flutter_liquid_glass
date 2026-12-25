import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 5.6,
  still: 2.6,
  fade: 0.4,
  steps: [
    Drag(0.5, 1, find.text('Bo Lind'), by: const Offset(-110, 0)),
    Tap(1.7, find.bySemanticsLabel('Snooze')),
    Tap(3.4, find.bySemanticsLabel('Tomorrow')),
  ],
);
