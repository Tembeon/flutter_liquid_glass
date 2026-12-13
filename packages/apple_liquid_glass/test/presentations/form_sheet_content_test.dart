import 'dart:async';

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
