// The way of a navigation bar's inline title to the room its bar's items leave
// it.
import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/device_time.dart';

void main() {
  testWidgets('a title that changes its own width stands at once, whatever '
      'the items beside it did before', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    Future<void> show({required int items, required double width}) =>
        tester.pumpWidget(
          GlassTestApp(
            home: GlassPageScaffold(
              navigationBar: GlassNavigationBar(
                title: SizedBox(
                  key: const Key('title'),
                  width: width,
                  height: 20,
                ),
                trailing: [
                  for (var i = 0; i < items; i++)
                    GlassBarItem(
                      key: ValueKey(i),
                      icon: const SizedBox.square(dimension: 20),
                      semanticLabel: 'item $i',
                      onPressed: () {},
                    ),
                ],
              ),
              child: const SizedBox.expand(),
            ),
          ),
        );
    double left() => tester.getTopLeft(find.byKey(const Key('title'))).dx;

    await show(items: 1, width: 60);
    await tester.settleMotion();
    // The room is another one, and the title fits in the middle of it still.
    await show(items: 2, width: 60);
    await tester.settleMotion();
    expect(left(), 171);
    await show(items: 2, width: 100);
    expect(left(), 151);
    await tester.pump(glassPumpStep);
    expect(left(), 151);
  });

  for (final (what, away) in [
    ('its bar', null),
    ('it alone', const GlassNavigationBar()),
  ]) {
    Future<ValueNotifier<Widget?>> pump(WidgetTester tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final bar = ValueNotifier<Widget?>(null);
      addTearDown(bar.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: ValueListenableBuilder(
            valueListenable: bar,
            builder: (_, bar, _) => GlassPageScaffold(
              navigationBar: bar as GlassNavigationBar?,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );
      return bar;
    }

    GlassNavigationBar titled(int items) => GlassNavigationBar(
      title: const Text('Title'),
      trailing: [
        for (var i = 0; i < items; i++)
          GlassBarItem(label: Text('Action $i'), onPressed: () {}),
      ],
    );

    List<String> drawn(WidgetTester tester) => [
      for (final line in (GlassContinuityProbe(tester)..sample()).drawn)
        if (line.startsWith('"Title"')) line,
    ];

    for (final (then, before, after) in [
      ('that had no room is there at once with room', 3, 1),
      ('that had room is never seen without it', 1, 3),
      ('that had room stands in another at once', 0, 1),
    ]) {
      testWidgets('a title $then, as the page takes $what away and gives it '
          'back', (tester) async {
        final bar = await pump(tester);
        bar.value = titled(after);
        await tester.settleMotion();
        final rests = drawn(tester);
        expect(rests, hasLength(after < 3 ? 1 : 0));

        bar.value = titled(before);
        await tester.settleMotion();
        bar.value = away;
        await tester.settleMotion();
        expect(drawn(tester), isEmpty);
        bar.value = titled(after);
        for (var frame = 0; frame < 30; frame++) {
          await tester.pump(glassPumpStep);
          expect(drawn(tester), rests, reason: 'frame $frame');
        }
      });
    }
  }

  group('the title of a page under another one, as its items change', () {
    const few = ['a'];
    const many = ['a', 'b', 'c'];

    Future<GlobalKey<NavigatorState>> pump(
      WidgetTester tester,
      ValueNotifier<List<String>> below,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      addTearDown(below.dispose);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        GlassTestApp(
          navigatorKey: navigator,
          home: ValueListenableBuilder(
            valueListenable: below,
            builder: (_, items, _) => GlassPageScaffold(
              navigationBar: GlassNavigationBar(
                title: const Text('Below'),
                trailing: [
                  for (final item in items)
                    GlassBarItem(
                      key: ValueKey(item),
                      icon: const SizedBox.square(dimension: 20),
                      semanticLabel: item,
                      onPressed: () {},
                    ),
                ],
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );
      unawaited(
        navigator.currentState!.push(
          GlassPageRoute<void>(
            builder: (_) => const GlassPageScaffold(
              navigationBar: GlassNavigationBar(title: Text('Above')),
              child: SizedBox.expand(),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      return navigator;
    }

    for (final (what, before, after) in [
      ('has less room', few, many),
      ('has more room', many, few),
    ]) {
      testWidgets('goes to its place where it $what under a finger that '
          'swipes the other back', (tester) async {
        final now = pinDeviceTime(tester);
        final below = ValueNotifier(before);
        await pump(tester, below);
        final finger = await tester.startGesture(const Offset(2, 400));
        final probe = GlassContinuityProbe(tester);
        Future<void> frames(int count, {required double by}) async {
          for (var i = 0; i < count; i++) {
            await finger.moveBy(Offset(by, 0), timeStamp: now());
            await tester.pump(glassPumpStep);
            probe.sample(driven: by);
          }
        }

        await frames(14, by: 14);
        below.value = after;
        await frames(40, by: 1);
        expect(probe.takeJumps(), isEmpty);
        await finger.up(timeStamp: now());
        await tester.settleMotion();
      });

      for (final (moment, covered) in [
        ('before', true),
        ('in the frame of', false),
      ]) {
        testWidgets('is in its place where it $what $moment the pop that shows '
            'it', (tester) async {
          Future<List<double>> places(List<String> stood) async {
            final below = ValueNotifier(stood);
            final navigator = await pump(tester, below);
            if (covered) {
              below.value = after;
              await tester.settleMotion();
            }
            navigator.currentState!.pop();
            below.value = after;
            final places = <double>[];
            for (var i = 0; i < 40; i++) {
              await tester.pump(glassPumpStep);
              places.add(tester.getTopLeft(find.text('Below')).dx);
            }
            await tester.settleMotion();
            await tester.pumpWidget(const SizedBox());
            return places;
          }

          expect(await places(before), await places(after));
        });
      }
    }
  });
}
