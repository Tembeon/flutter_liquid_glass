import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_docs_demos/demos/blocks/price_range.dart';

void main() {
  setUp(MotionClock.debugReset);

  Future<void> pump(
    WidgetTester tester, {
    TextDirection direction = TextDirection.ltr,
  }) async {
    await tester.pumpWidget(
      GlassTestApp(
        textDirection: direction,
        home: const Center(
          child: SizedBox(width: 340, child: PriceRangeCard()),
        ),
      ),
    );
    await tester.settleMotion();
  }

  (int, int) range(WidgetTester tester) {
    final slider = tester.widget<RangeSlider>(find.byType(RangeSlider));
    return (slider.from, slider.to);
  }

  for (final direction in TextDirection.values) {
    testWidgets('a thumb follows the finger and never passes the other, '
        '${direction.name}', (tester) async {
      final semantics = tester.ensureSemantics();
      await pump(tester, direction: direction);
      final way = direction == TextDirection.rtl ? -1.0 : 1.0;
      expect(find.bySemanticsLabel('Show 142 things'), findsOneWidget);
      await tester.drag(find.bySemanticsLabel('To'), Offset(-70 * way, 0));
      await tester.settleMotion();
      expect(range(tester), (3, 6));
      expect(find.bySemanticsLabel('Show 71 things'), findsOneWidget);
      await tester.drag(find.bySemanticsLabel('From'), Offset(300 * way, 0));
      await tester.settleMotion();
      expect(range(tester), (5, 6));
      final (from, to) = (
        tester.getCenter(find.bySemanticsLabel('From')).dx,
        tester.getCenter(find.bySemanticsLabel('To')).dx,
      );
      expect((to - from) * way, greaterThan(0));
      semantics.dispose();
    });
  }

  testWidgets('the keys move each thumb by a stop and to its end', (
    tester,
  ) async {
    await pump(tester);
    Future<void> key(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.settleMotion();
    }

    await key(LogicalKeyboardKey.tab);
    await key(LogicalKeyboardKey.arrowRight);
    expect(range(tester), (4, 10));
    await key(LogicalKeyboardKey.home);
    await key(LogicalKeyboardKey.tab);
    await key(LogicalKeyboardKey.end);
    expect(range(tester), (0, 16));
  });

  testWidgets('nothing jumps as a thumb is dragged and let go', (tester) async {
    await pump(tester);
    final probe = GlassContinuityProbe(tester);
    await probe.pump(2);
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(GlassSurface).last),
    );
    for (var i = 0; i < 20; i++) {
      await finger.moveBy(const Offset(-3, 0));
      await tester.pump(glassPumpStep);
      probe.sample(driven: 3);
    }
    await finger.up();
    await probe.pump(40);
    expect(probe.takeJumps(), isEmpty);
  });
}
