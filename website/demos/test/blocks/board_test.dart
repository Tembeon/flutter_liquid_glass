import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_docs_demos/demos/blocks/board.dart';

void main() {
  setUp(MotionClock.debugReset);

  Future<void> show(WidgetTester tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(const GlassTestApp(home: BoardPage()));
    await tester.settleMotion();
  }

  double top(WidgetTester tester, String chore) =>
      tester.getTopLeft(find.text(chore)).dy;

  testWidgets('a card takes the place of the one it is let go over', (
    tester,
  ) async {
    await show(tester);
    await tester.dragGlassItem(
      find.text('Pick the first plums'),
      onto: find.text('Skim the pond'),
    );
    expect(
      top(tester, 'Pick the first plums'),
      greaterThan(top(tester, 'Skim the pond')),
    );
    expect(find.text('Pick the first plums'), findsOneWidget);
  });

  testWidgets('a card held at the side brings the next column in', (
    tester,
  ) async {
    await show(tester);

    final finger = await tester.liftGlassItem(find.text('Water the ferns'));
    await finger.moveTo(const Offset(385, 420));
    await tester.pumpMotionFrames(120);
    await finger.moveTo(const Offset(200, 420));
    await tester.pumpMotionFrames(20);
    await finger.up();
    await tester.settleMotion();
    // It scrolled to the last column.
    final column = tester.getTopLeft(find.text('Sweep the glasshouse')).dx;
    expect(column, lessThan(390));
    expect(tester.getTopLeft(find.text('Water the ferns')).dx, column);
  });

  testWidgets('the compost takes a card for good', (tester) async {
    await show(tester);
    await tester.dragGlassItem(
      find.text('Water the ferns'),
      onto: find.text('Compost'),
    );
    expect(find.text('Water the ferns'), findsNothing);
    expect(find.text('Compost 1'), findsOneWidget);
  });

  testWidgets('a screen reader sends a card to a column', (tester) async {
    await show(tester);
    tester.semantics.customAction(
      find.semantics.byLabel(RegExp('Water the ferns')),
      const CustomSemanticsAction(label: 'Move to Compost'),
    );
    await tester.settleMotion();
    expect(find.text('Compost 1'), findsOneWidget);
  });
}
