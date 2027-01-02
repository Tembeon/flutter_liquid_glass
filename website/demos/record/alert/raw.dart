import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 8.5,
  still: 2.9,
  steps: [
    Tap(0.5, find.text('Walk on')),
    Drag(
      2.3,
      4.1,
      find.text('Turn back'),
      to: find.text('Summit'),
      lift: 0.4,
    ),
    Tap(5.6, find.text('Up to the summit')),
    Tap(6.9, find.text('Turn back')),
  ],
);
