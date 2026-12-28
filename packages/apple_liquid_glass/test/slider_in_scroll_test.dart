import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// What a slider stands in: every one of them scrolls.
enum _Host(final String name, {final Axis axis = Axis.vertical}) {
  list('a list'),
  row('a row with swipe actions'),
  menu('a card with a context menu'),
  pushed('a page over another'),
  along('a list that scrolls along the track', axis: Axis.horizontal);

  Widget around(Widget slider) {
    final box = SizedBox(width: 300, height: 60, child: slider);
    return switch (this) {
      row => GlassSwipeActions(
        trailing: [GlassSwipeAction(title: 'Archive', onPressed: () {})],
        child: Center(child: box),
      ),
      menu => Center(
        child: GlassContextMenu(
          menuChildren: [GlassMenuItem(title: 'Copy', onPressed: () {})],
          child: box,
        ),
      ),
      _ => Center(child: box),
    };
  }
}

void main() {
  late ScrollController scroll;
  late List<String> said;
  late GlassSliderDetails details;

  setUp(() {
    scroll = ScrollController();
    said = [];
    addTearDown(scroll.dispose);
  });

  double lift() {
    final width = details.thumb.value.rect!.width;
    return width - details.metrics.thumbSize.width;
  }

  Widget page(_Host host) => ListView(
    controller: scroll,
    scrollDirection: host.axis,
    children: [
      host.around(
        RawGlassSlider(
          value: 0.5,
          onChanged: (_) => said.add('changed'),
          onChangeStart: (_) => said.add('start'),
          onChangeEnd: (_) => said.add('end'),
          builder: (context, it) {
            details = it;
            return const SizedBox.expand();
          },
        ),
      ),
      const SizedBox.square(dimension: 3000),
    ],
  );

  Future<void> pump(WidgetTester tester, _Host host) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        home: host == _Host.pushed ? const SizedBox.expand() : page(host),
      ),
    );
    if (host == _Host.pushed) {
      navigator.currentState!
          .push(GlassPageRoute<void>(builder: (_) => page(host)))
          .ignore();
    }
    await tester.settleMotion();
  }

  for (final host in _Host.values) {
    testWidgets('in ${host.name} the thumb lifts as a finger lands on it', (
      tester,
    ) async {
      await pump(tester, host);
      final finger = await tester.startGesture(
        tester.getCenter(find.byType(RawGlassSlider)),
      );
      expect(said, ['start']);
      await tester.pump(glassPumpStep);
      await tester.pump(glassPumpStep);
      expect(lift(), greaterThan(0));
      await finger.up();
      await tester.settleMotion();
      expect(said, ['start', 'end']);
      expect(lift(), closeTo(0, 0.01));
    });

    for (final (pace, step) in const [
      ('drag', Offset(0, -10)),
      ('flick', Offset(0, -60)),
    ]) {
      testWidgets('in ${host.name} a $pace across the track from the thumb '
          'scrolls nothing and leaves the thumb lifted', (tester) async {
        await pump(tester, host);
        final finger = await tester.startGesture(
          tester.getCenter(find.byType(RawGlassSlider)),
        );
        await tester.pump(glassPumpStep);
        for (var moved = 0.0; moved < 120; moved += step.distance) {
          await finger.moveBy(step);
          await tester.pump(glassPumpStep);
          expect(lift(), greaterThan(0));
        }
        expect(scroll.offset, 0);
        expect(said, ['start']);
        await finger.up();
        await tester.settleMotion();
        expect(scroll.offset, 0);
        expect(said, ['start', 'end']);
      });
    }
  }

  testWidgets('in a list that scrolls along the track the thumb goes with the '
      'finger, and the list stays', (tester) async {
    await pump(tester, _Host.along);
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(RawGlassSlider)),
    );
    for (var i = 0; i < 6; i++) {
      await finger.moveBy(const Offset(-10, 0));
      await tester.pump(glassPumpStep);
    }
    await finger.up();
    await tester.settleMotion();
    expect(scroll.offset, 0);
    expect(said, containsAllInOrder(['start', 'changed', 'end']));
  });

  for (final (height, detents) in const [
    ('half open', [GlassSheetDetent.medium, GlassSheetDetent.large]),
    ('open whole', [GlassSheetDetent.large]),
  ]) {
    for (final (:way, :step) in const [
      (way: 'up', step: Offset(0, -10)),
      (way: 'down', step: Offset(0, 10)),
      (way: 'up in one flick', step: Offset(0, -60)),
      (way: 'down in one flick', step: Offset(0, 60)),
    ]) {
      testWidgets('in a list of a sheet $height a finger from the thumb $way '
          'moves neither, and the slider keeps it to its release', (
        tester,
      ) async {
        final navigator = GlobalKey<NavigatorState>();
        await tester.pumpWidget(
          GlassTestApp(navigatorKey: navigator, home: const SizedBox.expand()),
        );
        showGlassSheet<void>(
          context: navigator.currentContext!,
          detents: detents,
          builder: (_) => page(_Host.list),
        ).ignore();
        await tester.settleMotion();
        final slider = find.byType(RawGlassSlider);
        final place = tester.getTopLeft(slider);
        final finger = await tester.startGesture(tester.getCenter(slider));
        await tester.pump(glassPumpStep);
        for (var moved = 0.0; moved < 120; moved += step.distance) {
          await finger.moveBy(step);
          await tester.pump(glassPumpStep);
          expect(lift(), greaterThan(0));
          // A sheet half open swells under any finger, by 2 to 4 points here
          // on iOS.
          expect((tester.getTopLeft(slider) - place).distance, lessThan(4));
        }
        expect(said, ['start']);
        await finger.up();
        await tester.settleMotion();
        expect(said, ['start', 'end']);
        expect(scroll.offset, 0);
        expect(
          (tester.getTopLeft(slider) - place).distance,
          closeTo(0, 0.01),
        );
        expect(lift(), closeTo(0, 0.01));
      });
    }
  }

  testWidgets('a finger beside the thumb scrolls the list, and the slider '
      'hears nothing of it', (tester) async {
    await pump(tester, _Host.list);
    final box = tester.getRect(find.byType(RawGlassSlider));
    final finger = await tester.startGesture(
      box.centerLeft + const Offset(20, 0),
    );
    for (var i = 0; i < 6; i++) {
      await finger.moveBy(const Offset(0, -20));
      await tester.pump(glassPumpStep);
      expect(lift(), 0);
    }
    expect(scroll.offset, greaterThan(50));
    await finger.up();
    await tester.settleMotion();
    expect(said, isEmpty);
  });
}
