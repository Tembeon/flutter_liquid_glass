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

  testWidgets('setGlassKeyboardInset sets the inset and takes it out of the '
      'bottom padding, as the engine does', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    late MediaQueryData media;
    await tester.pumpWidget(
      MediaQuery.fromView(
        view: tester.view,
        child: Builder(
          builder: (context) {
            media = MediaQuery.of(context);
            return const SizedBox();
          },
        ),
      ),
    );
    tester.setGlassKeyboardInset(20);
    await tester.pump();
    expect(media.viewInsets.bottom, 20);
    expect(media.padding.bottom, 14);
    expect(media.padding.top, 62);
    expect(media.viewPadding.bottom, 34);

    tester.setGlassKeyboardInset(336);
    await tester.pump();
    expect(media.viewInsets.bottom, 336);
    expect(media.padding.bottom, 0);

    tester.setGlassKeyboardInset(0);
    await tester.pump();
    expect(media.viewInsets.bottom, 0);
    expect(media.padding.bottom, 34);
  });
}
