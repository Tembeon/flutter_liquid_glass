import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 5,
  still: 0.66,
  steps: [
    Tap(0.5, find.text('Sleep')),
    Tap(1.5, find.text('Heart')),
    Tap(2.5, find.text('Heart')),
    Tap(2.68, find.text('Heart')),
    Tap(2.95, find.text('Heart')),
    Tap(3.8, find.text('Sleep')),
  ],
);
