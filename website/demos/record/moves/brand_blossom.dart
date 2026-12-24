import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/moves/brand_blossom.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 6,
  still: 0.92,
  steps: [
    Tap(0.5, find.byType(BrandBlossom)),
    Drag(
      2,
      3.2,
      find.byType(BrandBlossom),
      at: const Alignment(0.55, -0.32),
      by: const Offset(64, -40),
      lift: 0.2,
    ),
    Tap(4.2, find.byType(BrandBlossom)),
  ],
);
