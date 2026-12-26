import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/apps/map_pins.dart';
import 'package:glass_docs_demos/script.dart';

final _map = find.byType(HarbourMap);

final script = Script(
  seconds: 7.6,
  still: 4.4,
  fade: 0.4,
  steps: [
    // Two fingers draw the map together, and part it again.
    Drag(
      0.5,
      1.4,
      _map,
      at: const Alignment(-0.7, -0.35),
      by: const Offset(75, 90),
    ),
    Drag(
      0.5,
      1.4,
      _map,
      at: const Alignment(0.7, 0.45),
      by: const Offset(-75, -90),
    ),
    Drag(
      2,
      2.9,
      _map,
      at: const Alignment(-0.32, -0.12),
      by: const Offset(-75, -90),
    ),
    Drag(
      2,
      2.9,
      _map,
      at: const Alignment(0.32, 0.22),
      by: const Offset(75, 90),
    ),
    Tap(3.5, _map, at: const Alignment(0.51, -0.16)),
    // The card goes along with the map.
    Drag(
      4.6,
      5.4,
      _map,
      at: const Alignment(-0.3, 0.6),
      by: const Offset(-70, 60),
      lift: 0.05,
    ),
    Tap(6.7, _map, at: const Alignment(-0.9, 0.9)),
  ],
);
