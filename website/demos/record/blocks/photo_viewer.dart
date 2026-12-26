import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/blocks/photo_viewer.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 9.6,
  still: 1.8,
  steps: [
    Tap(0.5, find.byType(Image).at(4)),
    Drag(
      2,
      2.4,
      find.byType(ZoomablePhoto),
      by: const Offset(-260, 0),
      lift: 0,
      curve: Curves.easeIn,
    ),
    for (final side in [-1.0, 1.0]) ...[
      Drag(
        3.6,
        5,
        find.byType(ZoomablePhoto),
        at: Alignment(0.15 * side, 0),
        by: Offset(110 * side, 30 * side),
      ),
      Drag(
        5.8,
        6.8,
        find.byType(ZoomablePhoto),
        at: Alignment(0.7 * side, 0),
        by: Offset(-110 * side, 0),
      ),
    ],
    Drag(
      7.6,
      8.3,
      find.byType(ZoomablePhoto),
      by: const Offset(20, 260),
    ),
  ],
);
