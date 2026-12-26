import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 5.4,
  still: 0,
  steps: [
    Drag(0.5, 1.4, find.byType(PageView), by: const Offset(-330, 0)),
    Drag(2.6, 3.7, find.byType(PageView), by: const Offset(330, 0)),
  ],
);
