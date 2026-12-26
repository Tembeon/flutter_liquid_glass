import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 6,
  fade: 0.4,
  still: 1.7,
  steps: [
    Drag(
      0.4,
      2,
      find.text('Seed catalog'),
      to: find.text('Garden'),
      lift: 0.7,
    ),
    Drag(
      2.6,
      4.2,
      find.text('Water bill'),
      to: find.text('Bills'),
      lift: 0.7,
    ),
    Tap(4.9, find.text('Start over')),
  ],
);
