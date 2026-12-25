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
  for (final (what, before, after) in [
    ('comes beside them', ['a'], ['a', 'b', 'c']),
    ('goes from beside them', ['a', 'b', 'c'], ['a']),
  ]) {
    testWidgets('an item that $what as the finger moves moves them on from '
        'where they lean, glyphs and glass', (tester) async {
      final now = pinDeviceTime(tester);
      GlassTestWindows.iPhone.apply(tester);
      final navigator = GlobalKey<NavigatorState>();
      final items = ValueNotifier(before);
      addTearDown(items.dispose);
      Widget page(List<String> trailing) => GlassPageScaffold(
        navigationBar: GlassNavigationBar(
          trailing: [for (final name in trailing) _icon(name)],
        ),
        child: const SizedBox.expand(),
      );
      await tester.pumpWidget(
        GlassTestApp(
          navigatorKey: navigator,
          home: page(['a', 'd', 'e', 'f']),
        ),
      );
      unawaited(
        navigator.currentState!.push(
          GlassPageRoute<void>(
            builder: (_) => ValueListenableBuilder(
              valueListenable: items,
              builder: (_, items, _) => page(items),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      final finger = await tester.startGesture(const Offset(2, 400));
      Future<void> move(double by) async {
        await finger.moveBy(Offset(by, 0), timeStamp: now());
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
      items.value = after;
      await frames(40);
      expect(probe.takeJumps(), isEmpty);
      await finger.up(timeStamp: now());
      await tester.settleMotion();
    });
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
}
