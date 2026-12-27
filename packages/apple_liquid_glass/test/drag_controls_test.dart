import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/motion/widgets.dart';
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

  Future<bool> drags(
    WidgetTester tester,
    Widget control, {
    required PointerDeviceKind kind,
    AlignmentDirectional from = AlignmentDirectional.center,
    Offset by = const Offset(6, 0),
    TextDirection direction = TextDirection.ltr,
  }) async {
    const place = Key('control');
    await tester.pumpWidget(
      GlassTestApp(
        key: UniqueKey(),
        home: Directionality(
          textDirection: direction,
          child: Center(
            child: MotionDragSource<String>(
              item: 'card',
              child: SizedBox(
                width: 320,
                child: Center(
                  heightFactor: 1,
                  child: KeyedSubtree(key: place, child: control),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    final gesture = await tester.startGesture(
      from.resolve(direction).withinRect(tester.getRect(find.byKey(place))),
      kind: kind,
    );
    await tester.pumpMotionFrames(kind == PointerDeviceKind.mouse ? 2 : 45);
    for (var i = 0; i < 20; i++) {
      await gesture.moveBy(
        direction == TextDirection.ltr ? by : Offset(-by.dx, by.dy),
      );
      await tester.pump(glassPumpStep);
    }
    final lifted = DragPlaces.of(tester.view).held != null;
    await gesture.up();
    await tester.settleMotion();
    return lifted;
  }

  const spot = Icon(IconData(0x41));
  final controls =
      <String, (Widget Function(VoidCallback), AlignmentDirectional, Offset)>{
        'a segmented control': (
          (heard) => GlassSegmentedControl<int>(
            segments: const [
              GlassSegment(value: 0, label: Text('A')),
              GlassSegment(value: 1, label: Text('B')),
              GlassSegment(value: 2, label: Text('C')),
            ],
            value: 0,
            onChanged: (_) => heard(),
          ),
          const AlignmentDirectional(-0.7, 0),
          const Offset(6, 0),
        ),
        'a tab bar': (
          (heard) => GlassTabBar(
            destinations: const [
              GlassTabDestination(icon: spot, label: Text('One')),
              GlassTabDestination(icon: spot, label: Text('Two')),
              GlassTabDestination(icon: spot, label: Text('Three')),
            ],
            selectedIndex: 0,
            onDestinationSelected: (_) => heard(),
          ),
          const AlignmentDirectional(-0.3, -0.2),
          const Offset(6, 0),
        ),
        'a page control': (
          (heard) =>
              GlassPageControl(count: 6, page: 1, onChanged: (_) => heard()),
          const AlignmentDirectional(-0.4, 0),
          const Offset(6, 0),
        ),
        'a section index': (
          (heard) => SizedBox(
            height: 300,
            child: GlassSectionIndex(
              titles: const ['A', 'B', 'C', 'D', 'E', 'F'],
              onSelected: (_) => heard(),
              child: const SizedBox.expand(),
            ),
          ),
          const AlignmentDirectional(0.96, -0.1),
          const Offset(0, 6),
        ),
        'a dial of an app': (
          (heard) => InputRegion(
            interactions: [TurnInteraction(onUpdate: (_) => heard())],
            child: const SizedBox.square(dimension: 120),
          ),
          const AlignmentDirectional(-0.6, 0),
          const Offset(0, 6),
        ),
      };
  for (final MapEntry(key: name, value: (build, from, by))
      in controls.entries) {
    testWidgets('$name in a thing keeps the drag of a mouse, and that of a '
        'finger that rested on it', (tester) async {
      for (final direction in TextDirection.values) {
        for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
          var heard = 0;
          final lifted = await drags(
            tester,
            build(() => heard++),
            kind: kind,
            from: from,
            by: by,
            direction: direction,
          );
          final reason = '${kind.name}, ${direction.name}';
          expect(lifted, isFalse, reason: reason);
          expect(heard, isPositive, reason: reason);
        }
      }
    });
  }

  testWidgets('a control that is disabled lifts the thing it is in', (
    tester,
  ) async {
    for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
      for (final control in [
        const GlassSegmentedControl<int>(
          segments: [
            GlassSegment(value: 0, label: Text('A')),
            GlassSegment(value: 1, label: Text('B')),
          ],
          value: 0,
          onChanged: null,
        ),
        const GlassSlider(value: 0.2, onChanged: null),
        const GlassSwitch(value: true, onChanged: null),
      ]) {
        expect(
          await drags(tester, control, kind: kind),
          isTrue,
          reason: '$control by ${kind.name}',
        );
      }
    }
  });

  testWidgets('a segmented control in a row of a drag list goes by a mouse and '
      'by a finger along it, and a quick finger across it scrolls the list', (
    tester,
  ) async {
    final changes = <int>[];
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: CustomScrollView(
          controller: scroll,
          slivers: [
            SliverMotionDragList<int>(
              items: [for (var i = 0; i < 30; i++) i],
              semanticLabel: 'list',
              itemBuilder: (context, item) => Padding(
                key: ValueKey(item),
                padding: const EdgeInsets.all(16),
                child: GlassSegmentedControl<int>(
                  segments: [
                    GlassSegment(value: 0, label: Text('A $item')),
                    GlassSegment(value: 1, label: Text('B $item')),
                    GlassSegment(value: 2, label: Text('C $item')),
                  ],
                  value: 0,
                  onChanged: changes.add,
                ),
              ),
              onDrop: (_) {},
            ),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    Future<bool> drag(PointerDeviceKind kind, Offset by) async {
      changes.clear();
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('A 3')),
        kind: kind,
      );
      await tester.pump(glassPumpStep);
      for (var i = 0; i < 20; i++) {
        await gesture.moveBy(by);
        await tester.pump(glassPumpStep);
      }
      final lifted = DragPlaces.of(tester.view).held != null;
      await gesture.up();
      await tester.settleMotion();
      return lifted;
    }

    for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
      expect(await drag(kind, const Offset(7, 0)), isFalse, reason: kind.name);
      expect(changes, [1], reason: kind.name);
      expect(scroll.offset, 0);
    }
    expect(
      await drag(PointerDeviceKind.touch, const Offset(0, -7)),
      isFalse,
    );
    expect(changes, isEmpty);
    expect(scroll.offset, greaterThan(100));
  });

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
      expect(slow.lifted, isFalse, reason: '$way');
      expect(slow.values, way.dx == 0 ? isEmpty : [1], reason: '$way');
      for (final MapEntry(key: step, value: end) in ends.entries) {
        expect(end.lifted, slow.lifted, reason: '$way by $step');
        expect(end.values, slow.values, reason: '$way by $step');
      }
    }
  });
}
