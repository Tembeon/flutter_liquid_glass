import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/blocks/price_range.dart';
import 'package:glass_docs_demos/script.dart';

Drag _thumb(double start, double end, double at, double by) => Drag(
  start,
  end,
  find.byType(RangeSlider),
  at: Alignment(at, 0.54),
  by: Offset(by, 0),
);

final script = Script(
  seconds: 5.6,
  still: 1.2,
  steps: [
    _thumb(0.5, 1.5, 0.23, -68),
    _thumb(2, 2.8, -0.57, -34),
    _thumb(3.2, 4, -0.8, 34),
    _thumb(4.1, 5, -0.23, 68),
  ],
);
