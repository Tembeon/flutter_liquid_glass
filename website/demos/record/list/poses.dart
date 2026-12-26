import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 4.6,
  fade: 0.4,
  still: 1.2,
  steps: [
    Tap(0.7, find.text('Next day')),
    Tap(2.7, find.text('Next day')),
  ],
);
