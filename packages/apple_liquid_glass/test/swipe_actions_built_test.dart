import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/swipe_rows.dart';

void main() {
  late Map<String, int> built;
  late Map<String, GlassSwipeActionsController> controllers;

  Widget row(String name) => RawGlassSwipeActions(
    key: ValueKey(name),
    controller: controllers[name],
    trailing: [
      GlassSwipeAction(title: 'Delete $name', onPressed: () {}),
      GlassSwipeAction(title: 'Flag $name', onPressed: () {}),
    ],
    actionBuilder: (context, details) {
      built[name] = (built[name] ?? 0) + 1;
      return SizedBox(
        width: swipeActionWidth,
        child: Text(details.action.title),
      );
    },
    child: SizedBox(height: 53, child: Text(name)),
  );

  Future<void> show(WidgetTester tester, List<String> names) async {
    built = {};
    controllers = {
      for (final name in names) name: GlassSwipeActionsController(),
    };
    for (final controller in controllers.values) {
      addTearDown(controller.dispose);
    }
    await tester.pumpWidget(
      swipeHost(ListView(children: [for (final name in names) row(name)])),
    );
    await tester.settleMotion();
  }

  // Where the row stands in each frame of what [start] begins.
  Future<List<double>> path(
    WidgetTester tester,
    String name,
    Future<void> Function() start,
  ) async {
    await start();
    final path = <double>[];
    for (var i = 0; i < 40; i++) {
      await tester.pump(glassPumpStep);
      path.add(leftOf(tester, name));
    }
    await tester.settleMotion();
    return path..add(leftOf(tester, name));
  }

  testWidgets('a row builds no action before a finger comes down on it, and '
      'keeps what it built', (tester) async {
    await show(tester, ['a', 'b']);
    expect(built, isEmpty);
    expect(find.text('Delete a', skipOffstage: false), findsNothing);

    final finger = await tester.startGesture(tester.getCenter(find.text('a')));
    await tester.pump();
    expect(built, {'a': 2});
    await finger.moveBy(const Offset(-swipeOpen, 0));
    await tester.pump(swipeCatchUp);
    expect(find.text('Delete a'), findsOneWidget);
    await finger.up();
    await tester.settleMotion();
    expect(leftOf(tester, 'a'), -swipeStrip);

    controllers['a']!.close();
    await tester.settleMotion();
    expect(leftOf(tester, 'a'), 0);
    expect(built, {'a': 2});
  });

  testWidgets('a row that no finger came down on is as many elements with four '
      'actions as with one', (tester) async {
    Future<int> elementsWith(int actions) async {
      await tester.pumpWidget(
        swipeHost(
          RawGlassSwipeActions(
            key: ValueKey(actions),
            trailing: [
              for (var i = 0; i < actions; i++)
                GlassSwipeAction(title: '$i', onPressed: () {}),
            ],
            actionBuilder: (context, details) => const SizedBox(width: 74),
            child: const SizedBox(height: 53),
          ),
        ),
      );
      var elements = 0;
      void count(Element element) {
        elements++;
        element.visitChildren(count);
      }

      count(tester.element(find.byType(RawGlassSwipeActions)));
      return elements;
    }

    expect(await elementsWith(4), await elementsWith(1));
  });

  testWidgets('a row offers its actions to accessibility before it built one', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await show(tester, ['a']);
    final node = tester.getSemantics(find.text('a'));
    expect(
      [
        for (final id
            in node.getSemanticsData().customSemanticsActionIds ?? <int>[])
          CustomSemanticsAction.getAction(id)!.label,
      ],
      ['Delete a', 'Flag a'],
    );
    expect(built, isEmpty);
    semantics.dispose();
  });

  testWidgets('a row opened from code goes the same way whether or not it '
      'built its actions', (tester) async {
    await show(tester, ['new', 'touched']);
    await tester.tap(find.text('touched'));
    await tester.settleMotion();
    expect(built, {'touched': 2});

    final touched = await path(
      tester,
      'touched',
      () async => controllers['touched']!.open(),
    );
    expect(touched.last, -swipeStrip);
    final fresh = await path(
      tester,
      'new',
      () async => controllers['new']!.open(),
    );
    expect(fresh, [for (final x in touched) closeTo(x, 1e-9)]);
  });

  testWidgets('a row opened as the app builds goes the same way too', (
    tester,
  ) async {
    await show(tester, ['new', 'touched']);
    final toOpen = ValueNotifier<String?>(null);
    addTearDown(toOpen.dispose);
    await tester.pumpWidget(
      swipeHost(
        ValueListenableBuilder(
          valueListenable: toOpen,
          builder: (context, name, rows) {
            if (name != null) controllers[name]!.open();
            return rows!;
          },
          child: ListView(children: [row('new'), row('touched')]),
        ),
      ),
    );
    await tester.tap(find.text('touched'));
    await tester.settleMotion();

    final touched = await path(
      tester,
      'touched',
      () async => toOpen.value = 'touched',
    );
    expect(touched.last, -swipeStrip);
    final fresh = await path(tester, 'new', () async => toOpen.value = 'new');
    expect(fresh, [for (final x in touched) closeTo(x, 1e-9)]);
  });

  testWidgets('a row opened and closed from code before a frame stays closed', (
    tester,
  ) async {
    await show(tester, ['a']);
    controllers['a']!
      ..open()
      ..close();
    await tester.settleMotion();
    expect(leftOf(tester, 'a'), 0);
    expect(controllers['a']!.openSide, isNull);
  });

  testWidgets('a flick within one frame opens a row that built no action '
      'before it', (tester) async {
    await show(tester, ['a']);
    final finger = await tester.createGesture();
    await finger.down(tester.getCenter(find.text('a')));
    for (var i = 1; i <= 4; i++) {
      await finger.moveBy(
        const Offset(-20, 0),
        timeStamp: Duration(milliseconds: 3 * i),
      );
    }
    await finger.up(timeStamp: const Duration(milliseconds: 13));
    await tester.settleMotion();
    expect(leftOf(tester, 'a'), -swipeStrip);
    expect(find.text('Delete a'), findsOneWidget);
  });

  testWidgets('a finger that comes down, swipes and lifts between two frames '
      'sends a row the same way whether or not it built its actions', (
    tester,
  ) async {
    for (final swipe in [-30.0, -swipeOpen, -200.0, 60.0]) {
      await tester.pumpWidget(const SizedBox());
      await show(tester, ['new', 'touched']);
      await tester.tap(find.text('touched'));
      await tester.settleMotion();
      expect(built, {'touched': 2});

      Future<void> flick(String name) async {
        final finger = await tester.startGesture(
          tester.getCenter(find.text(name)),
        );
        for (var i = 0; i < 4; i++) {
          await finger.moveBy(Offset(swipe / 4, 0));
        }
        await finger.up();
      }

      final touched = await path(tester, 'touched', () => flick('touched'));
      final fresh = await path(tester, 'new', () => flick('new'));
      expect(
        fresh,
        [for (final x in touched) closeTo(x, 1e-9)],
        reason: 'swiped by $swipe',
      );
    }
  });

  testWidgets('a finger that takes a row its last swipe let go of before a '
      'frame has it, whether or not the row built its actions', (tester) async {
    await show(tester, ['new', 'touched']);
    await tester.tap(find.text('touched'));
    await tester.settleMotion();

    Future<List<double>> swipeTwice(String name) async {
      final at = tester.getCenter(find.text(name));
      final first = await tester.startGesture(at);
      await first.moveBy(const Offset(-swipeOpen, 0));
      await first.up();
      final second = await tester.startGesture(at, pointer: 100);
      await second.moveBy(const Offset(-60, 0));
      final frames = <double>[];
      for (var i = 0; i < 10; i++) {
        await second.moveBy(const Offset(12, 0));
        await tester.pump(glassPumpStep);
        frames.add(leftOf(tester, name));
      }
      await second.up();
      await tester.settleMotion();
      return [...frames, leftOf(tester, name)];
    }

    final touched = await swipeTwice('touched');
    final fresh = await swipeTwice('new');
    expect(fresh, [for (final x in touched) closeTo(x, 1e-9)]);
    expect(controllers['new']!.openSide, controllers['touched']!.openSide);
  });
}
