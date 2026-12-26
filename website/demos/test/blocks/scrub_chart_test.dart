import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_docs_demos/demos/blocks/scrub_chart.dart';

void main() {
  setUp(MotionClock.debugReset);

  const chart = DayChart(
    label: 'Steps',
    most: 100,
    days: [
      (name: 'Monday', initial: 'M', steps: 10),
      (name: 'Tuesday', initial: 'T', steps: 20),
      (name: 'Wednesday', initial: 'W', steps: 30),
    ],
  );

  Future<void> pump(WidgetTester tester, [TextDirection? direction]) =>
      tester.pumpWidget(
        GlassTestApp(
          textDirection: direction ?? TextDirection.ltr,
          home: const Center(child: SizedBox(width: 300, child: chart)),
        ),
      );

  testWidgets('a finger picks where it lands and goes', (tester) async {
    await pump(tester);
    final box = tester.getRect(find.byType(DayChart));
    final finger = await tester.startGesture(
      Offset(box.left + 50, box.center.dy),
    );
    await tester.settleMotion();
    expect(find.bySemanticsLabel('Steps'), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Steps')).value,
      'Monday, 10',
    );

    await finger.moveTo(Offset(box.left + 150, box.center.dy));
    await finger.up();
    await tester.settleMotion();
    expect(
      tester.getSemantics(find.bySemanticsLabel('Steps')).value,
      'Tuesday, 20',
    );
  });

  testWidgets('the first day is at the right in RTL', (tester) async {
    await pump(tester, TextDirection.rtl);
    final box = tester.getRect(find.byType(DayChart));
    await tester.tapAt(Offset(box.right - 50, box.center.dy));
    await tester.settleMotion();
    expect(
      tester.getSemantics(find.bySemanticsLabel('Steps')).value,
      'Monday, 10',
    );
  });

  testWidgets('the arrow keys pick', (tester) async {
    await pump(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.settleMotion();
    expect(
      tester.getSemantics(find.bySemanticsLabel('Steps')).value,
      'Tuesday, 20',
    );
  });
}
