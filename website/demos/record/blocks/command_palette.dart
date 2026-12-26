import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:flutter/services.dart';
import 'package:glass_docs_demos/script.dart';

final script = Script(
  seconds: 7,
  still: 1.6,
  steps: [
    Tap(0.4, find.byIcon(CupertinoIcons.command)),
    for (final start in [1.8, 2.2, 2.6])
      Do(start, (tester) => tester.sendKeyEvent(LogicalKeyboardKey.arrowDown)),
    const Type(3.1, 3.6, 'note'),
    Do(4.2, (tester) => tester.sendKeyEvent(LogicalKeyboardKey.arrowDown)),
    Do(4.8, (tester) => tester.sendKeyEvent(LogicalKeyboardKey.escape)),
  ],
);
