import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:glass_docs_demos/demos/apps/map_pins.dart';

void main() {
  setUp(MotionClock.debugReset);

  Future<void> open(WidgetTester tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(const GlassTestApp(home: HarbourMap()));
    await tester.settleMotion();
  }

  Future<void> pinch(WidgetTester tester, double by) async {
    final a = await tester.startGesture(const Offset(100, 500), pointer: 7);
    final b = await tester.startGesture(const Offset(300, 500), pointer: 8);
    for (var i = 0; i < 20; i++) {
      await a.moveBy(Offset(-by / 20, 0));
      await b.moveBy(Offset(by / 20, 0));
      await tester.pump(glassPumpStep);
    }
    await a.up();
    await b.up();
    await tester.settleMotion();
  }

  SemanticsFinder said(String label) => find.semantics.byLabel(label);

  testWidgets('pins gather as the map shrinks, say how many they are, and part '
      'as it grows', (tester) async {
    await open(tester);
    expect(said('Heron Quay, 12 berths free'), findsOne);
    expect(said('3 harbours'), findsNothing);

    await pinch(tester, -50);
    expect(said('3 harbours'), findsOne);
    expect(said('2 harbours'), findsOne);
    expect(said('Heron Quay, 12 berths free'), findsNothing);

    await pinch(tester, 90);
    expect(said('3 harbours'), findsNothing);
    expect(said('Salt Steps, 3 berths free'), findsOne);
  });

  testWidgets('a drag moves the map and its glass without a build, and what '
      'fingers let go of glides on', (tester) async {
    await open(tester);
    final work = await tester.watchFrameWork(
      () => tester.flingFrom(const Offset(200, 600), const Offset(0, -90), 900),
    );
    expect(work.mostRebuilt, 0, reason: '$work');
    await tester.settleMotion();
    await tester.expectFramesRest();
  });

  testWidgets('a pin opens into its card and closes at a tap beside it', (
    tester,
  ) async {
    await open(tester);
    double shown() => tester
        .widget<MotionTransition>(
          find
              .ancestor(
                of: find.text('Kelp Landing'),
                matching: find.byType(MotionTransition),
              )
              .first,
        )
        .opacity!
        .value;
    expect(shown(), 0);
    // It stands 24 points left of the middle and 128 under it.
    await tester.tapAt(const Offset(201 - 24, 437 + 128));
    await tester.settleMotion();
    expect(shown(), 1);
    await tester.tapAt(const Offset(20, 800));
    await tester.settleMotion();
    expect(shown(), 0);
  });
}
