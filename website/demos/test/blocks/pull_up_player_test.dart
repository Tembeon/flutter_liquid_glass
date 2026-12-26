import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_docs_demos/demos/blocks/pull_up_player.dart';

void main() {
  setUp(MotionClock.debugReset);

  Future<void> show(WidgetTester tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(const GlassTestApp(home: PullUpPlayer()));
    // The song goes on for as long as the player is in the tree.
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });
  }

  Future<void> rest(WidgetTester tester) => tester.pumpMotionFrames(60);

  final player = find.byType(OpenPlayer);
  final bar = find.descendant(
    of: find.byType(GlassZoomSource),
    matching: find.byType(MiniRow),
  );

  testWidgets('a finger pulls the player open and a flick down puts it away', (
    tester,
  ) async {
    await show(tester);
    final low = tester.getRect(bar);
    final finger = await tester.startGesture(low.center);
    for (var i = 0; i < 20; i++) {
      await finger.moveBy(const Offset(0, -15));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await rest(tester);
    expect(
      tester.getRect(player).top,
      moreOrLessEquals(low.top - 290, epsilon: 1),
    );
    await finger.up();
    await rest(tester);
    expect(tester.getRect(player), Offset.zero & const Size(402, 874));
    expect(bar, findsNothing, reason: 'the page below is not drawn');

    await tester.timedDragFrom(
      const Offset(200, 200),
      const Offset(0, 220),
      const Duration(milliseconds: 160),
    );
    await rest(tester);
    expect(player, findsNothing);
    expect(tester.getRect(bar), low);
  });

  testWidgets(
    'a tap, a key and a screen reader open it, and Escape closes it',
    (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await show(tester);
      await tester.tap(bar);
      await rest(tester);
      expect(player, findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await rest(tester);
      expect(player, findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await rest(tester);
      expect(player, findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await rest(tester);
      tester.semantics.tap(find.semantics.byLabel('Ranunculus'));
      await rest(tester);
      expect(player, findsOneWidget);
      semantics.dispose();
    },
  );
}
