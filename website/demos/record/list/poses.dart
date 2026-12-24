import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 4.6,
  still: 0.86,
  steps: [
    Tap(0.7, find.text('Next day')),
    Tap(2.7, find.text('Next day')),
  ],
);
