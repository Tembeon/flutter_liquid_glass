import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/laws/sidebar.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 4,
  fade: 0.4,
  still: 1.4,
  steps: [
    for (final at in [0.5, 1.6, 1.74, 3.0])
      Tap(at, find.byType(ToolPanel), at: const Alignment(0.4, 0.8)),
  ],
);
