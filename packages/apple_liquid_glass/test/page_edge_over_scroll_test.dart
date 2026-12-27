import 'dart:ui' show GestureSettings;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A finger on the leading edge of a page is the swipe back's, however fast it
/// starts, also over what scrolls sideways; anywhere else the scroll view has
/// it.
void main() {
  late GlobalKey<NavigatorState> navigator;
  late PageController photos;

  Future<void> open(
    WidgetTester tester, {
    required bool zooms,
    TextDirection textDirection = TextDirection.ltr,
    double? touchSlop,
  }) async {
    GlassTestWindows.iPhone.apply(tester);
    if (touchSlop != null) {
      tester.view.gestureSettings = GestureSettings(
        physicalTouchSlop: touchSlop * tester.view.devicePixelRatio,
      );
      addTearDown(tester.view.resetGestureSettings);
    }
    navigator = GlobalKey<NavigatorState>();
    photos = PageController(initialPage: 1);
    addTearDown(photos.dispose);
    final source = MotionSource();
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        textDirection: textDirection,
        home: Center(
          child: GlassZoomSource(source: source, child: const Text('Home')),
        ),
      ),
    );
    navigator.currentState!.push(
      GlassPageRoute<void>(
        source: zooms ? source : null,
        builder: (_) => PageView(
          controller: photos,
          children: [
            for (var i = 0; i < 3; i++)
              ListView(
                children: [
                  for (var row = 0; row < 40; row++)
                    SizedBox(height: 44, child: Text('Photo $i, line $row')),
                ],
              ),
          ],
        ),
      ),
    );
    await tester.settleMotion();
  }

  Future<void> pull(WidgetTester tester, Offset from, Offset step) async {
    final finger = await tester.startGesture(from);
    for (var moved = 0.0; moved < 280; moved += step.distance) {
      await finger.moveBy(step);
      await tester.pump(glassPumpStep);
    }
    await finger.up();
    await tester.settleMotion();
  }

  for (final zooms in [false, true]) {
    final how = zooms ? 'zoomed' : 'pushed';
    for (final (slop, steps) in [
      (null, [3.0, 10.0, 24.0]),
      // Android's.
      (8.0, [1.0, 3.0, 10.0, 24.0]),
    ]) {
      for (final step in steps) {
        testWidgets('a swipe from the edge pops a $how page of photos side by '
            'side, $step points a move${slop == null ? '' : ', over a scroll '
                      'view that takes a finger after $slop'}', (
          tester,
        ) async {
          await open(tester, zooms: zooms, touchSlop: slop);
          await pull(tester, const Offset(4, 500), Offset(step, 0));
          expect(navigator.currentState!.canPop(), isFalse);
        });
      }
    }

    testWidgets('and right to left from the right edge ($how)', (tester) async {
      await open(tester, zooms: zooms, textDirection: TextDirection.rtl);
      await pull(tester, const Offset(398, 500), const Offset(-24, 0));
      expect(navigator.currentState!.canPop(), isFalse);
    });

    testWidgets(
      'a $how page leaves the photos a finger away from the edge, and '
      'one on it that goes outward or along it',
      (tester) async {
        await open(tester, zooms: zooms);
        await pull(tester, const Offset(100, 500), const Offset(24, 0));
        expect(navigator.currentState!.canPop(), isTrue);
        expect(photos.page, 0);

        await pull(tester, const Offset(38, 500), const Offset(-24, 0));
        expect(navigator.currentState!.canPop(), isTrue);
        expect(photos.page, 1);

        await pull(tester, const Offset(4, 600), const Offset(0, -24));
        expect(navigator.currentState!.canPop(), isTrue);
        expect(photos.page, 1);
        expect(find.text('Photo 1, line 0'), findsNothing);
      },
    );
  }
}
