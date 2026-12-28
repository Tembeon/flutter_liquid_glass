import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A finger that holds a control of a page while another one swipes the page
/// back. Measured on the iOS 27.3 simulator: the control stays pressed until
/// the page is gone, and does nothing, whenever its finger lifts.
void main() {
  const size = Size(402, 874);

  Future<void> open(
    WidgetTester tester,
    TextDirection direction,
    Widget page,
  ) async {
    tester.view
      ..physicalSize = size * 3
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GlassTestApp(
        textDirection: direction,
        home: const ColoredBox(color: Color(0xFF2040A0)),
      ),
    );
    final navigator = tester.state<NavigatorState>(find.byType(Navigator).last);
    unawaited(navigator.push(GlassPageRoute<void>(builder: (_) => page)));
    await tester.settleMotion();
  }

  // A second finger takes the page by its edge, most of the way or a part of
  // it.
  Future<TestGesture> pull(
    WidgetTester tester,
    TextDirection direction,
    double by,
  ) async {
    final sign = direction == TextDirection.ltr ? 1.0 : -1.0;
    final finger = await tester.startGesture(
      Offset(direction == TextDirection.ltr ? 3 : size.width - 3, 700),
    );
    for (var i = 0; i < 20; i++) {
      await finger.moveBy(Offset(sign * by / 20, 0));
      await tester.pump(glassPumpStep);
    }
    return finger;
  }

  for (final direction in TextDirection.values) {
    group(direction.name, () {
      late WidgetStatesController states;
      late int taps;
      bool pressed() => states.value.contains(WidgetState.pressed);

      Future<TestGesture> hold(WidgetTester tester) async {
        states = WidgetStatesController();
        addTearDown(states.dispose);
        taps = 0;
        await open(
          tester,
          direction,
          Center(
            child: GlassButton(
              statesController: states,
              onPressed: () => taps++,
              child: const Text('Hold'),
            ),
          ),
        );
        final finger = await tester.startGesture(
          tester.getCenter(find.text('Hold')),
        );
        await tester.pumpMotionFrames(20);
        expect(pressed(), isTrue);
        return finger;
      }

      testWidgets('a button stays pressed until its page is gone', (
        tester,
      ) async {
        final finger = await hold(tester);
        final swipe = await pull(tester, direction, 230);
        await swipe.up();
        var frames = 0;
        while (find.text('Hold').evaluate().isNotEmpty) {
          expect(pressed(), isTrue, reason: 'frame $frames of the way out');
          await tester.pump(glassPumpStep);
          frames++;
        }
        expect(frames, greaterThan(5));
        expect(pressed(), isFalse);
        await finger.up();
        await tester.settleMotion();
        expect(taps, 0);
      });

      testWidgets('a button whose finger lifts on the way out is let go, and '
          'does nothing', (tester) async {
        final finger = await hold(tester);
        final swipe = await pull(tester, direction, 230);
        await swipe.up();
        await tester.pump(glassPumpStep);
        await finger.up();
        await tester.pump(glassPumpStep);
        expect(find.text('Hold'), findsOneWidget);
        expect(pressed(), isFalse);
        await tester.settleMotion();
        expect(taps, 0);
      });

      testWidgets('a button is let go once its finger moves off it on the way '
          'out', (tester) async {
        final finger = await hold(tester);
        final swipe = await pull(tester, direction, 230);
        await swipe.up();
        await tester.pump(glassPumpStep);
        await finger.moveBy(const Offset(0, 1));
        await tester.pump(glassPumpStep);
        expect(find.text('Hold'), findsOneWidget);
        expect(pressed(), isFalse);
        await finger.moveBy(const Offset(0, -1));
        await finger.up();
        await tester.settleMotion();
        expect(taps, 0);
      });

      testWidgets('a button of a page that comes back acts', (tester) async {
        final finger = await hold(tester);
        final swipe = await pull(tester, direction, 92);
        await swipe.moveBy(
          Offset(direction == TextDirection.ltr ? -80 : 80, 0),
        );
        await tester.pump(glassPumpStep);
        await swipe.up();
        await tester.settleMotion();
        expect(find.text('Hold'), findsOneWidget);
        expect(pressed(), isTrue);
        await finger.up();
        expect(taps, 1);
      });
    });
  }

  testWidgets('a hold that comes due and a finger that lifts as the page goes '
      'do nothing', (tester) async {
    final heard = <String>[];
    await open(
      tester,
      TextDirection.ltr,
      Center(
        child: GestureDetector(
          onLongPress: () => heard.add('around'),
          child: InputRegion(
            interactions: [
              PressInteraction(
                role: InteractionRole.content,
                onHighlightChanged: (_, {required highlighted}) =>
                    heard.add(highlighted ? 'on' : 'off'),
                onTap: (_) => heard.add('tap'),
              ),
              LongPressInteraction(
                duration: 0.6,
                onStart: (_) => heard.add('hold'),
              ),
            ],
            child: const SizedBox(width: 390, height: 60, child: Text('Row')),
          ),
        ),
      ),
    );
    final finger = await tester.startGesture(
      tester.getTopRight(find.byType(InputRegion).last) + const Offset(-4, 30),
    );
    await tester.pump(glassPumpStep);
    tester.state<NavigatorState>(find.byType(Navigator).last).pop();
    await tester.pump(glassPumpStep);
    expect(heard, ['on']);
    await tester.pumpMotionFrames(50);
    await finger.up();
    await tester.settleMotion();
    expect(heard, ['on', 'off']);
  });
}
