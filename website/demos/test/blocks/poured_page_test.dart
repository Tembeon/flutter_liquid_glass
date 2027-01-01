import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_docs_demos/demos/blocks/poured_page.dart';

void main() {
  setUp(MotionClock.debugReset);

  Future<void> show(WidgetTester tester, {bool reduceMotion = false}) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        traits: GlassTraitsOverrideData(reduceMotion: reduceMotion),
        home: const HabitsPage(),
      ),
    );
    await tester.settleMotion();
  }

  final plate = find.byType(HabitPlate).at(1);
  final page = find.byType(PouredPage);

  Rect body(WidgetTester tester) => tester.widget<PouredPage>(page).motion.body;

  Future<void> move(TestGesture finger, WidgetTester tester, double dy) async {
    for (var i = 0; i < 20; i++) {
      await finger.moveBy(Offset(0, dy / 20));
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  testWidgets('a finger pours the page out of its plate, turns back, and '
      'opens it', (tester) async {
    await show(tester);
    final low = tester.getRect(plate);
    final finger = await tester.startGesture(low.center);
    await move(finger, tester, -200);
    final half = body(tester);
    expect(half.height, greaterThan(low.height * 3));
    expect(half.top, lessThan(low.top - 150));
    await move(finger, tester, 150);
    expect(body(tester).height, lessThan(half.height / 2));
    await move(finger, tester, -200);
    await tester.pump(const Duration(milliseconds: 80));
    await finger.up();
    await tester.settleMotion();
    expect(body(tester), Offset.zero & const Size(402, 874));
  });

  testWidgets('the days scroll under a finger, and pull the page back into '
      'its plate from their start', (tester) async {
    await show(tester);
    await tester.tap(plate);
    await tester.settleMotion();
    final scroll = tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(HabitDays),
            matching: find.byType(Scrollable),
          ),
        )
        .position;

    var finger = await tester.startGesture(const Offset(200, 600));
    await move(finger, tester, -300);
    await finger.up();
    await tester.settleMotion();
    expect(scroll.pixels, greaterThan(150));
    expect(body(tester).top, 0);

    finger = await tester.startGesture(const Offset(200, 300));
    await move(finger, tester, 60);
    expect(scroll.pixels, greaterThan(0));
    expect(body(tester).top, 0, reason: 'the list goes first');
    await finger.up();
    await tester.settleMotion();

    scroll.jumpTo(0);
    await tester.pump();
    finger = await tester.startGesture(const Offset(200, 200));
    await move(finger, tester, 300);
    expect(body(tester).top, greaterThan(100));
    await tester.pump(const Duration(milliseconds: 80));
    await finger.up();
    await tester.settleMotion();
    expect(page, findsNothing);
    expect(plate, findsOneWidget);
  });

  testWidgets('nothing jumps as Back turns the page round on its way', (
    tester,
  ) async {
    await show(tester);
    // The plate's glass is the page's from the first frame of the push on,
    // which has it twelve points taller already.
    final probe = GlassContinuityProbe(tester)
      ..cuts = (jump) =>
          jump.frame == 2 &&
          jump.value == 'appears' &&
          jump.widget.contains('RenderFlatGlass');
    await probe.pump(2);
    await tester.tap(plate);
    await probe.pump(10);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await probe.pump(70);
    expect(probe.takeJumps(), isEmpty);
    await tester.settleMotion();
    expect(page, findsNothing);
  });

  testWidgets('a screen reader and the keyboard open it, and under Reduce '
      'Motion it fades in its place', (tester) async {
    final semantics = tester.ensureSemantics();
    await show(tester, reduceMotion: true);
    tester.semantics.tap(find.semantics.byLabel('RUN'));
    await tester.pumpMotionFrames(6);
    expect(body(tester), Offset.zero & const Size(402, 874));
    await tester.settleMotion();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.settleMotion();
    expect(page, findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.settleMotion();
    expect(page, findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a pull of it builds nothing after the push', (tester) async {
    await show(tester);
    final finger = await tester.startGesture(tester.getCenter(plate));
    await move(finger, tester, -60);
    final work = await tester.watchFrameWork(
      () => move(finger, tester, -200),
    );
    expect(work.mostRebuilt, 0, reason: '$work');
    await finger.up();
    await tester.settleMotion();
  });
}
