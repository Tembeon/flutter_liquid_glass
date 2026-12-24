import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/motion_follow/ruler.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 6.4,
  still: 1.2,
  steps: [
    Drag(
      0.5,
      0.9,
      find.byType(Ruler),
      by: const Offset(-110, 0),
      lift: 0,
      curve: Curves.easeIn,
    ),
    Drag(
      3.2,
      3.6,
      find.byType(Ruler),
      by: const Offset(110, 0),
      lift: 0,
      curve: Curves.easeIn,
    ),
  ],
);
