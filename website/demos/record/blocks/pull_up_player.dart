import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/blocks/pull_up_player.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 7,
  still: 1.35,
  steps: [
    Drag(
      0.5,
      1.9,
      find.byType(MiniRow),
      by: const Offset(0, -420),
    ),
    Drag(
      4.6,
      5,
      find.byType(OpenPlayer),
      by: const Offset(0, 260),
      at: const Alignment(0, -0.5),
      curve: Curves.easeIn,
      lift: 0.02,
    ),
  ],
);
