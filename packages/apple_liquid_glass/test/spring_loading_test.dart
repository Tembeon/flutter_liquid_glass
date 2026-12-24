// A control opens under a thing that rests on it, where the app lets it.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/motion/widgets/drag_session.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _thing = MotionDragSource<String>(
  item: 'thing',
  child: SizedBox(width: 60, height: 60, child: Text('thing')),
);

void main() {
  DragSession? held(WidgetTester tester) => DragPlaces.of(tester.view).held;

  Future<void> rest(WidgetTester tester, TestGesture finger, Offset at) async {
    await finger.moveTo(at);
    await tester.pumpMotionFrames(70);
  }

  testWidgets('a segment is selected once the finger has rested on it, and the '
      'finger goes on carrying', (tester) async {
    var shown = 'one';
    await tester.pumpWidget(
      GlassTestApp(
        home: StatefulBuilder(
          builder: (context, setState) => Column(
            children: [
              const SizedBox(height: 80),
              _thing,
              MotionSpringLoading<String>(
                child: GlassSegmentedControl<String>(
                  groupValue: shown,
                  onChanged: (value) => setState(() => shown = value),
                  segments: const [
                    GlassSegment(value: 'one', label: Text('One')),
                    GlassSegment(value: 'two', label: Text('Two')),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final finger = await tester.liftGlassItem(find.text('thing'));
    final (one, two) = (
      tester.getCenter(find.text('One').first),
      tester.getCenter(find.text('Two').first),
    );
    // A finger on its way over it opens nothing.
    for (var i = 0; i < 30; i++) {
      await finger.moveTo(Offset.lerp(one, two, i / 30)!);
      await tester.pump(glassPumpStep);
    }
    expect(shown, 'one');
    await rest(tester, finger, two);
    expect(shown, 'two');
    expect(held(tester), isNotNull);
    await rest(tester, finger, one);
    expect(shown, 'one');
    await finger.up();
    await tester.settleMotion();
  });

  testWidgets('a tab opens and takes a drop, in the bar and in the sidebar', (
    tester,
  ) async {
    for (final size in const [Size(402, 800), Size(1100, 800)]) {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final dropped = <String>[];
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        GlassTestApp(
          home: MotionSpringLoading<String>(
            child: GlassTabScaffold(
              tabs: [
                for (final name in ['First', 'Second', 'Third'])
                  GlassTab(
                    id: name,
                    icon: const SizedBox.square(dimension: 24),
                    drop: GlassTabDrop<String>(
                      onDrop: (drop) => dropped.add(name),
                    ),
                    label: Text(name),
                    builder: (context) => Center(
                      child: name == 'First' ? _thing : Text('page $name'),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      await tester.settleMotion();
      expect(find.text('page Second').hitTestable(), findsNothing);
      final finger = await tester.liftGlassItem(find.text('thing'));
      final tab = find.text('Second').hitTestable().evaluate().isEmpty
          ? find.text('Second')
          : find.text('Second').hitTestable();
      await rest(tester, finger, tester.getCenter(tab.first));
      await tester.pumpMotionFrames(30);
      expect(find.text('page Second'), findsOneWidget, reason: '$size');
      expect(held(tester), isNotNull);
      await finger.up();
      await tester.settleMotion();
      expect(dropped, ['Second'], reason: '$size');
    }
  });

  testWidgets('a back button pops and a row opens, once for each rest', (
    tester,
  ) async {
    var opened = 0;
    late BuildContext root;
    await tester.pumpWidget(
      MotionSpringLoading<String>(
        child: GlassTestApp(
          home: Builder(
            builder: (context) {
              root = context;
              return const Center(child: Text('root'));
            },
          ),
        ),
      ),
    );
    Navigator.of(root)
        .push(
          GlassPageRoute<void>(
            builder: (context) => GlassPageScaffold(
              navigationBar: const GlassNavigationBar(title: Text('Album')),
              child: Column(
                children: [
                  const SizedBox(height: 120),
                  _thing,
                  GlassListRow(
                    title: const Text('folder'),
                    onPressed: () => opened++,
                  ),
                  MotionSpringLoading<String>(
                    enabled: false,
                    child: GlassListRow(
                      title: const Text('delete'),
                      onPressed: () => opened = 99,
                    ),
                  ),
                ],
              ),
            ),
          ),
        )
        .ignore();
    await tester.settleMotion();
    final finger = await tester.liftGlassItem(find.text('thing'));
    await rest(tester, finger, tester.getCenter(find.text('delete')));
    expect(opened, 0);
    await rest(tester, finger, tester.getCenter(find.text('folder')));
    await tester.pumpMotionFrames(120);
    expect(opened, 1);
    await rest(tester, finger, const Offset(38, 32));
    await tester.pumpMotionFrames(60);
    expect(find.text('folder'), findsNothing);
    expect(find.text('root'), findsOneWidget);
    expect(held(tester), isNotNull);
    await finger.up();
    await tester.settleMotion();
  });

  testWidgets(
    'a thing of another type, or one the app refuses, opens nothing',
    (
      tester,
    ) async {
      var opened = 0;
      Widget folder(Widget Function(Widget row) around) => around(
        GlassListRow(title: const Text('folder'), onPressed: () => opened++),
      );
      for (final around in <Widget Function(Widget)>[
        (row) => MotionSpringLoading<int>(child: row),
        (row) => MotionSpringLoading<String>(accepts: (_) => false, child: row),
        (row) => row,
      ]) {
        await tester.pumpWidget(
          GlassTestApp(
            home: Column(
              children: [const SizedBox(height: 80), _thing, folder(around)],
            ),
          ),
        );
        final finger = await tester.liftGlassItem(find.text('thing'));
        await rest(tester, finger, tester.getCenter(find.text('folder')));
        expect(opened, 0);
        await finger.up();
        await tester.settleMotion();
      }
    },
  );
}
