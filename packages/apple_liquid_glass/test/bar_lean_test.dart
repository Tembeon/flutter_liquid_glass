// The items of a bar while a finger that swipes its page back leans them toward
// the page below.
import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/device_time.dart';

GlassBarItem _icon(String name) => GlassBarItem(
  key: ValueKey(name),
  icon: SizedBox.square(
    key: ValueKey('icon $name'),
    dimension: 20,
    child: const ColoredBox(color: Color(0xFF204060)),
  ),
  semanticLabel: name,
  onPressed: () {},
);

void main() {
  for (final (what, below, before, after) in [
    ('items that come', 'a d e f', 'a', 'a b c'),
    ('items that go', 'a d e f', 'a b c', 'a'),
    ('a capsule that parts', 'c g', 'd g b a', 'd | g'),
    ('capsules that become one', 'c g', 'd | g', 'd g b a'),
    ('an item that comes below', 'a b -> a b c', 'a', 'a'),
    ('capsules that part below', 'g b d -> f d | a | g | b', 'f', 'f'),
    ('a bar below that empties', 'a b ->', 'a', 'a'),
    ('a bar below that fills', '-> a b', 'a', 'a'),
    ('a change of both bars', 'c g -> g | d', 'd g b a', 'd | g'),
  ]) {
    for (final direction in TextDirection.values) {
      testWidgets('$what as the finger moves: they move on from where they '
          'lean, glyphs and glass, ${direction.name}', (tester) async {
        final now = pinDeviceTime(tester);
        GlassTestWindows.iPhone.apply(tester);
        final navigator = GlobalKey<NavigatorState>();
        final changed = ValueNotifier(false);
        addTearDown(changed.dispose);
        Widget page(String before, String after) => ValueListenableBuilder(
          valueListenable: changed,
          builder: (_, changed, _) => GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              trailing: [
                for (final name in (changed ? after : before).split(' '))
                  if (name == '|')
                    const GlassBarSpacer()
                  else if (name.isNotEmpty)
                    _icon(name),
              ],
            ),
            child: const SizedBox.expand(),
          ),
        );
        final [belowBefore, ...rest] = [
          for (final names in below.split('->')) names.trim(),
        ];
        await tester.pumpWidget(
          GlassTestApp(
            navigatorKey: navigator,
            textDirection: direction,
            home: page(belowBefore, rest.firstOrNull ?? belowBefore),
          ),
        );
        unawaited(
          navigator.currentState!.push(
            GlassPageRoute<void>(builder: (_) => page(before, after)),
          ),
        );
        await tester.settleMotion();
        final (edge, inward) = switch (direction) {
          .ltr => (2.0, 1.0),
          .rtl => (GlassTestWindows.iPhone.size.width - 2, -1.0),
        };
        final finger = await tester.startGesture(Offset(edge, 400));
        Future<void> move(double by) async {
          await finger.moveBy(Offset(by * inward, 0), timeStamp: now());
          await tester.pump(glassPumpStep);
        }

        for (var i = 0; i < 14; i++) {
          await move(14);
        }
        final probe = GlassContinuityProbe(tester)..sample();
        Future<void> frames(int count) async {
          for (var i = 0; i < count; i++) {
            await move(1);
            probe.sample(driven: 1);
          }
        }

        await frames(4);
        changed.value = true;
        await frames(40);
        expect(probe.takeJumps(), isEmpty);
        await finger.up(timeStamp: now());
        await tester.settleMotion();
      });
    }
  }

  testWidgets('a page caught on its way in after the window turned leans them '
      'toward where they stand in the turned window', (tester) async {
    final now = pinDeviceTime(tester);
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final source = MotionSource();
    Widget page(List<String> trailing, {Widget? child}) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        trailing: [for (final name in trailing) _icon(name)],
      ),
      child: child ?? const SizedBox.expand(),
    );
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        home: page(
          ['a', 'b'],
          child: Align(
            child: GlassZoomSource(
              source: source,
              child: const SizedBox.square(dimension: 120),
            ),
          ),
        ),
      ),
    );
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(source: source, builder: (_) => page(['c'])),
      ),
    );
    await tester.pumpMotionFrames(16);
    tester.view.physicalSize = tester.view.physicalSize.flipped;
    await tester.pumpMotionFrames(4);
    final probe = GlassContinuityProbe(tester)..sample();
    final finger = await tester.startGesture(const Offset(300, 200));
    for (var i = 0; i < 12; i++) {
      await finger.moveBy(const Offset(3, 9), timeStamp: now());
      await tester.pump(glassPumpStep);
      probe.sample(driven: 10);
    }
    expect(probe.takeJumps(), isEmpty);
    await finger.up(timeStamp: now());
    await tester.settleMotion();
  });

  // The app puts another page in place of the one a finger moves, by the
  // navigator's own call: that one is gone in the frame, and its swipe with it.
  for (final held in [true, false]) {
    for (final direction in TextDirection.values) {
      testWidgets('a page in place of the one a finger '
          '${held ? 'holds' : 'let go of'} has its bar where it stands at once '
          'and to the end, glyphs and glass, ${direction.name}', (
        tester,
      ) async {
        final now = pinDeviceTime(tester);
        GlassTestWindows.iPhone.apply(tester);
        Route<void> page(List<String> trailing) => GlassPageRoute<void>(
          builder: (_) => GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              trailing: [for (final name in trailing) _icon(name)],
            ),
            child: const SizedBox.expand(),
          ),
        );
        Future<NavigatorState> show(List<Route<void>> pages) async {
          final navigator = GlobalKey<NavigatorState>();
          await tester.pumpWidget(
            GlassTestApp(
              key: UniqueKey(),
              textDirection: direction,
              home: Navigator(
                key: navigator,
                onGenerateInitialRoutes: (_, _) => pages,
              ),
            ),
          );
          await tester.settleMotion();
          return navigator.currentState!;
        }

        List<Rect> bar() => [
          tester.getRect(find.byKey(const ValueKey('icon a'))),
          for (final container in tester.probeGlassContainers(
            find.byType(GlassContainer),
          ))
            for (final body in container.bodies)
              if (body.isShown && !body.rect.isEmpty) body.scaledRect,
        ]..sort((a, b) => a.left.compareTo(b.left));

        await show([
          page(['a', 'b']),
          page(['a']),
        ]);
        final stands = bar();

        final swiped = page(['a']);
        final navigator = await show([
          page(['a', 'b']),
          swiped,
        ]);
        final (edge, inward) = switch (direction) {
          .ltr => (2.0, 1.0),
          .rtl => (GlassTestWindows.iPhone.size.width - 2, -1.0),
        };
        final finger = await tester.startGesture(Offset(edge, 400));
        Future<void> move(double by) async {
          await finger.moveBy(Offset(by * inward, 0), timeStamp: now());
          await tester.pump(glassPumpStep);
        }

        for (var i = 0; i < 12; i++) {
          await move(15);
        }
        for (var i = 0; i < 4; i++) {
          await move(-2);
        }
        if (!held) {
          await finger.up(timeStamp: now());
          await tester.pumpMotionFrames(3);
        }
        expect(bar(), isNot(stands), reason: 'the bar leans');

        navigator.replace(oldRoute: swiped, newRoute: page(['a']));
        for (var i = 0; i < 40; i++) {
          held ? await move(1) : await tester.pump(glassPumpStep);
          expect(bar(), stands, reason: 'frame $i');
        }
        if (held) await finger.up(timeStamp: now());
        await tester.settleMotion();
        expect(bar(), stands);
      });
    }
  }
}
