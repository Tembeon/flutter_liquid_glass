import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_session.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final kind in [PointerDeviceKind.touch, PointerDeviceKind.mouse]) {
    Future<bool> lifts(WidgetTester tester, Finder at) async {
      final gesture = await tester.startGesture(
        tester.getCenter(at),
        kind: kind,
      );
      if (kind == PointerDeviceKind.touch) await tester.pumpMotionFrames(40);
      for (var i = 0; i < 8; i++) {
        await gesture.moveBy(const Offset(5, 1));
        await tester.pump(glassPumpStep);
      }
      final lifted = DragPlaces.of(tester.view).held != null;
      await gesture.up();
      await tester.settleMotion();
      return lifted;
    }

    testWidgets(
      'a slider and a switch in a thing keep their drags, a row and a '
      'button lift it and still take a tap, by ${kind.name}',
      (tester) async {
        var value = 0.5;
        final pressed = <String>[];
        await tester.pumpWidget(
          GlassTestApp(
            home: StatefulBuilder(
              builder: (context, setState) => MotionDragSource<String>(
                item: 'card',
                child: Column(
                  children: [
                    GlassSlider(
                      value: value,
                      onChanged: (next) => setState(() => value = next),
                    ),
                    GlassSwitch(value: true, onChanged: (_) {}),
                    GlassListRow(
                      title: const Text('row'),
                      onPressed: () => pressed.add('row'),
                    ),
                    GlassButton(
                      onPressed: () => pressed.add('button'),
                      child: const Text('button'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        expect(await lifts(tester, find.byType(GlassSlider)), isFalse);
        expect(value, greaterThan(0.5));
        expect(await lifts(tester, find.byType(GlassSwitch)), isFalse);
        expect(await lifts(tester, find.text('row')), isTrue);
        expect(await lifts(tester, find.text('button')), isTrue);
        expect(pressed, isEmpty);
        await tester.tap(find.text('row'));
        await tester.tap(find.text('button'));
        await tester.settleMotion();
        expect(pressed, ['row', 'button']);
      },
    );

    testWidgets('a row with swipe actions swipes by a quick finger and is '
        'lifted by a still one, by ${kind.name}', (tester) async {
      await tester.pumpWidget(
        GlassTestApp(
          home: MotionDragSource<String>(
            item: 'row',
            child: GlassSwipeActions(
              trailing: [GlassSwipeAction(title: 'Delete', onPressed: () {})],
              child: const GlassListRow(title: Text('row')),
            ),
          ),
        ),
      );
      expect(await lifts(tester, find.text('row')), isTrue);
      if (kind == PointerDeviceKind.mouse) return;
      await tester.swipeGlassRow(find.text('row'));
      expect(find.text('Delete'), findsOneWidget);
    });
  }

  testWidgets('a mouse that drags from a segmented control does the same '
      'however far apart its moves come', (tester) async {
    for (final way in const [Offset(1, 0), Offset(0, 1)]) {
      final ends = <double, ({bool lifted, List<int> values})>{};
      for (final step in [3.0, 10.0, 30.0]) {
        final values = <int>[];
        await tester.pumpWidget(
          GlassTestApp(
            key: UniqueKey(),
            home: MotionDragSource<String>(
              item: 'card',
              child: Center(
                child: GlassSegmentedControl<int>(
                  segments: const [
                    GlassSegment(value: 0, label: Text('A')),
                    GlassSegment(value: 1, label: Text('B')),
                    GlassSegment(value: 2, label: Text('C')),
                  ],
                  value: 0,
                  onChanged: values.add,
                ),
              ),
            ),
          ),
        );
        final mouse = await tester.startGesture(
          tester.getCenter(find.text('A')),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump(glassPumpStep);
        for (var gone = 0.0; gone < 180; gone += step) {
          await mouse.moveBy(way * step);
          await tester.pump(glassPumpStep);
        }
        final lifted = DragPlaces.of(tester.view).held != null;
        await mouse.up();
        await tester.settleMotion();
        ends[step] = (lifted: lifted, values: values);
      }
      final slow = ends[3.0]!;
      expect(slow.lifted || slow.values.isNotEmpty, isTrue, reason: '$way');
      for (final MapEntry(key: step, value: end) in ends.entries) {
        expect(end.lifted, slow.lifted, reason: '$way by $step');
        expect(end.values, slow.values, reason: '$way by $step');
      }
    }
  });
}
