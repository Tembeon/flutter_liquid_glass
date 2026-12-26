import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 7,
  still: 3.3,
  steps: [
    Tap(0.4, find.byType(GlassTextField)),
    const Type(0.9, 1.3, 'Id'),
    Tap(1.8, find.text('Ida Holm')),
    const Type(2.4, 3, '\u200BPim,'),
    Do(4.1, (tester) => tester.testTextInput.enterText('')),
    Do(4.9, (tester) => tester.testTextInput.enterText('')),
    Tap(5.5, find.text('Ida Holm')),
    Tap(6, find.text('Ida Holm')),
  ],
);
