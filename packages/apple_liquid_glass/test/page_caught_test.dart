// A page that a finger let go of and that is on its way back is still the
// finger's: another touch takes it where it is.
import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'presentations/support.dart' show backGesture;
import 'support/device_time.dart';

void main() {
  for (final (way, zooms) in [('slides', false), ('zooms', true)]) {
    testWidgets('a finger catches a page that $way back from a pop let go of', (
      tester,
    ) async {
      final now = pinDeviceTime(tester);
      GlassTestWindows.iPhone.apply(tester);
      final page = await _Page.open(tester, zooms: zooms);

      final first = await tester.createGesture(pointer: 1);
      await first.down(const Offset(5, 300), timeStamp: now());
      Future<void> move(TestGesture finger, double dx, int moves) async {
        for (var i = 0; i < moves; i++) {
          await finger.moveBy(Offset(dx, 0), timeStamp: now());
          await tester.pump(glassPumpStep);
        }
      }

      await move(first, 15, 8);
      await move(first, -3, 8);
      await first.up(timeStamp: now());
      await tester.pump(glassPumpStep);
      final returning = page.out;
      expect(returning, greaterThan(20));

      final second = await tester.createGesture(pointer: 2);
      await second.down(const Offset(100, 300), timeStamp: now());
      await move(second, 12, 12);
      expect(page.navigator.userGestureInProgress, isTrue);
      expect(find.text('below'), findsWidgets);
      // Held, it stays with the finger.
      final held = page.out;
      expect(held, greaterThan(returning));
      await tester.pumpMotionFrames(40);
      expect(page.out, closeTo(held, zooms ? 30 : 0.5));
      expect(page.navigator.userGestureInProgress, isTrue);

      await second.cancel(timeStamp: now());
      await tester.settleMotion();
      expect(page.out, closeTo(0, 0.5));
      expect(page.navigator.userGestureInProgress, isFalse);
    });
  }

  testWidgets("a finger catches a page that Android's back gesture let go of", (
    tester,
  ) async {
    final now = pinDeviceTime(tester);
    GlassTestWindows.iPhone.apply(tester);
    final page = await _Page.open(tester, zooms: false);
    await backGesture(tester, 'startBackGesture');
    await backGesture(tester, 'updateBackGestureProgress', progress: 0.7);
    await tester.pump(glassPumpStep);
    await backGesture(tester, 'cancelBackGesture');
    await tester.pumpMotionFrames(2);
    expect(page.out, greaterThan(20));

    final finger = await tester.createGesture();
    await finger.down(const Offset(300, 300), timeStamp: now());
    for (var i = 0; i < 6; i++) {
      await finger.moveBy(const Offset(12, 0), timeStamp: now());
      await tester.pump(glassPumpStep);
    }
    final held = page.out;
    await tester.pumpMotionFrames(40);
    expect(page.out, closeTo(held, 0.5));
    expect(page.navigator.userGestureInProgress, isTrue);
    await finger.cancel(timeStamp: now());
    await tester.settleMotion();
    expect(page.out, closeTo(0, 0.5));
    expect(page.navigator.userGestureInProgress, isFalse);
  });
}

class _Page._(final WidgetTester _tester, final double _rest) {
  static Future<_Page> open(WidgetTester tester, {required bool zooms}) async {
    final source = MotionSource();
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: GlassZoomSource(
            source: source,
            child: const SizedBox.square(dimension: 100, child: Text('below')),
          ),
        ),
      ),
    );
    unawaited(
      Navigator.of(tester.element(find.text('below'))).push(
        GlassPageRoute<void>(
          source: zooms ? source : null,
          builder: (_) => const Center(child: Text('page')),
        ),
      ),
    );
    await tester.settleMotion();
    return _Page._(tester, tester.getTopLeft(find.text('page')).dx);
  }

  NavigatorState get navigator => _tester.state(find.byType(Navigator));

  /// How far the page stands from its place.
  double get out => _tester.getTopLeft(find.text('page')).dx - _rest;
}
