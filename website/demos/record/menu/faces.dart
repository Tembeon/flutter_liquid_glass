import 'package:apple_liquid_glass/raw.dart';
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 6,
  still: 2,
  steps: [
    Drag(
      0.5,
      2.6,
      find.byType(RawGlassButton),
      by: const Offset(0, 130),
      lift: 0.7,
    ),
    Tap(3.7, find.byType(RawGlassButton)),
    Tap(4.7, find.text('Ada')),
  ],
);
