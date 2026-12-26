import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:glass_docs_demos/script.dart';

Do _click(
  double at,
  String sender, {
  int buttons = kPrimaryButton,
  bool shift = false,
}) => Do(at, (tester) async {
  if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.tap(
    find.text(sender),
    kind: PointerDeviceKind.mouse,
    buttons: buttons,
  );
  if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
});

Do _press(double at, LogicalKeyboardKey key) =>
    Do(at, (tester) => tester.sendKeyEvent(key));

final script = Script(
  seconds: 6.4,
  still: 4.2,
  touches: false,
  steps: [
    _click(0.5, 'Bo Lind'),
    _click(1.2, 'Ewa Nowak', shift: true),
    for (final at in [2.0, 2.2, 2.4]) _press(at, LogicalKeyboardKey.arrowUp),
    _click(3.2, 'Dag Berg', shift: true),
    _click(3.7, 'Cleo Marsh', buttons: kSecondaryButton),
    _press(5, LogicalKeyboardKey.escape),
    _click(5.4, 'Ada Holm'),
  ],
);
