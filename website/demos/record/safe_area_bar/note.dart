import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/widgets.dart';
import 'package:glass_docs_demos/script.dart';

const _text =
    '# Kiln day\n'
    'Load it on Friday, cones on the middle shelf.\n'
    '- celadon bowls\n'
    '- the tall jar\n'
    'Keys are with ';

final script = Script(
  seconds: 9,
  still: 2.8,
  fade: 0.4,
  steps: [
    Tap(0.5, find.byType(GlassTextField), at: const Alignment(-0.1, 0.9)),
    Do(1.4, (tester) => tester.testTextInput.enterText('$_text@')),
    Do(2.2, (tester) => tester.testTextInput.enterText('$_text@M')),
    Tap(3, find.text('Mira')),
    Tap(4.2, find.byIcon(CupertinoIcons.textformat)),
    Tap(5.4, find.text('Heading')),
    Tap(6.6, find.byIcon(CupertinoIcons.keyboard)),
    Tap(7.8, find.byIcon(CupertinoIcons.checkmark)),
  ],
);
