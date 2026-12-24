import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_docs_demos/demos/apps/chat.dart';

void main() {
  setUp(MotionClock.debugReset);

  testWidgets('a sent message leaves the bubbles before it as they were', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(const GlassTestApp(home: ChatPage()));
    await tester.settleMotion();
    final bubble = tester.element(
      find.widgetWithText(Bubble, 'How long is the walk from the hut?'),
    );

    await tester.enterGlassText(find.byType(GlassTextField), 'On our way');
    await tester.tap(find.bySemanticsLabel('Send'));
    await tester.settleMotion();

    expect(find.widgetWithText(Bubble, 'On our way'), findsOneWidget);
    expect(
      tester.element(
        find.widgetWithText(Bubble, 'How long is the walk from the hut?'),
      ),
      same(bubble),
    );
  });
}
