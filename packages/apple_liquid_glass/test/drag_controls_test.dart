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
    Future<bool> lifts(
      WidgetTester tester,
      Finder at, {
      bool atOnce = false,
    }) async {
      final gesture = await tester.startGesture(
        tester.getCenter(at),
        kind: kind,
      );
      if (kind == PointerDeviceKind.touch && !atOnce) {
        await tester.pumpMotionFrames(40);
      }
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
        var on = true;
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
                    GlassSwitch(
                      value: on,
                      onChanged: (next) => setState(() => on = next),
                    ),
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
        for (final control in [GlassSlider, GlassSwitch]) {
          final at = find.byType(control);
          expect(await lifts(tester, at, atOnce: true), isFalse);
        }
        expect(value, greaterThan(0.5));
        final dragged = (value, on);
        // A finger that rests on them lifts the thing as beside them.
        for (final control in [GlassSlider, GlassSwitch]) {
          expect(
            await lifts(tester, find.byType(control)),
            kind == PointerDeviceKind.touch,
            reason: '$control',
          );
        }
        if (kind == PointerDeviceKind.touch) expect((value, on), dragged);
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
    bool rests = false,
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
    await tester.pumpMotionFrames(rests ? 45 : 2);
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
    testWidgets('$name in a thing keeps the drag of a mouse and of a finger '
        'that goes at once', (tester) async {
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

  final held = {
    for (final MapEntry(key: name, value: (build, from, _)) in controls.entries)
      name: (build, from),
    'a slider': (
      (VoidCallback heard) =>
          GlassSlider(value: 0.5, onChanged: (_) => heard()),
      AlignmentDirectional.center,
    ),
    'a switch': (
      (VoidCallback heard) =>
          GlassSwitch(value: true, onChanged: (_) => heard()),
      AlignmentDirectional.center,
    ),
    'a stepper': (
      (VoidCallback heard) => GlassStepper(value: 5, onChanged: (_) => heard()),
      const AlignmentDirectional(0.5, 0),
    ),
    'a wheel': (
      (VoidCallback heard) => GlassPicker(
        columns: [
          GlassPickerColumn(
            titles: [for (var i = 0; i < 6; i++) '$i'],
            value: 2,
            onChanged: (_) => heard(),
          ),
        ],
      ),
      AlignmentDirectional.center,
    ),
    'a button': (
      (VoidCallback heard) =>
          GlassButton(onPressed: heard, child: const Text('button')),
      AlignmentDirectional.center,
    ),
  };
  for (final MapEntry(key: name, value: (build, from)) in held.entries) {
    testWidgets('a finger that rests on $name in a thing lifts the thing, and '
        'the control does nothing', (tester) async {
      for (final direction in TextDirection.values) {
        for (final by in const [Offset(6, 0), Offset(0, 6)]) {
          var heard = 0;
          final lifted = await drags(
            tester,
            build(() => heard++),
            kind: PointerDeviceKind.touch,
            rests: true,
            from: from,
            by: by,
            direction: direction,
          );
          final reason = '${direction.name} by $by';
          expect(lifted, isTrue, reason: reason);
          // A section index goes to the letter it is touched on at contact.
          final atContact = name == 'a section index' ? 1 : 0;
          expect(heard, atContact, reason: reason);
        }
      }
    });
  }

  testWidgets('a finger that rests lifts a row a third of a second after '
      'contact, on a control as beside it, and with a menu once the menu has '
      'the touch', (tester) async {
    await tester.pumpWidget(
      GlassTestApp(
        home: Column(
          children: [
            MotionDragSource<String>(
              item: 'row',
              child: Row(
                children: [
                  const Text('row'),
                  GlassSwitch(value: true, onChanged: (_) {}),
                ],
              ),
            ),
            MotionDragSource<String>(
              item: 'menu',
              child: GlassContextMenu(
                menuChildren: [GlassMenuItem(title: 'Copy', onPressed: () {})],
                child: const GlassListRow(title: Text('menu')),
              ),
            ),
          ],
        ),
      ),
    );
    Future<double> liftsAfter(Finder at, {bool goesOn = false}) async {
      final gesture = await tester.startGesture(tester.getCenter(at));
      var held = 0;
      while (DragPlaces.of(tester.view).held == null && held < 1000) {
        await tester.pump(const Duration(milliseconds: 10));
        held += 10;
        if (goesOn && held >= 430) await gesture.moveBy(const Offset(0, 8));
      }
      await gesture.up();
      await tester.settleMotion();
      return held / 1000;
    }

    expect(await liftsAfter(find.text('row')), closeTo(0.33, 0.011));
    expect(await liftsAfter(find.byType(GlassSwitch)), closeTo(0.33, 0.011));
    expect(await liftsAfter(find.text('menu')), 1);
    await tester.tapAt(Offset.zero);
    await tester.settleMotion();
    expect(
      await liftsAfter(find.text('menu'), goesOn: true),
      closeTo(0.44, 0.021),
    );
  });

  testWidgets('a finger that rests on the text of a field in a thing holds its '
      'caret, and one beside it lifts the thing', (tester) async {
    final text = TextEditingController(text: 'some words to hold');
    addTearDown(text.dispose);
    for (final (from, lifts) in const [
      (AlignmentDirectional.center, false),
      (AlignmentDirectional(0, -0.9), true),
    ]) {
      final lifted = await drags(
        tester,
        Padding(
          padding: const EdgeInsets.all(30),
          child: GlassTextField(controller: text),
        ),
        kind: PointerDeviceKind.touch,
        rests: true,
        from: from,
      );
      expect(lifted, lifts, reason: '$from');
    }
  });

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
          await drags(
            tester,
            control,
            kind: kind,
            rests: kind == PointerDeviceKind.touch,
          ),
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
