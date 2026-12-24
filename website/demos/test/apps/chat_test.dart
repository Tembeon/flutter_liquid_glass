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

  testWidgets('a sent message comes in from its pose and the page goes to it '
      'from further up', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(const GlassTestApp(home: ChatPage()));
    await tester.settleMotion();
    await tester.enterGlassText(find.byType(GlassTextField), 'On our way');
    final scroll =
        tester
              .widget<CustomScrollView>(find.byType(CustomScrollView))
              .controller!
          ..jumpTo(300);
    await tester.settleMotion();
    final above = find.text('Did the hut have room for five?');
    final before = tester.getTopLeft(above);

    await tester.tap(find.bySemanticsLabel('Send'));
    await tester.pump();
    expect(tester.getTopLeft(above).dy, moreOrLessEquals(before.dy));
    await tester.settleMotion();
    expect(scroll.offset, 0);
    expect(find.text('On our way').hitTestable(), findsOneWidget);
  });
}
