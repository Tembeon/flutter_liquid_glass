import 'dart:ui' show Tristate;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_docs_demos/demos/blocks/slide_to_pay.dart';

void main() {
  setUp(MotionClock.debugReset);

  Future<void> pump(
    WidgetTester tester, {
    TextDirection direction = TextDirection.ltr,
  }) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        textDirection: direction,
        builder: (context, page) => GlassToaster(child: page!),
        home: const PayPage(),
      ),
    );
    await tester.settleMotion();
  }

  // Slides the knob by [share] of the track, the way the text reads.
  Future<void> slide(WidgetTester tester, double share) async {
    final track = tester.getRect(find.byType(SlideToConfirm));
    final rtl =
        Directionality.of(tester.element(find.byType(SlideToConfirm))) ==
        TextDirection.rtl;
    await tester.timedDragFrom(
      rtl
          ? track.centerRight - const Offset(32, 0)
          : track.centerLeft + const Offset(32, 0),
      Offset(track.width * share * (rtl ? -1 : 1), 0),
      const Duration(milliseconds: 500),
    );
    await tester.settleMotion();
  }

  for (final direction in TextDirection.values) {
    testWidgets('only a whole slide pays, ${direction.name}', (tester) async {
      await pump(tester, direction: direction);
      await slide(tester, 0.5);
      expect(find.text('42.50 paid'), findsNothing);
      await slide(tester, 0.9);
      expect(find.text('42.50 paid'), findsOneWidget);
    });
  }

  testWidgets('a tap fans the hand out, a tap on a card picks it', (
    tester,
  ) async {
    await pump(tester);
    final hand = tester.getCenter(find.byType(CardHand));
    await tester.tapAt(hand);
    await tester.settleMotion();
    await tester.tapAt(hand + const Offset(130, 20));
    await tester.settleMotion();
    expect(find.glassListRow('From'), findsOneWidget);
    expect(find.text('Shared'), findsNWidgets(2));
  });

  testWidgets('the keyboard picks a card and pays', (tester) async {
    await pump(tester);
    Future<void> key(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.settleMotion();
    }

    Future<void> press(String label) async {
      final target = find.bySemanticsLabel(label);
      for (var i = 0; i < 6; i++) {
        await key(LogicalKeyboardKey.tab);
        final focused = tester.getSemantics(target).flagsCollection.isFocused;
        if (focused == Tristate.isTrue) {
          return await key(LogicalKeyboardKey.space);
        }
      }
      fail('Tab does not reach $label');
    }

    await press('Travel, 431.20 left');
    expect(find.text('Travel'), findsNWidgets(2));
    await press('Slide to pay');
    expect(find.text('42.50 paid'), findsOneWidget);
  });
}
