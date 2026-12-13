import 'dart:async';

import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(microseconds: 16667);
const _contentKey = Key('content');

void _tablet(WidgetTester tester) {
  const size = Size(834, 1210);
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  tester.view.padding = const FakeViewPadding(top: 32 * 2, bottom: 20 * 2);
  tester.view.viewPadding = const FakeViewPadding(top: 32 * 2, bottom: 20 * 2);
  tester.view.display.size = size * 2;
  tester.view.display.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  addTearDown(tester.view.display.reset);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 90; i++) {
    await tester.pump(_frame);
  }
}

Future<void> _presentCard(
  WidgetTester tester, {
  required WidgetBuilder builder,
  GlassTestKeyboard? keyboardReader,
  ValueChanged<String?>? onResult,
}) async {
  await tester.pumpWidget(
    WidgetsApp(
      color: const Color(0xFF000000),
      pageRouteBuilder: <T>(settings, builder) =>
          GlassPageRoute<T>(builder: builder, settings: settings),
      builder: (context, child) => GlassScope(
        renderer: const FlatGlassRenderer(),
        keyboardReader: keyboardReader,
        child: child!,
      ),
      home: Builder(
        builder: (context) => Align(
          alignment: Alignment.topCenter,
          child: GestureDetector(
            onTap: () => unawaited(
              showGlassSheet<String>(
                context,
                builder: builder,
                sizing: GlassSheetSizing.form,
              ).then((value) => onResult?.call(value)),
            ),
            child: const Text('present'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('present'));
  await _settle(tester);
}

void main() {
  setUp(MotionClock.debugReset);

  testWidgets("a card's content keyboard inset is what the keyboard covers "
      'of the card where it is drawn in each frame, as the keyboard shows '
      'and hides', (tester) async {
    _tablet(tester);
    final reader = GlassTestKeyboard();
    var inset = -1.0;
    await _presentCard(
      tester,
      keyboardReader: reader,
      builder: (context) {
        inset = MediaQuery.viewInsetsOf(context).bottom;
        return const SizedBox.expand(key: _contentKey);
      },
    );
    final frames = <String>[];
    Future<void> follow(List<double> keyboard) async {
      for (final height in keyboard) {
        tester.view.viewInsets = FakeViewPadding(bottom: height * 2);
        await tester.pump(_frame);
        final bottom = tester.getRect(find.byKey(_contentKey)).bottom;
        final covered = math.max(0, height - (1210 - bottom));
        if ((inset - covered).abs() > 0.01) {
          frames.add(
            'keyboard $height, card bottom $bottom: inset $inset, '
            'covered $covered',
          );
        }
      }
    }

    reader.announce(
      const GlassKeyboard(
        phase: GlassKeyboardPhase.showing,
        restHeight: 400,
        duration: Duration(milliseconds: 250),
      ),
    );
    await follow([
      for (var i = 0; i < 4; i++) 0,
      for (var i = 1; i <= 16; i++) 25.0 * i,
    ]);
    reader.announce(
      const GlassKeyboard(phase: GlassKeyboardPhase.shown, restHeight: 400),
    );
    await follow([for (var i = 0; i < 60; i++) 400]);
    expect(tester.getRect(find.byKey(_contentKey)).bottom, lessThan(810));
    expect(inset, 0);
    reader.announce(
      const GlassKeyboard(
        phase: GlassKeyboardPhase.hiding,
        restHeight: 0,
        duration: Duration(milliseconds: 250),
      ),
    );
    await follow([
      for (var i = 0; i < 6; i++) 400,
      for (var i = 1; i <= 16; i++) 400 - 25.0 * i,
      for (var i = 0; i < 30; i++) 0,
    ]);
    expect(frames, isEmpty);
  });

  testWidgets("a fast swipe down on a card's list too short to scroll "
      'dismisses the card: the list takes no drag it has no room for', (
    tester,
  ) async {
    _tablet(tester);
    String? result = 'pending';
    await _presentCard(
      tester,
      onResult: (value) => result = value,
      builder: (context) => ListView(
        key: _contentKey,
        controller: GlassSheet.scrollControllerOf(context),
        children: const [SizedBox(height: 100, child: Text('one row'))],
      ),
    );
    final card = tester.getRect(find.byKey(_contentKey));
    expect(card.size, const Size(580, 660));
    const speed = 1500.0;
    final step = speed * _frame.inMicroseconds / 1e6;
    final finger = await tester.createGesture();
    var time = Duration.zero;
    await finger.down(card.center, timeStamp: time);
    for (var i = 0; i < 6; i++) {
      time += _frame;
      await finger.moveBy(Offset(0, step), timeStamp: time);
      await tester.pump(_frame);
    }
    await finger.up(timeStamp: time);
    await _settle(tester);
    expect(result, isNull);
  });
}
