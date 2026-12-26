import 'package:flutter/gestures.dart' hide Drag;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart' show TestGesture;
import 'package:glass_docs_demos/script.dart';

Do _click(
  double at,
  String text, {
  bool shift = false,
  int buttons = kPrimaryButton,
}) => Do(at, (tester) async {
  if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.tap(
    find.text(text).first,
    kind: PointerDeviceKind.mouse,
    buttons: buttons,
  );
  if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
});

Do _press(double at, LogicalKeyboardKey key) =>
    Do(at, (tester) => tester.sendKeyEvent(key));

// The mouse takes [text] by its row and lets go of it on [folder].
List<Do> _carry(double start, double end, String text, String folder) {
  late TestGesture mouse;
  late Offset from;
  late Offset to;
  const moves = 60;
  return [
    Do(start, (tester) async {
      from = tester.getCenter(find.text(text));
      to = tester.getCenter(find.text(folder).first);
      mouse = await tester.startGesture(from, kind: PointerDeviceKind.mouse);
    }),
    for (var i = 1; i <= moves; i++)
      Do(
        start + (end - start) * i / moves,
        (_) => mouse.moveTo(
          Offset.lerp(from, to, Curves.easeInOut.transform(i / moves))!,
        ),
      ),
    Do(end + 0.2, (_) async {
      await mouse.up();
      await mouse.removePointer();
    }),
  ];
}

final script = Script(
  seconds: 9,
  still: 2.8,
  fade: 0.4,
  steps: [
    _click(0.5, 'Bo Lind'),
    _click(1.1, 'Dag Berg', shift: true),
    _click(1.8, 'Cleo Marsh', buttons: kSecondaryButton),
    _press(3.2, LogicalKeyboardKey.escape),
    // The three go into a folder, and come back.
    ..._carry(3.8, 5.2, 'Cleo Marsh', 'Garden'),
    Tap(6.6, find.text('Undo')),
    for (final at in [7.4, 7.6, 7.8]) _press(at, LogicalKeyboardKey.arrowDown),
  ],
);
