import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 4.6,
  still: 2.9,
  fade: 0.4,
  steps: [Tap(2, find.byType(MotionIdle)), Tap(3.4, find.text('Cliff path'))],
);
