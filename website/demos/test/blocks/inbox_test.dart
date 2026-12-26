import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_docs_demos/demos/blocks/inbox.dart';

void main() {
  setUp(MotionClock.debugReset);

  Finder pin(String name) =>
      find.descendant(of: find.byType(PinnedChats), matching: find.text(name));

  Future<void> show(WidgetTester tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(const GlassTestApp(home: InboxPage()));
    await tester.settleMotion();
  }

  testWidgets('a held chat goes where the finger lets go', (tester) async {
    await show(tester);
    final from = tester.getCenter(pin('Ada'));
    final to = tester.getCenter(pin('Hut'));

    final finger = await tester.startGesture(from);
    await tester.pumpMotionFrames(40);
    for (var i = 1; i <= 8; i++) {
      await finger.moveTo(Offset.lerp(from, to, i / 8)!);
      await tester.pumpMotionFrames(1);
    }
    await finger.up();
    await tester.settleMotion();

    expect(tester.getCenter(pin('Ada')), offsetMoreOrLessEquals(to));
    expect(tester.getCenter(pin('Mum')), offsetMoreOrLessEquals(from));
  });

  testWidgets('a hold that never moves puts the chat back', (tester) async {
    await show(tester);
    final at = tester.getCenter(pin('Mum'));
    final finger = await tester.startGesture(at);
    await tester.pumpMotionFrames(60);
    await finger.up();
    await tester.expectFramesRest();
    expect(tester.getCenter(pin('Mum')), offsetMoreOrLessEquals(at));
  });

  testWidgets('a screen reader moves a chat without a finger', (tester) async {
    await show(tester);
    final to = tester.getCenter(pin('Mum'));
    tester.semantics.customAction(
      find.semantics.byLabel('Ada'),
      const CustomSemanticsAction(label: 'Move on'),
    );
    await tester.settleMotion();
    expect(tester.getCenter(pin('Ada')), offsetMoreOrLessEquals(to));
  });

  testWidgets('each side of a row has its actions', (tester) async {
    await show(tester);
    await tester.pickGlassSwipeAction(
      find.glassListRow('Noor Haddad'),
      'Pin',
      side: GlassSwipeSide.leading,
    );
    expect(pin('Noor Haddad'), findsOneWidget);
    expect(find.glassListRow('Noor Haddad'), findsNothing);

    await tester.pickGlassSwipeAction(find.glassListRow('Tomas Vik'), 'Delete');
    expect(find.text('Tomas Vik'), findsNothing);
  });
}
