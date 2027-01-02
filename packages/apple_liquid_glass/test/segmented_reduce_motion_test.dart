import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const rest = 100 - 2 * 2.0;

  Future<GlassFrame Function()> show(
    WidgetTester tester, {
    String selected = 'a',
  }) async {
    GlassSelectorDetails? shown;
    var value = selected;
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFF000000),
        builder: (context, _) => GlassTestScope(
          traits: const GlassTraitsOverrideData(reduceMotion: true),
          child: Center(
            child: SizedBox(
              width: 300,
              child: StatefulBuilder(
                builder: (context, setState) => GlassSegmentedControl<String>(
                  value: value,
                  segments: const [
                    GlassSegment(value: 'a', label: Text('A')),
                    GlassSegment(value: 'b', label: Text('B')),
                    GlassSegment(value: 'c', label: Text('C')),
                  ],
                  onChanged: (next) => setState(() => value = next),
                  style: GlassSegmentedControl.styleFrom(
                    builder: (context, details) {
                      shown = details;
                      return details.items(
                        lens: GlassSelectorLens(details: details),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return () => shown!.lens.value;
  }

  // Film frames of the iOS 27.3 simulator, in milliseconds from the lift.
  const film = [
    (42, 0.05),
    (67, 0.18),
    (83, 0.37),
    (100, 0.54),
    (117, 0.68),
    (133, 0.79),
    (150, 0.86),
    (167, 0.92),
    (200, 0.98),
    (250, 1.0),
  ];

  testWidgets('under Reduce Motion the lens stays where it is under a finger, '
      'and as that lifts fades in on the segment there, growing from 0.88, on '
      'the film of iOS', (tester) async {
    final lens = await show(tester);
    final finger = await tester.startGesture(tester.getCenter(find.text('B')));
    await tester.pumpMotionFrames(6);
    await finger.moveTo(tester.getCenter(find.text('C')));
    await tester.pumpMotionFrames(12);
    expect(lens().rect!.center.dx, 50);
    expect((lens().opacity, lens().lift), (1, 0));

    await finger.up();
    await tester.pump();
    var at = 0;
    for (final (ms, opacity) in film) {
      await tester.pump(Duration(milliseconds: ms - at));
      at = ms;
      final GlassFrame(:rect, opacity: shown) = lens();
      expect(rect!.center.dx, closeTo(250, 0.01), reason: '$ms ms');
      expect(shown, closeTo(opacity, 0.055), reason: '$ms ms');
      expect(
        rect.width / rest,
        closeTo(0.88 + 0.12 * opacity, 0.01),
        reason: '$ms ms',
      );
    }
  });

  testWidgets('under Reduce Motion a tap on the selected segment leaves the '
      'lens alone, and one on another goes on from nothing', (tester) async {
    final lens = await show(tester, selected: 'b');
    await tester.tap(find.text('B'));
    for (var i = 0; i < 20; i++) {
      await tester.pump(glassPumpStep);
      expect((lens().opacity, lens().rect!.width), (1, rest));
    }
    await tester.tap(find.text('C'));
    await tester.pumpMotionFrames(7);
    expect(lens().opacity, inExclusiveRange(0.1, 1));
    await tester.tap(find.text('A'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 41));
    expect(lens().rect!.center.dx, closeTo(50, 0.01));
    expect(lens().opacity, lessThan(0.02));
    await tester.settleMotion();
    expect((lens().opacity, lens().rect!.width), (1, rest));
  });
}
