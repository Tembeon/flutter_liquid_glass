import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/demos/blocks/slide_to_pay.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 8,
  still: 1.4,
  fade: 0.4,
  steps: [
    Tap(0.5, find.byType(CardHand)),
    Tap(1.8, find.byType(CardHand), at: const Alignment(0.62, 0.1)),
    Drag(
      2.9,
      3.9,
      find.byType(SlideToConfirm),
      at: const Alignment(-0.85, 0),
      by: const Offset(310, 0),
    ),
    Tap(5.6, find.byType(CardHand)),
    Tap(6.6, find.text('Everyday').first),
  ],
);
