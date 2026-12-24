import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_docs_demos/demos/motion_motions/scrub.dart';
import 'package:glass_docs_demos/demos/motion_presentations/card.dart';

// A finger that moved fast, rested and then lifted left the thing where it
// rests: the samples that teach a release take no speed from it, though the
// touch still reports the one of its last moves (`heldStill`).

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

  testWidgets('scrub: a flick opens the card, a finger that rested low does '
      'not', (tester) async {
    await tester.pumpWidget(
      const GlassTestApp(home: Center(child: PlayerCard())),
    );
    double controls() => tester
        .widget<MotionTransition>(
          find
              .ancestor(
                of: find.byType(Row),
                matching: find.byType(MotionTransition),
              )
              .first,
        )
        .opacity!
        .value;
    final low = tester.getBottomLeft(find.byType(PlayerCard));
    final from = low + const Offset(150, -40);
    await flick(tester, from, const Offset(0, -50), rest: rested);
    expect(controls(), 0);
    await flick(tester, from, const Offset(0, -50));
    expect(controls(), 1);
  });

  testWidgets('card: a flick sends it away, a finger that rested does not', (
    tester,
  ) async {
    await tester.pumpWidget(
      const GlassTestApp(home: Center(child: ParkButton())),
    );
    await tester.tap(find.byType(GlassButton));
    await tester.settleMotion();
    final middle = tester.getCenter(find.byType(ParkDetails));
    await flick(tester, middle, const Offset(0, 90), rest: rested);
    expect(find.byType(ParkDetails), findsOneWidget);
    await flick(tester, middle, const Offset(0, 90));
    expect(find.byType(ParkDetails), findsNothing);
  });
}
