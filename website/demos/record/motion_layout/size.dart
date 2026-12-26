import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 4.6,
  still: 1.4,
  steps: [
    Tap(0.5, find.text('Can I change my seat?')),
    Tap(1.8, find.text('May I bring my bike?')),
    Tap(3, find.text('May I bring my bike?')),
    Tap(3.18, find.text('May I bring my bike?')),
    Tap(3.45, find.text('May I bring my bike?')),
  ],
);
