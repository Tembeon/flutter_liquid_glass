import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/tooltip/raw.dart';
import 'package:glass_docs_demos/script.dart';

import '_mouse.dart';

final _hall = find.byType(SeatPlan);

final script = Script(
  seconds: 5.6,
  still: 1.6,
  steps: mouse([
    (0, _hall, const Offset(204, -24)),
    (0.8, _hall, const Offset(85, 17)),
    (2.2, _hall, const Offset(391, 119)),
    (3.6, _hall, const Offset(17, 85)),
    (4.8, _hall, const Offset(204, -24)),
  ]),
);
