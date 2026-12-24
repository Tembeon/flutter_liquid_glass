import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 7,
  still: 1.7,
  fade: 0.4,
  steps: [
    Drag(0.4, 2.2, find.text('Ada'), to: find.text('Hut'), lift: 0.7),
    Drag(3, 3.7, find.text('Noor Haddad'), by: const Offset(150, 0)),
    Tap(4.6, find.text('Pin')),
  ],
);
