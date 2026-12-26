import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 4.6,
  still: 1.4,
  fade: 0.4,
  steps: [
    Tap(0.8, find.text('Pond')),
    Tap(2.2, find.text('Pond')),
    Tap(2.42, find.text('Pond')),
  ],
);
