import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _bar = Key('bar');

void main() {
  setUp(MotionClock.debugReset);

  testWidgets('raiseGlassKeyboard, dragGlassKeyboard and lowerGlassKeyboard '
      'move a keyboard bar as iOS moves the keyboard', (tester) async {
    tester.view
      ..physicalSize = const Size(402, 874) * 3
      ..devicePixelRatio = 3
      ..viewPadding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3)
      ..padding = const FakeViewPadding(top: 62 * 3, bottom: 34 * 3);
    addTearDown(tester.view.reset);
    final keyboard = GlassTestKeyboard();
    late GlassKeyboardPhase phase;
    await tester.pumpWidget(
      MediaQuery.fromView(
        view: tester.view,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: GlassTestScope(
            keyboardReader: keyboard,
            child: GlassKeyboardBar(
              bar: const SizedBox(key: _bar, height: 50),
              child: Builder(
                builder: (context) {
                  phase = GlassKeyboard.of(context).phase;
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      ),
    );
    double bottom() => tester.getRect(find.byKey(_bar)).bottom;
    expect(bottom(), 874 - 34);

    await tester.raiseGlassKeyboard(keyboard, height: 336);
    expect(phase, GlassKeyboardPhase.shown);
    expect(bottom(), 874 - 336 - 8);

    await tester.dragGlassKeyboard(keyboard, [300, 240, 200]);
    expect(phase, GlassKeyboardPhase.interactive);
    expect(bottom(), 874 - 200 - 8);
    expect(keyboard.reads.last.height, 200);

    await tester.lowerGlassKeyboard(keyboard);
    expect(phase, GlassKeyboardPhase.hidden);
    expect(bottom(), 874 - 34);
  });
}
