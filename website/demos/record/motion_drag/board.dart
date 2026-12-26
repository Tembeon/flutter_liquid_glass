import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 6,
  still: 1.9,
  steps: [
    Drag(
      0.4,
      2.2,
      find.text('Repot the fig'),
      to: find.text('Label the seeds'),
      lift: 0.7,
    ),
    Drag(
      3.4,
      5.1,
      find.text('Repot the fig'),
      to: find.text('Buy soil'),
      lift: 0.7,
    ),
  ],
);
