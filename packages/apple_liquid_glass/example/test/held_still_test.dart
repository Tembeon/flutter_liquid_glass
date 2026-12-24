import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_example/controls/drawer.dart';
import 'package:apple_liquid_glass_example/motion/peek.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// A finger that moved fast, rested and then lifted left the thing where it
// rests, though the touch still reports the speed of its last moves
// (`heldStill`).

void main() {
  setUp(MotionClock.debugReset);
  tearDown(() {
    MotionClock.debugEngineNow = null;
    MotionClock.debugPointerClockOffset = null;
  });

  /// Drags from [from] by [by] in 48 ms, holds for [rest] and lifts.
  Future<void> flick(
    WidgetTester tester,
    Offset from,
    Offset by, {
    Duration rest = Duration.zero,
  }) async {
    // The stamps of the touch are on the test's clock.
    Duration now() => Duration(
      microseconds: tester.binding.clock.now().microsecondsSinceEpoch,
    );
    MotionClock.debugEngineNow = now;
    MotionClock.debugPointerClockOffset = () => Duration.zero;
    final finger = await tester.createGesture();
    await finger.down(from, timeStamp: now());
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      await finger.moveBy(by / 3, timeStamp: now());
    }
    await tester.pump(rest);
    await finger.up(timeStamp: now());
    await tester.settleMotion();
  }

  const rested = Duration(milliseconds: 300);

  testWidgets('a flick sends the peek away, a finger that rested does not', (
    tester,
  ) async {
    await tester.pumpWidget(
      const GlassTestApp(
        home: CustomScrollView(
          slivers: [SliverToBoxAdapter(child: PeekSection())],
        ),
      ),
    );
    await tester.tap(find.text('Peek'));
    await tester.settleMotion();
    final hint = find.text('Drag me down to close.');
    final middle = tester.getCenter(hint) - const Offset(0, 150);
    await flick(tester, middle, const Offset(0, 60), rest: rested);
    expect(hint, findsOneWidget);
    await flick(tester, middle, const Offset(0, 60));
    expect(hint, findsNothing);
  });

  testWidgets('a flick sends the drawer away, a finger that rested does not', (
    tester,
  ) async {
    await tester.pumpWidget(
      GlassTestApp(
        home: Builder(
          builder: (context) => Center(
            child: GlassButton(
              onPressed: () => showGlassDrawer<void>(
                context: context,
                semanticLabel: 'Folders',
                barrierLabel: 'Close',
                builder: (context) => const Text('Inbox'),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.settleMotion();
    final inbox = find.text('Inbox');
    const grip = Offset(250, 400);
    await flick(tester, grip, const Offset(-130, 0), rest: rested);
    expect(inbox, findsOneWidget);
    await flick(tester, grip, const Offset(-130, 0));
    expect(inbox, findsNothing);
  });
}
