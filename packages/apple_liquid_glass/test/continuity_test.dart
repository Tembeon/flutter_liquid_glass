// Jumps the walks of continuity_walks found, each cut down to the
// widget and the moment that made it.

import 'dart:async';
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/menu_anchor_look.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/capturing_view.dart';
import 'support/device_time.dart';
import 'support/tab_bar.dart';

/// Pumps [count] frames, each read by [probe].
Future<void> _frames(
  WidgetTester tester,
  GlassContinuityProbe probe,
  int count,
) => probe.pump(count);

/// A probe that has read [tester]'s view at rest.
Future<GlassContinuityProbe> _atRest(WidgetTester tester) async {
  await tester.settleMotion();
  final probe = GlassContinuityProbe(tester);
  await _frames(tester, probe, 3);
  return probe;
}

/// Islands of [row]'s ids in a row, the one of the id `a` wide or not, on an
/// implicit animation of the app's.
Widget _islands(ValueNotifier<({bool wide, List<String> ids})> row) =>
    GlassTestApp(
      home: Center(
        child: GlassContainer(
          spacing: 16,
          child: ValueListenableBuilder(
            valueListenable: row,
            builder: (context, row, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final id in row.ids)
                  Padding(
                    key: ValueKey(id),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: GlassIsland(
                      id: id,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        width: row.wide && id == 'a' ? 110 : 60,
                        height: 48,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

const _green = Color(0x9928B070);

void main() {
  testWidgets("an island's glass follows a layout that shrinks or widens it "
      'by itself to the end of the way', (tester) async {
    final row = ValueNotifier((wide: true, ids: ['a', 'b', 'c']));
    addTearDown(row.dispose);
    await tester.pumpWidget(_islands(row));
    final probe = await _atRest(tester);
    for (final wide in [false, true]) {
      row.value = (wide: wide, ids: row.value.ids);
      await _frames(tester, probe, 60);
      expect(probe.takeJumps(), isEmpty);
    }
  });

  testWidgets('an island resized while it still swells for a neighbour that '
      'left swells at the size it has', (tester) async {
    final row = ValueNotifier((wide: true, ids: ['a', 'b', 'c']));
    addTearDown(row.dispose);
    await tester.pumpWidget(_islands(row));
    final probe = await _atRest(tester);
    row.value = (wide: true, ids: ['a', 'c']);
    await _frames(tester, probe, 5);
    withoutAnimation(() => row.value = (wide: false, ids: ['a', 'c']));
    await _frames(tester, probe, 60);
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets('islands a layout animates by itself slide on as another goes '
      'or comes in the middle of it', (tester) async {
    final row = ValueNotifier((wide: true, ids: ['a', 'b', 'c']));
    addTearDown(row.dispose);
    await tester.pumpWidget(_islands(row));
    final probe = await _atRest(tester);
    for (final ids in [
      ['a', 'c'],
      ['a', 'b', 'c'],
    ]) {
      row.value = (wide: !row.value.wide, ids: row.value.ids);
      await _frames(tester, probe, 5);
      row.value = (wide: row.value.wide, ids: ids);
      await _frames(tester, probe, 60);
      expect(probe.takeJumps(), isEmpty);
    }
  });

  for (final axis in Axis.values) {
    testWidgets('a ${axis.name} union of islands that stood goes on from the '
        'glass of its first or of the union they were in, one that is no more '
        'parts between them, and one left to an island is its glass', (
      tester,
    ) async {
      final unions = ValueNotifier<List<String?>>([null, null, null, null]);
      addTearDown(unions.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: Center(
            child: GlassContainer(
              spacing: 12,
              child: ValueListenableBuilder(
                valueListenable: unions,
                builder: (context, unions, _) => Flex(
                  direction: axis,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (i, union) in unions.indexed)
                      Padding(
                        key: ValueKey(i),
                        padding: const EdgeInsets.all(5),
                        child: GlassIsland(
                          id: i,
                          union: union,
                          child: const SizedBox(width: 60, height: 48),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final probe = await _atRest(tester);
      for (final next in [
        ['one', 'one', 'one', null],
        // Two of the three go on as a union of their own.
        ['one', 'two', 'two', null],
        // The whole union goes on under another name.
        ['one', 'three', 'three', 'three'],
        // In the middle of the way.
        ['four', 'four', 'four', 'four'],
        [null, null, null, null],
        ['one', 'one', 'one', null],
        // The first is alone in the glass of the three.
        [null, 'two', 'two', null],
        [null, null, null, null],
        // A union joins one that stays.
        ['one', 'one', 'two', 'two'],
        ['one', 'one', 'one', 'one'],
        // The others leave the container, and the last is what is left.
        [null],
      ]) {
        unions.value = next;
        await _frames(tester, probe, next.last == 'three' ? 6 : 60);
        expect(probe.takeJumps(), isEmpty, reason: '$next');
      }
    });
  }

  for (var seed = 0; seed < 8; seed++) {
    testWidgets('islands that come, go and change their unions jump nowhere, '
        'though the row they stand in recenters: walk $seed', (tester) async {
      final random = math.Random(seed);
      final row = ValueNotifier<Map<int, String?>>({
        for (var id = 0; id < 4; id++) id: null,
      });
      addTearDown(row.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: Center(
            child: GlassContainer(
              spacing: 12,
              child: ValueListenableBuilder(
                valueListenable: row,
                builder: (context, row, _) => Flex(
                  direction: seed.isEven ? Axis.horizontal : Axis.vertical,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final MapEntry(key: id, value: union) in row.entries)
                      Padding(
                        key: ValueKey(id),
                        padding: const EdgeInsets.all(5),
                        child: GlassIsland(
                          id: id,
                          union: union,
                          child: const SizedBox(width: 60, height: 48),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final probe = await _atRest(tester);
      for (var step = 0; step < 12; step++) {
        final from = row.value;
        row.value = {
          for (var id = 0; id < 4; id++)
            if (random.nextInt(5) != 0)
              id: const [null, 'a', 'b', 'a'][random.nextInt(4)],
        };
        await _frames(tester, probe, 60);
        expect(probe.takeJumps(), isEmpty, reason: '$from to ${row.value}');
      }
    });
  }

  testWidgets('an open popover takes the new size of its content on a spring, '
      'its content with it, also on its way to another', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final size = ValueNotifier(const Size(200, 140));
    addTearDown(size.dispose);
    final source = MotionSource();
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: GlassZoomSource(
            source: source,
            child: const SizedBox(
              key: ValueKey('anchor'),
              width: 80,
              height: 40,
            ),
          ),
        ),
      ),
    );
    unawaited(
      showGlassPopover<void>(
        context: tester.element(find.byKey(const ValueKey('anchor'))),
        anchor: GlassAnchor.source(source),
        adaptation: GlassPopoverAdaptation.none,
        builder: (_) => ValueListenableBuilder(
          valueListenable: size,
          builder: (_, size, _) => SizedBox.fromSize(
            size: size,
            child: const Center(child: Text('body')),
          ),
        ),
      ),
    );
    final probe = await _atRest(tester);
    for (final (next, frames) in const [
      (Size(200, 260), 60),
      (Size(300, 140), 5),
      (Size(300, 260), 60),
      (Size(200, 140), 60),
    ]) {
      size.value = next;
      await _frames(tester, probe, frames);
      expect(probe.takeJumps(), isEmpty, reason: '$next');
    }
    expect(
      tester.getSize(
        find.ancestor(of: find.text('body'), matching: find.byType(Center)),
      ),
      const Size(200, 140),
    );
  });

  testWidgets('glass loses its tint by and by as its island turns interactive '
      'in the same change', (tester) async {
    final open = ValueNotifier(true);
    addTearDown(open.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: GlassContainer(
            child: ValueListenableBuilder(
              valueListenable: open,
              builder: (_, open, _) => GlassIsland(
                id: 'a',
                interactive: !open,
                glass: Glass.regular(tint: open ? _green : null),
                child: const SizedBox(width: 200, height: 60),
              ),
            ),
          ),
        ),
      ),
    );
    final probe = await _atRest(tester);
    for (final next in [false, true]) {
      withGlassContainerAnimation(() => open.value = next);
      await _frames(tester, probe, 60);
      expect(probe.takeJumps(), isEmpty, reason: '$next');
    }
  });

  for (final union in [null, 'one']) {
    testWidgets("an island's corners go with its size to another shape"
        '${union == null ? '' : ', in a union too'}', (tester) async {
      final open = ValueNotifier(false);
      addTearDown(open.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: Center(
            child: GlassContainer(
              child: ValueListenableBuilder(
                valueListenable: open,
                builder: (_, open, _) => GlassIsland(
                  id: 'a',
                  union: union,
                  shape: LiquidRoundedSuperellipse(radius: open ? 30 : 100),
                  child: SizedBox(
                    width: open ? 340 : 168,
                    height: open ? 96 : 60,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final probe = await _atRest(tester);
      for (final next in [true, false]) {
        withGlassContainerAnimation(() => open.value = next);
        await _frames(tester, probe, 4);
        // Turned round on its way.
        withGlassContainerAnimation(() => open.value = !next);
        await _frames(tester, probe, 4);
        withGlassContainerAnimation(() => open.value = next);
        await _frames(tester, probe, 60);
        expect(probe.takeJumps(), isEmpty, reason: '$next');
      }
    });
  }

  testWidgets('a button with corners of its own keeps them as its menu fades '
      'in and out in its place under Reduce Motion', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(
          disableAnimations: true,
          reduceMotion: true,
        );
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: GlassMenuAnchor(
            menuChildren: [GlassMenuItem(title: 'Copy', onPressed: () {})],
            builder: (context, controller, _) => GlassButton(
              onPressed: controller.open,
              style: GlassButton.styleFrom(
                shape: const LiquidRoundedRectangle(radius: 3),
              ),
              child: const Text('More'),
            ),
          ),
        ),
      ),
    );
    final probe = await _atRest(tester);
    await tester.tap(find.text('More'));
    await _frames(tester, probe, 60);
    await tester.tapAt(const Offset(20, 700));
    await _frames(tester, probe, 90);
    expect(probe.takeJumps(), isEmpty);
  });

  for (final direction in TextDirection.values) {
    testWidgets('a title that other items of its bar leave no room fades away '
        'and back with them (${direction.name})', (tester) async {
      const GlassTestWindow('w', size: Size(320, 640)).apply(tester);
      final crowded = ValueNotifier(false);
      addTearDown(crowded.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          textDirection: direction,
          home: ValueListenableBuilder(
            valueListenable: crowded,
            builder: (_, crowded, _) => GlassPageScaffold(
              navigationBar: GlassNavigationBar(
                title: const Text('Boxes'),
                trailing: [
                  if (crowded)
                    GlassBarItem(
                      key: const ValueKey('extra'),
                      label: const Text('An extra'),
                      onPressed: () {},
                    ),
                  GlassBarItem(
                    key: const ValueKey('add'),
                    label: const Text('Add'),
                    onPressed: () {},
                  ),
                ],
              ),
              child: const SizedBox(),
            ),
          ),
        ),
      );
      final probe = await _atRest(tester);
      bool drawn() => probe.drawn.any((item) => item.startsWith('"Boxes"'));
      expect(drawn(), isTrue);
      for (final now in [true, false]) {
        crowded.value = now;
        await _frames(tester, probe, 90);
        expect(drawn(), !now);
        expect(probe.takeJumps(), isEmpty);
      }
      // Turned round on its way.
      for (final now in [true, false]) {
        crowded.value = now;
        await _frames(tester, probe, 6);
      }
      await _frames(tester, probe, 90);
      expect(drawn(), isTrue);
      expect(probe.takeJumps(), isEmpty);
    });
  }

  testWidgets("a bar's title goes to the room other items leave it as their "
      'capsules do, also on its way to another', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final items = ValueNotifier(1);
    addTearDown(items.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: ValueListenableBuilder(
          valueListenable: items,
          builder: (_, count, _) => GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: const Text('Notes'),
              trailing: [
                for (var i = 0; i < count; i++)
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
      ),
    );
    final title = find.text('Notes');
    final probe = await _atRest(tester);
    final centered = tester.getTopLeft(title);
    for (final (count, frames) in const [(3, 60), (1, 8), (3, 8), (1, 60)]) {
      items.value = count;
      await _frames(tester, probe, frames);
      if (count == 3 && frames == 60) {
        expect(tester.getTopLeft(title).dx, lessThan(centered.dx - 20));
      }
      expect(
        probe.takeJumps().where((jump) => jump.widget.contains('Notes')),
        isEmpty,
        reason: '$count',
      );
    }
    await tester.settleMotion();
    expect(tester.getTopLeft(title), centered);
  });

  testWidgets('a button of a bar stays as another beside it turns into one '
      'that takes a capsule of its own', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final done = ValueNotifier(false);
    addTearDown(done.dispose);
    GlassBarItem icon(String name) => GlassBarItem(
      key: ValueKey(name),
      icon: const SizedBox.square(
        dimension: 20,
        child: ColoredBox(color: Color(0xFF204060)),
      ),
      semanticLabel: name,
      onPressed: () {},
    );
    await tester.pumpWidget(
      GlassTestApp(
        home: ValueListenableBuilder(
          valueListenable: done,
          builder: (_, done, _) => GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              trailing: [
                icon('Share'),
                if (done)
                  GlassBarItem.prominent(
                    key: const ValueKey('Done'),
                    label: const Text('Done'),
                    onPressed: () {},
                  )
                else
                  icon('Edit'),
                icon('More'),
              ],
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    final probe = await _atRest(tester);
    for (final next in [true, false]) {
      done.value = next;
      await _frames(tester, probe, 60);
      expect(probe.takeJumps(), isEmpty, reason: '$next');
    }
  });

  testWidgets('a tint comes to flat glass, turns and goes with the body there '
      'all the way', (tester) async {
    final tint = ValueNotifier<Color?>(null);
    addTearDown(tint.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: GlassContainer(
            child: ValueListenableBuilder(
              valueListenable: tint,
              builder: (_, tint, _) => GlassIsland(
                id: 'one',
                glass: Glass.regular(tint: tint),
                child: const SizedBox(width: 60, height: 48),
              ),
            ),
          ),
        ),
      ),
    );
    final probe = await _atRest(tester);
    for (final next in const [
      Color(0xFF0088FF),
      Color(0xFFFF3B30),
      null,
      Color(0x800088FF),
      // One that shows the page turns into one that does not, and goes.
      Color(0xFFFF3B30),
      Color(0x660088FF),
      null,
    ]) {
      tint.value = next;
      await _frames(tester, probe, 60);
      expect(probe.takeJumps(), isEmpty, reason: '$next');
    }
  });

  testWidgets("a bar's capsule takes the tint of the button that comes into it "
      'on the way, and lets go of it', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final done = ValueNotifier(false);
    addTearDown(done.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: ValueListenableBuilder(
          valueListenable: done,
          builder: (_, done, _) => GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              trailing: [
                if (done)
                  GlassBarItem.prominent(
                    label: const Text('Done'),
                    onPressed: () {},
                  )
                else
                  GlassBarItem(label: const Text('Select'), onPressed: () {}),
              ],
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    final probe = await _atRest(tester);
    for (final next in [true, false]) {
      done.value = next;
      await _frames(tester, probe, 60);
      expect(probe.takeJumps(), isEmpty, reason: '$next');
    }
  });

  testWidgets(
    'a page that takes its large title or gives it shows one title in '
    'every frame',
    (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final large = ValueNotifier(true);
      addTearDown(large.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: ValueListenableBuilder(
            valueListenable: large,
            builder: (_, large, _) => GlassPageScaffold(
              navigationBar: GlassNavigationBar(
                title: const Text('Inline'),
                largeTitle: large ? const Text('Large') : null,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );
      final probe = await _atRest(tester);
      List<String> titles() => [
        for (final draw in probe.drawn)
          if (draw.contains('opacity 1.00'))
            for (final title in ['Inline', 'Large'])
              if (draw.startsWith('"$title"')) title,
      ];
      expect(titles(), ['Large']);
      for (final next in [false, true]) {
        large.value = next;
        for (var i = 0; i < 4; i++) {
          await _frames(tester, probe, 1);
          expect(titles(), [
            if (next) 'Large' else 'Inline',
          ], reason: 'frame $i');
        }
      }
    },
  );

  for (final stacked in [false, true]) {
    testWidgets('the navigation bar comes in with a page pushed from a search '
        "${stacked ? 'under the title' : 'in the toolbar'}, and goes as it "
        'pops, at any time', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final navigator = GlobalKey<NavigatorState>();
      final search = GlassSearchController();
      addTearDown(search.dispose);
      GlassBarItem icon(String name) => GlassBarItem(
        key: ValueKey(name),
        icon: SizedBox.square(
          key: ValueKey('$name icon'),
          dimension: 20,
          child: const ColoredBox(color: Color(0xFF204060)),
        ),
        semanticLabel: name,
        onPressed: () {},
      );
      await tester.pumpWidget(
        GlassTestApp(
          navigatorKey: navigator,
          home: GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              largeTitle: const Text('Mail'),
              trailing: [icon('Add')],
              searchField: stacked
                  ? GlassSearchField(controller: search)
                  : null,
            ),
            toolbar: stacked
                ? null
                : GlassToolbar(items: [GlassBarSearchItem(controller: search)]),
            child: const SizedBox.expand(),
          ),
        ),
      );
      await tester.settleMotion();
      Rect bar() => tester.getRect(find.byKey(const ValueKey('Add icon')));
      double shown() => tester
          .widgetList<MotionTransition>(
            find.ancestor(
              of: find.byKey(const ValueKey('Add icon')),
              matching: find.byType(MotionTransition),
            ),
          )
          .fold(1, (shown, part) => shown * (part.opacity?.value ?? 1));
      final inPlace = bar();
      search.openView();
      final probe = await _atRest(tester)
        // A toolbar a pop brings back stands at once, as on iOS
        // (`BarTransition.toolbarPop`).
        ..cuts = (jump) =>
            jump.toString().contains(RegExp(r'at -?\d+\.\d, 8\d\d'));
      for (final frames in [60, 8]) {
        unawaited(
          navigator.currentState!.push(
            GlassPageRoute<void>(
              builder: (_) => GlassPageScaffold(
                navigationBar: GlassNavigationBar(
                  title: const Text('Letter'),
                  trailing: [icon('Add')],
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        );
        await _frames(tester, probe, frames);
        if (frames == 60) {
          expect(bar(), rectMoreOrLessEquals(inPlace, epsilon: 0.1));
          expect(shown(), 1);
        }
        navigator.currentState!.pop();
        await _frames(tester, probe, 60);
        expect(probe.takeJumps(), isEmpty, reason: '$frames');
        expect(shown(), 0);
      }
    });
  }

  for (final behavior in [
    GlassTabBarMinimizeBehavior.never,
    GlassTabBarMinimizeBehavior.onScrollDown,
  ]) {
    testWidgets('a tab bar (${behavior.name}) goes to the width its bottom '
        'accessory gives it as one comes or goes, at any time', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final accessory = ValueNotifier(true);
      addTearDown(accessory.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: ValueListenableBuilder(
            valueListenable: accessory,
            builder: (context, on, _) => GlassTabScaffold(
              minimizeBehavior: behavior,
              bottomAccessory: on
                  ? const SizedBox(height: 48, child: Text('Now playing'))
                  : null,
              tabs: [
                for (final name in ['One', 'Two', 'Six'])
                  GlassTab(
                    id: name,
                    icon: const SizedBox.square(dimension: 20),
                    label: Text(name),
                    builder: (_) =>
                        const GlassPageScaffold(child: SizedBox.expand()),
                  ),
              ],
            ),
          ),
        ),
      );
      await tester.settleMotion();
      double width() => tester
          .widgetList<GlassSurface>(find.byType(GlassSurface))
          .map((surface) => surface.frame?.value.rect?.width ?? 0)
          .reduce(math.max);
      expect(width(), 360);
      final probe = await _atRest(tester)
        // On a bar that does not minimize the accessory itself comes and goes
        // at once (`GlassTabBar.bottomAccessory`).
        ..cuts = (jump) =>
            behavior == GlassTabBarMinimizeBehavior.never &&
            jump.toString().contains(RegExp(r'at -?\d+\.\d, 7[0-6]\d'));
      for (final frames in [60, 8]) {
        accessory.value = false;
        await _frames(tester, probe, frames);
        accessory.value = true;
        await _frames(tester, probe, 60);
        expect(probe.takeJumps(), isEmpty, reason: '$frames');
      }
    });
  }

  testWidgets('the circle a tab bar minimized to on a phone lying down goes to '
      'the group its bottom accessory gives it', (tester) async {
    GlassTestWindows.iPhoneLandscape.apply(tester);
    final accessory = ValueNotifier(false);
    addTearDown(accessory.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: ValueListenableBuilder(
          valueListenable: accessory,
          builder: (context, on, _) => GlassTabScaffold(
            minimizeBehavior: GlassTabBarMinimizeBehavior.onScrollDown,
            bottomAccessory: on
                ? const SizedBox(height: 48, child: Text('Now playing'))
                : null,
            tabs: [
              for (final name in ['One', 'Two'])
                GlassTab(
                  id: name,
                  icon: const SizedBox.square(
                    dimension: 20,
                    child: ColoredBox(color: Color(0xFF102030)),
                  ),
                  label: Text(name),
                  builder: (_) => GlassPageScaffold(
                    child: GlassContentScroll(
                      child: ListView(
                        children: [
                          for (var i = 0; i < 40; i++)
                            SizedBox(height: 50, child: Text('row $i')),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    await tester.fling(
      find.byType(ListView).first,
      const Offset(0, -200),
      1000,
    );
    final probe = await _atRest(tester);
    double circle() => double.parse(
      probe.drawn
          .map(
            RegExp(r'^fill.*GlassIsland <.*\): ([\d.]+), .* 44\.0 x 44\.0')
                .firstMatch,
          )
          .nonNulls
          .first[1]!,
    );
    final alone = circle();
    for (final on in [true, false]) {
      accessory.value = on;
      await _frames(tester, probe, 60);
      expect(circle(), on ? greaterThan(alone + 20) : alone);
      expect(probe.takeJumps(), isEmpty);
    }
  });

  testWidgets('a tab bar that has minimized expands from its circle as the app '
      'has it minimize no longer', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final behavior = ValueNotifier(GlassTabBarMinimizeBehavior.onScrollDown);
    addTearDown(behavior.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: ValueListenableBuilder(
          valueListenable: behavior,
          builder: (context, behavior, _) => GlassTabScaffold(
            minimizeBehavior: behavior,
            tabs: [
              for (final name in ['One', 'Two', 'Six'])
                GlassTab(
                  id: name,
                  icon: const SizedBox.square(
                    dimension: 20,
                    child: ColoredBox(color: Color(0xFF102030)),
                  ),
                  label: Text(name),
                  builder: (_) => GlassPageScaffold(
                    child: GlassContentScroll(
                      child: ListView(
                        children: [
                          for (var i = 0; i < 40; i++)
                            SizedBox(height: 50, child: Text('row $i')),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    await tester.fling(
      find.byType(ListView).first,
      const Offset(0, -200),
      1000,
    );
    final probe = await _atRest(tester);
    double width() => double.parse(
      probe.drawn
          .map(RegExp(r'^fill.*GlassIsland <.*\): .*, ([\d.]+) x ').firstMatch)
          .nonNulls
          .last[1]!,
    );
    expect(width(), lessThan(60));
    behavior.value = GlassTabBarMinimizeBehavior.never;
    await _frames(tester, probe, 90);
    expect(width(), greaterThan(200));
    expect(probe.takeJumps(), isEmpty);
  });

  for (final (where, window, direction) in [
    ('a phone', GlassTestWindows.iPhone, TextDirection.ltr),
    ('a phone, right to left', GlassTestWindows.iPhone, TextDirection.rtl),
    (
      'a phone lying down',
      GlassTestWindows.iPhoneLandscape,
      TextDirection.ltr,
    ),
  ]) {
    testWidgets('the tabs of a bar on its way into its circle or out of it '
        'stay on its glass as one of them comes or goes, on $where', (
      tester,
    ) async {
      window.apply(tester);
      final names = ValueNotifier(['One', 'Two', 'Six']);
      final controller = GlassTabController();
      addTearDown(names.dispose);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          textDirection: direction,
          home: ValueListenableBuilder(
            valueListenable: names,
            builder: (context, names, _) => GlassTabScaffold(
              minimizeBehavior: GlassTabBarMinimizeBehavior.onScrollDown,
              tabs: [
                for (final name in names)
                  GlassTab(
                    id: name,
                    icon: const SizedBox.square(
                      dimension: 20,
                      child: ColoredBox(color: Color(0xFF102030)),
                    ),
                    label: Text(name),
                    builder: (_) => GlassPageScaffold(
                      child: GlassContentScroll(
                        child: ListView(
                          children: const [SizedBox(height: 2000)],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      final probe = await _atRest(tester);
      final finger = await tester.startGesture(
        tester.getCenter(find.byType(ListView).first),
      );
      for (var i = 0; i < 8; i++) {
        await finger.moveBy(const Offset(0, -14));
        await _frames(tester, probe, 1);
      }
      withSpring(
        Spring.snappy,
        () => names.value = ['One', 'Ten', 'Two', 'Six'],
      );
      await _frames(tester, probe, 60);
      await finger.up();
      await _frames(tester, probe, 60);
      expect(probe.takeJumps(), isEmpty, reason: 'into its circle');
      await tester.tapAt(tabBarBody(tester).center);
      await _frames(tester, probe, 5);
      withSpring(Spring.snappy, () => names.value = ['One', 'Two', 'Six']);
      await _frames(tester, probe, 60);
      expect(probe.takeJumps(), isEmpty, reason: 'out of it');
    });
  }

  for (final direction in TextDirection.values) {
    testWidgets('the tabs of a bar on its way out of its circle stay on its '
        'glass as an accessory widens it, ${direction.name}', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final song = ValueNotifier(false);
      addTearDown(song.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          textDirection: direction,
          home: ValueListenableBuilder(
            valueListenable: song,
            builder: (context, plays, _) => GlassTabScaffold(
              minimizeBehavior: GlassTabBarMinimizeBehavior.onScrollDown,
              bottomAccessory: plays
                  ? const SizedBox(
                      height: 48,
                      child: Center(child: Text('Song')),
                    )
                  : null,
              tabs: [
                for (final name in ['One', 'Two', 'Six'])
                  GlassTab(
                    id: name,
                    icon: const SizedBox.square(
                      dimension: 20,
                      child: ColoredBox(color: Color(0xFF102030)),
                    ),
                    label: Text(name),
                    builder: (_) => GlassPageScaffold(
                      child: GlassContentScroll(
                        child: ListView(
                          children: const [SizedBox(height: 2000)],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      await tester.settleMotion();
      await dragContentUp(tester, 200);
      expect(tabBarBody(tester).width, lessThan(60));
      final probe = await _atRest(tester);
      await tester.tapAt(tabBarBody(tester).center);
      await _frames(tester, probe, 12);
      song.value = true;
      await _frames(tester, probe, 60);
      expect(probe.takeJumps(), isEmpty);
      expect(tabBarBody(tester).width, 360);
    });
  }

  for (final direction in TextDirection.values) {
    testWidgets('a tab selected as the bar goes into its circle or out of it '
        'takes over from the other frame by frame, ${direction.name}', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      final controller = GlassTabController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          textDirection: direction,
          home: GlassTabScaffold(
            controller: controller,
            minimizeBehavior: GlassTabBarMinimizeBehavior.onScrollDown,
            tabs: [
              for (final name in ['One', 'Two', 'Six'])
                GlassTab(
                  id: name,
                  icon: const SizedBox.square(
                    dimension: 20,
                    child: ColoredBox(color: Color(0xFF000000)),
                  ),
                  selectedIcon: const SizedBox.square(
                    dimension: 20,
                    child: ColoredBox(color: Color(0xFFFF0000)),
                  ),
                  label: Text(name),
                  builder: (_) => GlassPageScaffold(
                    child: GlassContentScroll(
                      child: ListView(
                        children: const [SizedBox(height: 2000)],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
      final probe = await _atRest(tester);
      Future<void> look(String when) async {
        await _frames(tester, probe, 60);
        expect(probe.takeJumps(), isEmpty, reason: when);
      }

      for (final frames in [7, 8, 9, 10, 20, 34, 36, 38]) {
        await dragContentUp(tester, 200);
        expect(tabBarBody(tester).width, lessThan(60));
        await _frames(tester, probe, 3);
        probe.takeJumps();
        final from = controller.selectedTab;
        await tester.tapAt(tabBarBody(tester).center);
        await _frames(tester, probe, frames);
        final bar = tabBarBody(tester);
        final next = from == 'Two' ? 'Six' : 'Two';
        final along = (next == 'Two' ? 1.5 : 2.5) / 3;
        await tester.tapAt(
          Offset(
            direction == TextDirection.ltr
                ? bar.left + bar.width * along
                : bar.right - bar.width * along,
            bar.center.dy,
          ),
        );
        await look('$frames frames out of the circle');
        expect(controller.selectedTab, next);
        await tester.settleMotion();
      }

      for (final frames in [2, 6, 12]) {
        final finger = await tester.startGesture(
          tester.getCenter(find.byType(ListView).hitTestable()),
        );
        for (var i = 0; i < 6; i++) {
          await finger.moveBy(const Offset(0, -20));
          await _frames(tester, probe, 1);
        }
        await _frames(tester, probe, frames);
        controller.selectedTab = controller.selectedTab == 'Two'
            ? 'One'
            : 'Two';
        await look('$frames frames into the circle');
        await finger.up();
        await tester.settleMotion();
        await _frames(tester, probe, 3);
        probe.takeJumps();
      }
    });
  }

  testWidgets('a circle keeps the tab a prominent one was selected after, and '
      'lets it go in the bar it opens to', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final controller = GlassTabController(initialTab: 'Two');
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassTabScaffold(
          controller: controller,
          minimizeBehavior: GlassTabBarMinimizeBehavior.onScrollDown,
          tabs: [
            for (final name in ['One', 'Two', 'Add'])
              GlassTab(
                id: name,
                prominent: name == 'Add',
                icon: const SizedBox.square(
                  dimension: 20,
                  child: ColoredBox(color: Color(0xFF000000)),
                ),
                label: Text(name),
                builder: (_) => GlassPageScaffold(
                  child: GlassContentScroll(
                    child: ListView(children: const [SizedBox(height: 2000)]),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    await dragContentUp(tester, 200);
    final probe = await _atRest(tester);
    List<String> copies() => [
      for (final draw in probe.drawn)
        if (draw.contains('<(1, (Two, null))>')) draw,
    ];
    controller.selectedTab = 'Add';
    for (var i = 0; i < 40; i++) {
      await _frames(tester, probe, 1);
      expect(copies(), [contains('opacity 1.00')], reason: 'frame $i');
    }
    await tester.tapAt(
      tester.getCenter(
        find.descendant(
          of: find.byType(GlassTabBar),
          matching: find.byType(RawGlassButton),
        ),
      ),
    );
    await _frames(tester, probe, 60);
    expect(copies(), isEmpty);
    expect(tabBarBody(tester).width, greaterThan(100));
    expect(controller.selectedTab, 'Add');
    expect(probe.takeJumps(), isEmpty);
  });

  for (final direction in TextDirection.values) {
    testWidgets('the selected tab stays in sight as the bar goes into its '
        'circle or out of it under a finger, ${direction.name}', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      final screen = GlobalKey();
      await tester.pumpWidget(
        GlassTestApp(
          textDirection: direction,
          builder: (_, child) => RepaintBoundary(key: screen, child: child),
          home: GlassTabScaffold(
            minimizeBehavior: GlassTabBarMinimizeBehavior.onScrollDown,
            tabs: [
              for (final name in ['One', 'Two', 'Six'])
                GlassTab(
                  id: name,
                  icon: const SizedBox.square(
                    dimension: 20,
                    child: ColoredBox(color: Color(0xFF000000)),
                  ),
                  selectedIcon: const SizedBox.square(
                    dimension: 20,
                    child: ColoredBox(color: Color(0xFFFF0000)),
                  ),
                  label: Text(name),
                  builder: (_) => GlassPageScaffold(
                    child: GlassContentScroll(
                      child: ListView(
                        children: const [SizedBox(height: 2000)],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
      final probe = await _atRest(tester);
      Future<void> frame(String when) async {
        await _frames(tester, probe, 1);
        expect(
          probe.drawn.where(
            (draw) =>
                draw.contains('(One, null)') &&
                draw.endsWith('color 1.00 0.00 0.00'),
          ),
          [contains('opacity 1.00')],
          reason: when,
        );
      }

      final bar = tabBarBody(tester);
      final held = await tester.startGesture(
        direction == TextDirection.ltr
            ? bar.centerLeft + const Offset(50, 0)
            : bar.centerRight - const Offset(50, 0),
        pointer: 7,
      );
      for (var i = 0; i < 4; i++) {
        await frame('held');
      }
      final scrolls = await tester.startGesture(const Offset(201, 400));
      for (var i = 0; i < 40; i++) {
        if (i < 20) await scrolls.moveBy(const Offset(0, -14));
        await frame('into its circle, $i');
      }
      await scrolls.up();
      await held.up();
      await tester.settleMotion();
      if (tabBarBody(tester).width > 100) await dragContentUp(tester, 200);
      final circle = tabBarBody(tester);
      expect(circle.width, lessThan(60));

      final slides = await tester.startGesture(circle.center);
      await frame('on the circle');
      for (var i = 0; i < 30; i++) {
        if (i < 3) await slides.moveBy(const Offset(4, 0));
        await frame('out of it, $i');
      }
      final open = tabBarBody(tester);
      expect(open.width, greaterThan(200));
      final image = await imageNextTask(
        tester,
        tester.renderObject<RenderRepaintBoundary>(find.byKey(screen)).toImage,
      );
      addTearDown(image.dispose);
      final pixels = await readPixels(tester, image);
      final first = direction == TextDirection.ltr
          ? Rect.fromLTRB(open.left, open.top, open.left + 90, open.bottom)
          : Rect.fromLTRB(open.right - 90, open.top, open.right, open.bottom);
      expect(
        [
          for (var y = first.top.ceil(); y < first.bottom.floor(); y++)
            for (var x = first.left.ceil(); x < first.right.floor(); x++)
              if (pixels.rgbaAt(x, y) case (:final r, :final g, :final b, a: _)
                  when r < 100 && g < 100 && b < 100)
                (x, y),
        ],
        isEmpty,
        reason: 'nothing of its regular look shows under the lens',
      );
      for (var i = 0; i < 30; i++) {
        await frame('under the lens, $i');
      }
      await slides.up();
      for (var i = 0; i < 60; i++) {
        await frame('let go, $i');
      }
    });
  }

  testWidgets('both handles of a text that the app selects fade in', (
    tester,
  ) async {
    final text = TextEditingController(text: 'some words to choose');
    addTearDown(text.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassPageScaffold(
          child: Center(child: GlassTextField(controller: text)),
        ),
      ),
    );
    await tester.tap(find.byType(GlassTextField));
    final probe = await _atRest(tester);
    text.selection = const TextSelection(baseOffset: 0, extentOffset: 10);
    await _frames(tester, probe, 30);
    expect(
      probe.drawn.where((draw) => draw.contains('_RenderHandlesWithText')),
      hasLength(4),
      reason: 'a stem and a dot each',
    );
    expect(
      probe.takeJumps().where(
        (jump) => jump.widget.contains('_RenderHandlesWithText'),
      ),
      isEmpty,
    );
  });

  testWidgets('a tab that comes in beside the selected one fades in under the '
      'lens too', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final tabs = ValueNotifier(['a', 'b', 'c']);
    addTearDown(tabs.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: Align(
          alignment: Alignment.bottomCenter,
          child: ValueListenableBuilder(
            valueListenable: tabs,
            builder: (_, ids, _) => GlassTabBar(
              selectedIndex: 0,
              onDestinationSelected: (_) {},
              destinations: [
                for (final id in ids)
                  GlassTabDestination(
                    id: id,
                    icon: const SizedBox.square(dimension: 20),
                    label: Text('Tab $id'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    final probe = await _atRest(tester);
    withSpring(Spring.smooth, () => tabs.value = ['a', 'd', 'b', 'c']);
    await _frames(tester, probe, 60);
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets('a form that grows out of a pressed button keeps what the button '
      'says on its glass', (tester) async {
    const GlassTestWindow(
      'wide',
      size: Size(1194, 834),
      padding: EdgeInsets.only(top: 24, bottom: 20),
      devicePixelRatio: 2,
    ).apply(tester);
    final source = MotionSource();
    await tester.pumpWidget(
      GlassTestApp(
        home: Builder(
          builder: (context) => Align(
            alignment: const Alignment(0, 0.5),
            child: GlassZoomSource(
              source: source,
              child: GlassButton(
                onPressed: () => showGlassSheet<void>(
                  context: context,
                  sizing: GlassSheetSizing.form,
                  source: source,
                  builder: (_) => const Center(child: Text('Form')),
                ),
                child: const Text('New event'),
              ),
            ),
          ),
        ),
      ),
    );
    final probe = await _atRest(tester);
    final finger = await tester.startGesture(
      tester.getCenter(find.text('New event')),
    );
    await _frames(tester, probe, 5);
    await finger.up();
    await _frames(tester, probe, 30);
    expect(find.text('Form'), findsOneWidget);
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets('the footer of a sheet still zooming out of its source rides up '
      'with a keyboard that raises the sheet', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final keyboard = GlassTestKeyboard();
    final source = MotionSource();
    late BuildContext page;
    await tester.pumpWidget(
      GlassTestApp(
        keyboardReader: keyboard,
        home: Builder(
          builder: (context) {
            page = context;
            return Center(
              child: GlassZoomSource(
                source: source,
                child: const SizedBox.square(dimension: 60),
              ),
            );
          },
        ),
      ),
    );
    unawaited(
      showGlassSheet<void>(
        context: page,
        source: source,
        detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
        builder: (_) =>
            const Align(alignment: Alignment.bottomLeft, child: Text('Send')),
      ),
    );
    final probe = GlassContinuityProbe(tester);
    await _frames(tester, probe, 24);
    final heights = [
      for (var i = 1; i <= 16; i++) 300 * Curves.easeInOut.transform(i / 16),
    ];
    keyboard
      ..move([
        for (final height in heights)
          GlassKeyboardReading(height: height, moving: true),
        const GlassKeyboardReading(height: 300),
      ])
      ..announce(
        const GlassKeyboard(
          phase: GlassKeyboardPhase.showing,
          restHeight: 300,
          duration: glassKeyboardDuration,
        ),
      );
    for (final height in heights) {
      tester.setGlassKeyboardInset(height);
      await _frames(tester, probe, 1);
    }
    await _frames(tester, probe, 40);
    expect(
      probe.takeJumps().where((jump) => jump.widget.contains('Send')),
      isEmpty,
    );
  });

  for (final (what, show)
      in <(String, void Function(BuildContext, MotionSource))>[
        (
          'sheet',
          (context, source) => unawaited(
            showGlassSheet<void>(
              context: context,
              source: source,
              detents: const [GlassSheetDetent.medium],
              builder: (_) => const Text('shown'),
            ),
          ),
        ),
        (
          'page',
          (context, source) => unawaited(
            Navigator.of(context).push(
              GlassPageRoute<void>(
                source: source,
                // Under a page with no ground the whole page below goes in one
                // frame as it is in, and the look of the source with it.
                builder: (_) => const ColoredBox(
                  color: Color(0xFFFFFFFF),
                  child: Text('shown'),
                ),
              ),
            ),
          ),
        ),
      ]) {
    testWidgets(
      'a glass button pressed as a $what zooms out of it or back into '
      'it keeps its glass as large as the press has it',
      (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        final source = MotionSource();
        await tester.pumpWidget(
          GlassTestApp(
            home: Center(
              child: GlassZoomSource(
                source: source,
                child: Builder(
                  builder: (context) => GlassButton(
                    onPressed: () => show(context, source),
                    child: const Text('Anchor'),
                  ),
                ),
              ),
            ),
          ),
        );
        final probe = await _atRest(tester);
        final button = tester.getCenter(find.text('Anchor'));
        final opens = await tester.startGesture(button);
        await _frames(tester, probe, 12);
        await opens.up();
        await _frames(tester, probe, 90);
        expect(probe.takeJumps(), isEmpty);

        Navigator.of(tester.element(find.text('shown'))).pop();
        await _frames(tester, probe, what == 'page' ? 14 : 30);
        expect(source.isHidden, isTrue);
        final holds = await tester.startGesture(button);
        await _frames(tester, probe, 60);
        expect(source.isHidden, isFalse);
        expect(probe.takeJumps(), isEmpty);
        await holds.cancel();
        await tester.settleMotion();
      },
    );
  }

  for (final (what, show)
      in <(String, void Function(BuildContext, MotionSource))>[
        (
          'an alert',
          (context, _) => unawaited(
            showGlassAlert(
              context: context,
              title: const Text('shown'),
              actions: const [GlassAlertAction(value: 0, child: Text('OK'))],
            ),
          ),
        ),
        (
          'a popover',
          (context, source) => unawaited(
            showGlassPopover<void>(
              context: context,
              anchor: GlassAnchor.source(source),
              adaptation: GlassPopoverAdaptation.none,
              builder: (_) => const SizedBox(
                width: 200,
                height: 160,
                child: Center(child: Text('shown')),
              ),
            ),
          ),
        ),
      ]) {
    testWidgets('$what goes on as it set out as Reduce Motion is turned on or '
        'off on its way in and out', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final reduced = ValueNotifier(false);
      addTearDown(reduced.dispose);
      final source = MotionSource();
      late BuildContext page;
      await tester.pumpWidget(
        ValueListenableBuilder(
          valueListenable: reduced,
          builder: (_, reduced, _) => GlassTestApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
              child: child!,
            ),
            home: Center(
              child: GlassZoomSource(
                source: source,
                child: Builder(
                  builder: (context) {
                    page = context;
                    return const SizedBox(width: 90, height: 44);
                  },
                ),
              ),
            ),
          ),
        ),
      );
      final probe = await _atRest(tester);
      for (var way = 0; way < 2; way++) {
        show(page, source);
        await _frames(tester, probe, 5);
        reduced.value = !reduced.value;
        await _frames(tester, probe, 90);
        Navigator.of(tester.element(find.text('shown'))).pop();
        await _frames(tester, probe, 5);
        reduced.value = !reduced.value;
        await _frames(tester, probe, 60);
        reduced.value = true;
        await _frames(tester, probe, 3);
      }
      expect(probe.takeJumps(), isEmpty);
    });
  }

  testWidgets('a full screen goes back into a source that the window turned '
      'under it has moved', (tester) async {
    pinDeviceTime(tester);
    GlassTestWindows.iPhone.apply(tester);
    final source = MotionSource();
    late BuildContext page;
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: GlassZoomSource(
            source: source,
            child: Builder(
              builder: (context) {
                page = context;
                return const SizedBox(width: 120, height: 30);
              },
            ),
          ),
        ),
      ),
    );
    unawaited(
      showGlassFullScreen<void>(
        context: page,
        source: source,
        builder: (_) => const ColoredBox(
          color: Color(0xFFFFFFFF),
          child: Center(child: Text('shown')),
        ),
      ),
    );
    await tester.settleMotion();
    GlassTestWindows.iPhoneLandscape.apply(tester);
    final probe = await _atRest(tester);
    Navigator.of(tester.element(find.text('shown'))).pop();
    await _frames(tester, probe, 60);
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets('a sheet comes in past a finger that rests on the page', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    late BuildContext page;
    await tester.pumpWidget(
      GlassTestApp(
        home: Builder(
          builder: (context) {
            page = context;
            return const SizedBox.expand();
          },
        ),
      ),
    );
    final probe = await _atRest(tester);
    unawaited(
      showGlassSheet<void>(
        context: page,
        detents: const [GlassSheetDetent.medium],
        builder: (_) => const Center(child: Text('sheet')),
      ),
    );
    await _frames(tester, probe, 1);
    final finger = await tester.startGesture(const Offset(300, 830));
    for (var i = 0; i < 6; i++) {
      await finger.moveBy(Offset.zero);
      await _frames(tester, probe, 1);
    }
    // Not lifted: that is a tap beside the sheet, which dismisses it.
    await finger.cancel();
    await _frames(tester, probe, 60);
    expect(probe.takeJumps(), isEmpty);
    expect(find.text('sheet'), findsOneWidget);
  });

  testWidgets("a bar's capsule that goes back into the one it came out of "
      'shrinks from the swell it still has', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final done = ValueNotifier(false);
    addTearDown(done.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: ValueListenableBuilder(
          valueListenable: done,
          builder: (_, done, _) => GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: const Text('Notes'),
              trailing: [
                if (done)
                  GlassBarItem.prominent(
                    key: const ValueKey('Done'),
                    label: const Text('Done'),
                    onPressed: () {},
                  )
                else
                  GlassBarItem(
                    key: const ValueKey('Add'),
                    icon: const SizedBox.square(dimension: 20),
                    semanticLabel: 'Add',
                    onPressed: () {},
                  ),
                GlassBarItem(
                  key: const ValueKey('More'),
                  icon: const SizedBox.square(dimension: 20),
                  semanticLabel: 'More',
                  onPressed: () {},
                ),
              ],
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    final probe = await _atRest(tester);
    for (final frames in [4, 8, 10, 14]) {
      done.value = true;
      await _frames(tester, probe, frames);
      done.value = false;
      await _frames(tester, probe, 90);
      expect(probe.takeJumps(), isEmpty, reason: '$frames');
    }
  });

  // Each: the islands and the union of each at rest, then those of a change,
  // the frames until the next, and the one that leaves in it.
  const two = {'a': 'one', 'b': 'one', 'c': 'two', 'd': 'two'};
  const none = <String, String?>{'a': null, 'b': null, 'c': null, 'd': null};
  for (final (what, before, change, frames, gone) in [
    ('left its union', two, none, 8, 'a'),
    (
      'left its union with another island gone',
      two,
      <String, String?>{'b': null, 'c': null, 'd': null},
      8,
      'b',
    ),
    (
      'joined a union',
      none,
      <String, String?>{'b': 'one', 'c': null, 'd': null},
      3,
      'b',
    ),
    (
      'came into a union for another island',
      <String, String?>{'b': 'one', 'c': null, 'd': null},
      <String, String?>{'a': 'one', 'b': 'one', 'c': null},
      16,
      'a',
    ),
  ]) {
    testWidgets('an island a MotionLayout lets go right after it $what leaves '
        'from where it was drawn, and comes back from there', (tester) async {
      final row = ValueNotifier<Map<String, String?>>(before);
      addTearDown(row.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: Center(
            child: GlassContainer(
              spacing: 16,
              child: ValueListenableBuilder(
                valueListenable: row,
                builder: (context, row, _) => MotionLayout(
                  layoutBuilder: (_, children) =>
                      Row(mainAxisSize: MainAxisSize.min, children: children),
                  children: [
                    for (final MapEntry(key: id, value: union) in row.entries)
                      Padding(
                        key: ValueKey(id),
                        padding: const EdgeInsets.all(4),
                        child: GlassIsland(
                          id: id,
                          union: union,
                          child: SizedBox(
                            width: 60,
                            height: 48,
                            child: Center(child: Text(id)),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final probe = await _atRest(tester);
      withGlassContainerAnimation(() => row.value = change);
      await _frames(tester, probe, frames);
      withGlassContainerAnimation(() => row.value = {...change}..remove(gone));
      await _frames(tester, probe, 5);
      withGlassContainerAnimation(() => row.value = change);
      await _frames(tester, probe, 5);
      withGlassContainerAnimation(() => row.value = {...change}..remove(gone));
      await _frames(tester, probe, 40);
      expect(probe.takeJumps(), isEmpty);
    });
  }

  for (final (what, before, after) in [
    (
      'a union of its own',
      {'a': 'one', 'b': 'one'},
      {'b': 'two'},
    ),
    (
      'the union beside it',
      {'a': 'one', 'b': 'one', 'c': 'two'},
      {'b': 'two', 'c': 'two'},
    ),
  ]) {
    testWidgets('a union whose one island leaves as the other goes into $what '
        'leaves no second body under it', (tester) async {
      final row = ValueNotifier<Map<String, String>>(before);
      addTearDown(row.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: Center(
            child: GlassContainer(
              spacing: 16,
              child: ValueListenableBuilder(
                valueListenable: row,
                builder: (_, row, _) => MotionLayout(
                  layoutBuilder: (_, children) =>
                      Row(mainAxisSize: MainAxisSize.min, children: children),
                  children: [
                    for (final MapEntry(key: id, value: union) in row.entries)
                      GlassIsland(
                        key: ValueKey(id),
                        id: id,
                        union: union,
                        child: const SizedBox(width: 60, height: 48),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final probe = await _atRest(tester);
      withGlassContainerAnimation(() => row.value = after);
      for (var frame = 0; frame < 60; frame++) {
        await _frames(tester, probe, 1);
        final drawn = GlassContainer.debugDrawn(
          tester.element(find.byKey(const ValueKey('b'))),
        );
        expect(
          drawn.unions.where((body) => body.opacity > 0),
          hasLength(1),
          reason: '$frame',
        );
      }
      expect(probe.takeJumps(), isEmpty);
    });
  }

  for (final kept in [false, true]) {
    for (final beside in [false, true]) {
      testWidgets('an island that goes as a tap on it still lifts it, '
          '${beside ? 'into the one beside it' : 'alone'}, leaves from how it '
          'is lifted${kept ? ', kept by its layout' : ''}', (tester) async {
        final shown = ValueNotifier(true);
        addTearDown(shown.dispose);
        await tester.pumpWidget(
          GlassTestApp(
            home: Center(
              child: GlassContainer(
                spacing: 16,
                child: ValueListenableBuilder(
                  valueListenable: shown,
                  builder: (_, shown, _) {
                    final islands = [
                      for (final id in [if (beside) 'a', if (shown) 'b'])
                        Padding(
                          key: ValueKey(id),
                          padding: const EdgeInsets.all(4),
                          child: GlassIsland(
                            id: id,
                            interactive: true,
                            child: const SizedBox(
                              width: 60,
                              height: 48,
                              child: Center(child: Text('ab')),
                            ),
                          ),
                        ),
                    ];
                    return kept
                        ? MotionLayout(
                            layoutBuilder: (_, children) => Row(
                              mainAxisSize: MainAxisSize.min,
                              children: children,
                            ),
                            children: islands,
                          )
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: islands,
                          );
                  },
                ),
              ),
            ),
          ),
        );
        final probe = await _atRest(tester);
        final finger = await tester.startGesture(
          tester.getCenter(find.text('ab').last),
        );
        await _frames(tester, probe, 14);
        await finger.up();
        // The box the island's glass is drawn over.
        Rect glass() {
          final draw = probe.drawn.lastWhere(
            (draw) =>
                draw.startsWith('fill (RenderFlatGlass') &&
                draw.contains(RegExp('opacity (1|0.[5-9])')),
          );
          final [left, top, width, height] = [
            for (final number in RegExp(
              r'-?[\d.]+',
            ).allMatches(draw.split('): ').last).take(4))
              double.parse(number[0]!),
          ];
          return Rect.fromLTWH(left, top, width, height);
        }

        await _frames(tester, probe, 3);
        final before = glass();
        await _frames(tester, probe, 1);
        final last = glass();
        shown.value = false;
        await _frames(tester, probe, 1);
        final now = glass();
        expect(last.width, greaterThan(64));
        expect(
          (now.width - last.width).abs(),
          lessThan(0.5 + 1.5 * (last.width - before.width).abs()),
        );
        await _frames(tester, probe, 60);
        expect(probe.takeJumps(), isEmpty);
      });
    }
  }

  testWidgets('an island that comes into a union whose last one went elsewhere '
      'as its layout keeps it comes in as into a new one', (tester) async {
    // Each a key, an id and the union.
    final row = ValueNotifier(const [('first', 'a', 'one')]);
    addTearDown(row.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: GlassContainer(
            child: ValueListenableBuilder(
              valueListenable: row,
              builder: (_, row, _) => MotionLayout(
                layoutBuilder: (_, children) => Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 40,
                  children: children,
                ),
                children: [
                  for (final (key, id, union) in row)
                    GlassIsland(
                      key: ValueKey(key),
                      id: id,
                      union: union,
                      child: const SizedBox(width: 60, height: 48),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final probe = await _atRest(tester);
    withGlassContainerAnimation(
      () => row.value = const [('second', 'a', 'two')],
    );
    await _frames(tester, probe, 6);
    // Held here is what comes next, not how an id goes to another union.
    probe.takeJumps();
    withGlassContainerAnimation(
      () => row.value = const [('second', 'a', 'two'), ('third', 'b', 'one')],
    );
    await _frames(tester, probe, 60);
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets('an island a union is left to keeps the swell of its body', (
    tester,
  ) async {
    final row = ValueNotifier<Map<String, String?>>({'a': 'one', 'b': null});
    addTearDown(row.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: GlassContainer(
            spacing: 16,
            child: ValueListenableBuilder(
              valueListenable: row,
              builder: (_, row, _) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final MapEntry(key: id, value: union) in row.entries)
                    Padding(
                      key: ValueKey(id),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: GlassIsland(
                        id: id,
                        union: union,
                        child: const SizedBox(width: 60, height: 48),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final probe = await _atRest(tester);
    row.value = {'a': 'one'};
    await _frames(tester, probe, 14);
    row.value = {'a': null};
    await _frames(tester, probe, 60);
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets('a tab left in the middle of a push shows the end of it in its '
      'first frame', (tester) async {
    final tabs = GlassTabController();
    addTearDown(tabs.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassTabScaffold(
          controller: tabs,
          tabs: [
            for (final id in ['A', 'B'])
              GlassTab(
                id: id,
                icon: const SizedBox.square(dimension: 20),
                label: Text(id),
                builder: (_) =>
                    GlassPageScaffold(child: Center(child: Text('page $id'))),
              ),
          ],
        ),
      ),
    );
    final probe = await _atRest(tester);
    tabs.push(
      'A',
      const GlassPage(
        title: 'Deep',
        child: GlassPageScaffold(child: Center(child: Text('deep'))),
      ),
    );
    await _frames(tester, probe, 8);
    expect(tester.getCenter(find.text('deep')).dx, greaterThan(500));
    tabs.selectedTab = 'B';
    await _frames(tester, probe, 60);
    tabs.selectedTab = 'A';
    await tester.pump(glassPumpStep);
    expect(tester.getCenter(find.text('deep')).dx, 400);
  });

  // Each the unions of a row's islands, the first at rest and every other the
  // frames given after the one before.
  const alone = <String, String?>{'a': null, 'b': null, 'c': null};
  const pair = <String, String?>{'a': 'u', 'b': 'u', 'c': null};
  const all = <String, String?>{'a': 'u', 'b': 'u', 'c': 'u'};
  for (final (what, steps) in [
    ('splits off its union', [(0, all), (0, pair)]),
    (
      'that led its union splits off',
      [
        (0, all),
        (0, {'a': null, 'b': 'u', 'c': 'u'}),
      ],
    ),
    ('joins a union', [(0, pair), (0, all)]),
    ('joins its union again as it splits off', [(0, all), (0, pair), (5, all)]),
    ('splits off again as it joins a union', [(0, pair), (0, all), (5, pair)]),
    ('is left by its union', [(0, pair), (0, alone)]),
    (
      'is left by its union as another of it has gone',
      [
        (0, pair),
        (0, {'a': 'u', 'c': null}),
        (10, {'a': null, 'c': null}),
      ],
    ),
    (
      'forms a union as it swells for one that comes in',
      [
        (0, {'a': null, 'b': null}),
        (0, alone),
        (12, pair),
      ],
    ),
    (
      'leaves as it swells for one that left',
      [
        (0, alone),
        (0, {'a': null, 'c': null}),
        (12, {'c': null}),
      ],
    ),
  ]) {
    testWidgets('an island that $what keeps its content where it was drawn and '
        'its glass as large', (tester) async {
      final unions = ValueNotifier(steps.first.$2);
      addTearDown(unions.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: Center(
            child: GlassContainer(
              spacing: 16,
              child: ValueListenableBuilder(
                valueListenable: unions,
                builder: (context, unions, _) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final MapEntry(key: id, value: union)
                        in unions.entries)
                      Padding(
                        key: ValueKey(id),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: GlassIsland(
                          id: id,
                          union: union,
                          child: SizedBox(
                            width: 60,
                            height: 48,
                            child: Center(child: Text(id)),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final probe = await _atRest(tester);
      for (final (frames, next) in steps.skip(1)) {
        await _frames(tester, probe, frames);
        unions.value = next;
      }
      await _frames(tester, probe, 90);
      expect(probe.takeJumps(), isEmpty);
    });
  }

  testWidgets(
    'islands that join a union as their container grows upward keep '
    'their content where it was drawn, and part from the glass of the union '
    'as it shrinks',
    (tester) async {
      final row = ValueNotifier((ids: ['a', 'b'], union: null as String?));
      addTearDown(row.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: Align(
            alignment: Alignment.bottomRight,
            child: GlassContainer(
              spacing: 16,
              child: ValueListenableBuilder(
                valueListenable: row,
                builder: (context, row, _) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final id in row.ids)
                      Padding(
                        key: ValueKey(id),
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: GlassIsland(
                          id: id,
                          union: id == 'new' ? null : row.union,
                          child: SizedBox(
                            width: 60,
                            height: 48,
                            child: Center(child: Text(id)),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final probe = await _atRest(tester);
      for (final next in [
        (ids: ['new', 'a', 'b'], union: 'u'),
        (ids: ['a', 'b'], union: null),
      ]) {
        row.value = next;
        await _frames(tester, probe, 90);
        expect(probe.takeJumps(), isEmpty, reason: '$next');
      }
    },
  );

  testWidgets(
    'a union its owner carries in the change that ends it parts in '
    'the middle between its members',
    (tester) async {
      final controller = GlassContainerController();
      const key = ValueKey('container');
      final page = ValueNotifier((left: 0.0, union: 'u' as String?));
      addTearDown(page.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: Align(
            alignment: Alignment.topLeft,
            child: ValueListenableBuilder(
              valueListenable: page,
              builder: (context, page, _) => GlassContainer(
                key: key,
                spacing: 16,
                controller: controller,
                child: SizedBox(
                  width: 300,
                  child: Row(
                    spacing: 8,
                    children: [
                      SizedBox(width: page.left),
                      for (final id in ['a', 'b'])
                        GlassIsland(
                          key: ValueKey(id),
                          id: id,
                          union: page.union,
                          child: const SizedBox(width: 60, height: 48),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      controller.carry(const Offset(40, 0));
      page.value = (left: 40, union: null);
      await tester.pump(glassPumpStep);
      final container = tester.probeGlassContainer(find.byKey(key));
      Rect? drawn(String id) =>
          container.island(find.byKey(ValueKey(id)))?.rect;
      expect(drawn('a')?.right, 48 + 64);
      expect(drawn('b')?.left, 48 + 64);
    },
  );

  for (final union in [null, 'u']) {
    testWidgets(
      'an island ${union == null ? '' : 'of a union '}its layout keeps '
      'built leaves from where it was drawn as the layout shrinks around it, '
      'and comes back from where it is',
      (tester) async {
        final ids = ValueNotifier(['a', 'b', 'c']);
        addTearDown(ids.dispose);
        await tester.pumpWidget(
          GlassTestApp(
            home: Center(
              child: GlassContainer(
                spacing: 16,
                child: ValueListenableBuilder(
                  valueListenable: ids,
                  builder: (context, ids, _) => MotionLayout(
                    layoutBuilder: (_, children) =>
                        Row(mainAxisSize: MainAxisSize.min, children: children),
                    children: [
                      for (final id in ids)
                        Padding(
                          key: ValueKey(id),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: GlassIsland(
                            id: id,
                            union: union,
                            child: SizedBox(
                              width: 60,
                              height: 48,
                              child: Center(child: Text(id)),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        final probe = await _atRest(tester);
        for (final (next, frames) in [
          (['a', 'c'], 8),
          (['c'], 60),
          (['a', 'b', 'c'], 60),
          (['b', 'c'], 8),
          (['a', 'b', 'c'], 60),
        ]) {
          withGlassContainerAnimation(() => ids.value = next);
          await _frames(tester, probe, frames);
          expect(probe.takeJumps(), isEmpty, reason: '$next');
        }
      },
    );
  }

  testWidgets('islands of a list join a union in the change that takes another '
      'out of the list', (tester) async {
    final row = ValueNotifier((ids: ['a', 'b', 'c'], union: null as String?));
    addTearDown(row.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            height: 60,
            child: GlassContainer(
              spacing: 16,
              child: ValueListenableBuilder(
                valueListenable: row,
                builder: (context, row, _) => ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final id in row.ids)
                      Padding(
                        key: ValueKey(id),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: GlassIsland(
                          id: id,
                          union: row.union,
                          child: SizedBox(width: 60, child: Text(id)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final probe = await _atRest(tester);
    row.value = (ids: ['b', 'c'], union: 'u');
    await _frames(tester, probe, 60);
    expect(tester.takeException(), isNull);
    expect(
      tester
          .probeGlassContainer(
            find
                .ancestor(
                  of: find.byType(ListView),
                  matching: find.byType(GlassContainer),
                )
                .first,
          )
          .unions,
      hasLength(1),
    );
  });

  testWidgets('under Prefer Cross-Fade a button both pages have stays where it '
      'stands, and one the pushed page has elsewhere fades out and in, also on '
      'a pop in the middle of the push', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    GlassBarItem item(String name) =>
        GlassBarItem(key: ValueKey(name), label: Text(name), onPressed: () {});
    Widget page(List<GlassBarEntry> trailing, List<GlassBarEntry> tools) =>
        GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Title'),
            trailing: trailing,
          ),
          toolbar: GlassToolbar(items: tools),
          child: const SizedBox.expand(),
        );
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        builder: (context, child) =>
            MotionTraitsOverride(reduceMotion: true, child: child!),
        home: page(
          [item('S')],
          [
            item('G'),
            item('M'),
            const GlassBarSpacer.flexible(),
            item('A'),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    for (final frames in [60, 14]) {
      final probe = await _atRest(tester);
      unawaited(
        navigator.currentState!.push(
          GlassPageRoute<void>(
            builder: (_) => page(
              [item('S')],
              [item('M'), const GlassBarSpacer.flexible(), item('A')],
            ),
          ),
        ),
      );
      for (var i = 0; i < frames; i++) {
        await _frames(tester, probe, 1);
        for (final name in ['S', 'A']) {
          expect(
            probe.drawn.where((draw) => draw.startsWith('"$name"')),
            everyElement(contains('opacity 1.00')),
            reason: '$name in frame $i',
          );
        }
      }
      navigator.currentState!.pop();
      await _frames(tester, probe, 60);
      expect(probe.takeJumps(), isEmpty);
    }
  });

  testWidgets('a page popped in its cross-fade as Reduce Motion goes off fades '
      'on with its bar', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final reduced = ValueNotifier(true);
    addTearDown(reduced.dispose);
    Widget page(String title) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(title: Text(title)),
      child: Center(child: Text('$title page')),
    );
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        builder: (context, child) => ValueListenableBuilder(
          valueListenable: reduced,
          builder: (context, reduced, child) =>
              MotionTraitsOverride(reduceMotion: reduced, child: child!),
          child: child,
        ),
        home: page('Home'),
      ),
    );
    for (final frames in [4, 14, 24]) {
      reduced.value = true;
      final probe = await _atRest(tester);
      unawaited(
        navigator.currentState!.push(
          GlassPageRoute<void>(builder: (_) => page('Photo')),
        ),
      );
      await _frames(tester, probe, frames);
      reduced.value = false;
      await _frames(tester, probe, 1);
      navigator.currentState!.pop();
      await _frames(tester, probe, 80);
      expect(probe.takeJumps(), isEmpty, reason: 'after $frames frames');
      expect(find.text('Photo page'), findsNothing);
    }
  });

  testWidgets('under Reduce Motion a page that another fades out over takes no '
      'swipe until it has gone', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: const GlassPageScaffold(child: Center(child: Text('first'))),
      ),
    );
    for (final name in ['second', 'third']) {
      unawaited(
        navigator.currentState!.push(
          GlassPageRoute<void>(
            builder: (_) => GlassPageScaffold(child: Center(child: Text(name))),
          ),
        ),
      );
      await tester.settleMotion();
    }
    final probe = await _atRest(tester);
    Future<void> swipe() async {
      final finger = await tester.startGesture(const Offset(4, 400));
      for (var i = 0; i < 8; i++) {
        await finger.moveBy(const Offset(40, 0));
        await _frames(tester, probe, 1);
      }
      await finger.up();
      await _frames(tester, probe, 90);
    }

    navigator.currentState!.pop();
    await _frames(tester, probe, 8);
    await swipe();
    expect(find.text('second'), findsOneWidget);
    expect(probe.takeJumps(), isEmpty);
    // Once it has gone the page takes the finger.
    await swipe();
    expect(find.text('second'), findsNothing);
  });

  for (final held in [false, true]) {
    testWidgets('under Reduce Motion a page that a finger '
        '${held ? 'has on its way out' : 'let go of'} slides on from there as '
        'the app pops it', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        GlassTestApp(
          navigatorKey: navigator,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: const GlassPageScaffold(child: Center(child: Text('first'))),
        ),
      );
      unawaited(
        navigator.currentState!.push(
          GlassPageRoute<void>(
            builder: (_) =>
                const GlassPageScaffold(child: Center(child: Text('second'))),
          ),
        ),
      );
      await tester.settleMotion();
      final probe = await _atRest(tester);
      final finger = await tester.startGesture(const Offset(4, 400));
      for (var i = 0; i < 12; i++) {
        await finger.moveBy(const Offset(10, 0));
        await _frames(tester, probe, 1);
      }
      // Held still first, so that it goes back.
      for (var i = 0; i < 12; i++) {
        await finger.moveBy(Offset.zero);
        await _frames(tester, probe, 1);
      }
      if (!held) await finger.up();
      await _frames(tester, probe, 2);
      navigator.currentState!.pop();
      await _frames(tester, probe, 3);
      if (held) await finger.up();
      await _frames(tester, probe, 90);
      expect(find.text('second'), findsNothing);
      expect(probe.takeJumps(), isEmpty);
    });
  }

  testWidgets("a bar's buttons go on from how they show as another change "
      'comes in the middle of a cross-fade, another look too', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final state = ValueNotifier((reduced: true, swapped: false, bold: false));
    addTearDown(state.dispose);
    GlassBarItem item(String name) =>
        GlassBarItem(key: ValueKey(name), label: Text(name), onPressed: () {});
    Widget page(List<String> Function({required bool swapped}) trailing) =>
        ValueListenableBuilder(
          valueListenable: state,
          builder: (context, state, _) => GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: const Text('T'),
              trailing: [
                for (final name in trailing(swapped: state.swapped)) item(name),
              ],
            ),
            child: const SizedBox.expand(),
          ),
        );
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        builder: (context, child) => ValueListenableBuilder(
          valueListenable: state,
          builder: (context, state, _) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(disableAnimations: state.reduced, boldText: state.bold),
            child: child!,
          ),
        ),
        home: page(({required swapped}) => ['A', if (swapped) 'C' else 'B']),
      ),
    );
    final probe = GlassContinuityProbe(tester)
      // Glass that comes out of its neighbour under Reduce Motion is opaque
      // under it (`GlassIslandAppearance.reduced`).
      ..cuts = (jump) => jump.widget.startsWith('fill');
    for (final (before, change) in [
      // While 'B' still leaves for 'C'.
      (5, null),
      (0, (reduced: true, swapped: true, bold: false)),
      (0, (reduced: true, swapped: false, bold: true)),
      (0, (reduced: false, swapped: false, bold: false)),
    ]) {
      for (final frames in [10, 20]) {
        state.value = (reduced: true, swapped: false, bold: false);
        await tester.settleMotion();
        await _frames(tester, probe, 3);
        probe.takeJumps();
        if (before > 0) {
          state.value = (reduced: true, swapped: true, bold: false);
          await _frames(tester, probe, before);
        }
        unawaited(
          navigator.currentState!.push(
            GlassPageRoute<void>(
              builder: (_) =>
                  page(({required swapped}) => [if (swapped) 'D', 'A']),
            ),
          ),
        );
        await _frames(tester, probe, frames);
        if (change != null) state.value = change;
        await _frames(tester, probe, 60);
        expect(probe.takeJumps(), isEmpty, reason: '$change after $frames');
        navigator.currentState!.pop();
        await _frames(tester, probe, 60);
      }
    }
  });

  testWidgets("a bar's glass goes on as another button joins the bar while its "
      'search closes', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final search = GlassSearchController();
    addTearDown(search.dispose);
    final joined = ValueNotifier(false);
    addTearDown(joined.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: ValueListenableBuilder(
          valueListenable: joined,
          builder: (context, joined, _) => GlassPageScaffold(
            toolbar: GlassToolbar(
              items: [
                GlassBarItem(label: const Text('A'), onPressed: () {}),
                if (joined)
                  GlassBarItem(label: const Text('New'), onPressed: () {}),
                const GlassBarSpacer(),
                GlassBarSearchItem(controller: search),
                GlassBarItem(label: const Text('C'), onPressed: () {}),
              ],
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    final probe = GlassContinuityProbe(tester);
    for (final frames in [1, 3, 5, 8, 12]) {
      joined.value = false;
      search.openView();
      await tester.settleMotion();
      search.closeView();
      await _frames(tester, probe, frames);
      probe.takeJumps();
      joined.value = true;
      await _frames(tester, probe, 40);
      expect(probe.takeJumps(), isEmpty, reason: 'after $frames frames');
    }
  });

  for (final reduced in [false, true]) {
    testWidgets("the navigation bar's items and title go from where they stand "
        "as the toolbar's search opens again while they fade back in"
        "${reduced ? ', under Reduce Motion' : ''}", (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final search = GlassSearchController();
      addTearDown(search.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
            child: child!,
          ),
          home: GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: const Text('Mail'),
              subtitle: const Text('Unread'),
              trailing: [
                GlassBarItem(label: const Text('Edit'), onPressed: () {}),
              ],
            ),
            toolbar: GlassToolbar(
              items: [GlassBarSearchItem(controller: search)],
            ),
            child: const SizedBox.expand(),
          ),
        ),
      );
      final probe = await _atRest(tester);
      for (final open in [3, 8, 60]) {
        for (final closed in [1, 4, 6, 8, 11, 16]) {
          search.openView();
          await _frames(tester, probe, open);
          search.closeView();
          await _frames(tester, probe, closed);
          // The cancel stands the bar back at its place at once.
          probe.takeJumps();
          search.openView();
          await _frames(tester, probe, 60);
          expect(
            probe.takeJumps(),
            isEmpty,
            reason: 'open for $open frames, closed for $closed',
          );
          search.closeView();
          await tester.settleMotion();
        }
      }
    });
  }

  for (final (reduced, frames) in const [(false, 6), (true, 6), (true, 18)]) {
    testWidgets('the page below stays on its way as another page comes over it '
        '$frames frames into a pop${reduced ? ', cross-fading' : ''}', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        GlassTestApp(
          navigatorKey: navigator,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
            child: child!,
          ),
          home: const GlassPageScaffold(child: Center(child: Text('below'))),
        ),
      );
      Future<void> push() => navigator.currentState!.push(
        GlassPageRoute<void>(
          builder: (_) => const GlassPageScaffold(child: SizedBox.expand()),
        ),
      );
      unawaited(push());
      final probe = await _atRest(tester);
      double left() {
        final box = tester.renderObject<RenderBox>(find.text('below'));
        return box.localToGlobal(Offset.zero).dx;
      }

      navigator.currentState!.pop();
      await _frames(tester, probe, frames);
      final stood = left();
      unawaited(push());
      await _frames(tester, probe, 1);
      // 44 points further, before: back in place in one frame.
      expect((left() - stood).abs(), lessThan(12));
      await _frames(tester, probe, 60);
      expect(probe.takeJumps(), isEmpty);
    });
  }

  testWidgets("a page list's page left by the one still coming in over it goes "
      'on with the back button on its way', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final pages = ValueNotifier(const <String>[]);
    addTearDown(pages.dispose);
    GlassPage<void> page(String name) => GlassPage(
      key: ValueKey(name),
      child: GlassPageScaffold(
        navigationBar: GlassNavigationBar(title: Text(name)),
        child: const SizedBox.expand(),
      ),
    );
    await tester.pumpWidget(
      GlassTestApp(
        home: ValueListenableBuilder(
          valueListenable: pages,
          builder: (_, names, _) => Navigator(
            pages: [page('home'), for (final name in names) page(name)],
            onDidRemovePage: (_) {},
          ),
        ),
      ),
    );
    final probe = await _atRest(tester);
    pages.value = ['b', 'c'];
    await _frames(tester, probe, 12);
    pages.value = ['b'];
    await _frames(tester, probe, 60);
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets('the page below stays under one its page list takes another for '
      'while that one comes in', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final over = ValueNotifier<String?>(null);
    addTearDown(over.dispose);
    GlassPage<void> page(String name) => GlassPage(
      key: ValueKey(name),
      child: GlassPageScaffold(child: Center(child: Text(name))),
    );
    await tester.pumpWidget(
      GlassTestApp(
        home: ValueListenableBuilder(
          valueListenable: over,
          builder: (_, over, _) => Navigator(
            pages: [page('home'), if (over != null) page(over)],
            onDidRemovePage: (_) {},
          ),
        ),
      ),
    );
    double left() => tester
        .renderObject<RenderBox>(find.text('home'))
        .localToGlobal(Offset.zero)
        .dx;
    final probe = await _atRest(tester);
    over.value = 'a';
    await _frames(tester, probe, 18);
    final stood = left();
    over.value = 'b';
    await _frames(tester, probe, 1);
    // Back in place at once, 118 points further, before.
    expect((left() - stood).abs(), lessThan(12));
    await _frames(tester, probe, 60);
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets("a bar's title over a subtitle that is cut goes to its new "
      'middle as the buttons take the room', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final extra = ValueNotifier(false);
    addTearDown(extra.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: ValueListenableBuilder(
          valueListenable: extra,
          builder: (context, extra, _) => GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: const Text('Chat'),
              subtitle: const Text('A subtitle as wide'),
              trailing: [
                for (final name in ['One', if (extra) 'More'])
                  GlassBarItem(
                    key: ValueKey(name),
                    label: Text(name),
                    onPressed: () {},
                  ),
              ],
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    final probe = await _atRest(tester);
    for (final shows in [true, false]) {
      extra.value = shows;
      await _frames(tester, probe, 60);
      expect(
        probe.takeJumps().where((jump) => jump.widget.startsWith('"Chat"')),
        isEmpty,
      );
    }
  });

  for (final bars in [true, false]) {
    testWidgets(
      'over a page that is not a glass page, '
      '${bars ? 'over one with bars' : 'the first of its navigator'}, the bars '
      'of a page come and go as they do over one without bars',
      (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        final navigator = GlobalKey<NavigatorState>();
        Widget page(String name, {required bool barred}) => GlassPageScaffold(
          navigationBar: barred
              ? GlassNavigationBar(
                  title: Text(name),
                  trailing: [
                    GlassBarItem(
                      key: const ValueKey('Edit'),
                      label: const Text('Edit'),
                      onPressed: () {},
                    ),
                  ],
                )
              : null,
          toolbar: barred
              ? GlassToolbar(
                  items: [
                    GlassBarItem(
                      key: const ValueKey('Reply'),
                      label: const Text('Reply'),
                      onPressed: () {},
                    ),
                  ],
                )
              : null,
          child: Center(child: Text('body of $name')),
        );
        await tester.pumpWidget(
          GlassTestApp(
            navigatorKey: navigator,
            home: page('Home', barred: bars),
          ),
        );
        unawaited(
          navigator.currentState!.push(
            PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => const ColoredBox(
                color: Color(0xFFDDEEFF),
                child: Center(child: Text('plain')),
              ),
            ),
          ),
        );
        final probe = await _atRest(tester);
        unawaited(
          navigator.currentState!.push(
            GlassPageRoute<void>(builder: (_) => page('Letter', barred: true)),
          ),
        );
        await _frames(tester, probe, 3);
        // The navigation bar rides with its page, and the toolbar comes in
        // place.
        final body = tester.getCenter(find.text('body of Letter')).dx;
        expect(
          tester.getTopRight(find.text('Edit').last).dx - body,
          greaterThan(100),
        );
        await _frames(tester, probe, 60);
        navigator.currentState!.pop();
        await _frames(tester, probe, 60);
        expect(probe.takeJumps(), isEmpty);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  }

  testWidgets(
    'an island that comes back comes in, in whichever frame its leave '
    'ends',
    (tester) async {
      final row = ValueNotifier(const ['a', 'd']);
      addTearDown(row.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: Center(
            child: GlassContainer(
              spacing: 16,
              child: ValueListenableBuilder(
                valueListenable: row,
                builder: (_, row, _) => MotionLayout(
                  layoutBuilder: (_, children) =>
                      Row(mainAxisSize: MainAxisSize.min, children: children),
                  children: [
                    for (final id in row)
                      Padding(
                        key: ValueKey(id),
                        padding: const EdgeInsets.all(4),
                        child: GlassIsland(
                          id: id,
                          child: SizedBox(
                            width: 60,
                            height: 48,
                            child: Center(child: Text(id)),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final probe = await _atRest(tester);
      for (var frames = 42; frames < 54; frames++) {
        withGlassContainerAnimation(() => row.value = const ['d']);
        await _frames(tester, probe, frames);
        withGlassContainerAnimation(() => row.value = const ['a', 'd']);
        await _frames(tester, probe, 90);
        expect(probe.takeJumps(), isEmpty, reason: 'back after $frames frames');
      }
    },
  );

  testWidgets('the dim under a sheet that turns to a lower detent on its way '
      'in goes on from where it is', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final sheet = GlassSheetController();
    addTearDown(sheet.dispose);
    final home = GlobalKey();
    await tester.pumpWidget(GlassTestApp(home: SizedBox.expand(key: home)));
    const low = GlassSheetDetent.height(72);
    const half = GlassSheetDetent.height(330);
    for (final frames in [8, 12, 18]) {
      unawaited(
        showGlassSheet<void>(
          context: home.currentContext!,
          controller: sheet,
          detents: const [low, half, GlassSheetDetent.large],
          initialDetent: GlassSheetDetent.large,
          largestUndimmedDetent: half,
          builder: (_) => const Center(child: Text('body')),
        ),
      );
      final probe = GlassContinuityProbe(tester);
      await _frames(tester, probe, frames);
      sheet.animateTo(low);
      await _frames(tester, probe, 90);
      expect(probe.takeJumps(), isEmpty, reason: 'after $frames frames');
      Navigator.of(home.currentContext!).pop();
      await tester.settleMotion();
    }
  });

  testWidgets('the dim under a sheet goes on from where it is as the '
      'keyboard that had it large goes down', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final sheet = GlassSheetController();
    addTearDown(sheet.dispose);
    final home = GlobalKey();
    await tester.pumpWidget(GlassTestApp(home: SizedBox.expand(key: home)));
    const low = GlassSheetDetent.height(72);
    const half = GlassSheetDetent.height(330);
    for (final frames in [8, 12, 18]) {
      unawaited(
        showGlassSheet<void>(
          context: home.currentContext!,
          controller: sheet,
          detents: const [low, half, GlassSheetDetent.large],
          largestUndimmedDetent: half,
          builder: (_) => const Center(child: Text('body')),
        ),
      );
      final probe = GlassContinuityProbe(tester);
      tester.setGlassKeyboardInset(300);
      await _frames(tester, probe, frames);
      tester.setGlassKeyboardInset(0);
      await _frames(tester, probe, 90);
      expect(probe.takeJumps(), isEmpty, reason: 'after $frames frames');
      Navigator.of(home.currentContext!).pop();
      await tester.settleMotion();
    }
  });

  testWidgets('a large sheet keeps its top below that of a window that is '
      'resized, at once or as a hand drags its edge', (tester) async {
    final sheet = GlassSheetController();
    addTearDown(sheet.dispose);
    void resize(double height) => GlassTestWindow(
      'w',
      size: Size(402, height),
      padding: const EdgeInsets.only(top: 24, bottom: 20),
    ).apply(tester);
    resize(874);
    final page = GlobalKey();
    await tester.pumpWidget(
      GlassTestApp(
        home: SizedBox.expand(key: page),
      ),
    );
    unawaited(
      showGlassSheet<void>(
        context: page.currentContext!,
        controller: sheet,
        builder: (_) => const SizedBox.expand(),
      ),
    );
    await tester.settleMotion();
    final top = sheet.rect.value!.top;
    expect(top, 24);
    for (final heights in [
      [for (var i = 1; i <= 30; i++) 874 - 9.0 * i],
      [874.0, 604.0, 874.0],
    ]) {
      for (final height in heights) {
        resize(height);
        for (var i = 0; i < 2; i++) {
          await tester.pump(glassPumpStep);
          expect(sheet.rect.value!.top, moreOrLessEquals(top, epsilon: 0.5));
          expect(
            sheet.rect.value!.bottom,
            moreOrLessEquals(height, epsilon: 0.5),
          );
        }
      }
    }
  });

  testWidgets('a sheet at a capsule goes on to its large detent as a keyboard '
      'comes up', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final home = GlobalKey();
    await tester.pumpWidget(GlassTestApp(home: SizedBox.expand(key: home)));
    unawaited(
      showGlassSheet<void>(
        context: home.currentContext!,
        detents: const [
          GlassSheetDetent.height(72),
          GlassSheetDetent.height(330),
          GlassSheetDetent.large,
        ],
        builder: (_) =>
            const Align(alignment: Alignment.topLeft, child: Text('body')),
      ),
    );
    final probe = await _atRest(tester);
    for (var i = 1; i <= 16; i++) {
      tester.setGlassKeyboardInset(300 * Curves.easeInOut.transform(i / 16));
      await _frames(tester, probe, 1);
    }
    await _frames(tester, probe, 90);
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets('the sidebar button comes in with its glass as the primary '
      'column hides', (tester) async {
    GlassTestWindows.iPadPro11.apply(tester);
    final split = GlassSplitViewController();
    addTearDown(split.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassSplitView(
          controller: split,
          primary: const GlassPageScaffold(
            navigationBar: GlassNavigationBar(title: Text('Mail')),
            child: SizedBox.expand(),
          ),
          secondary: GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: const Text('Inbox'),
              trailing: [
                GlassBarItem(label: const Text('Edit'), onPressed: () {}),
              ],
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    final probe = await _atRest(tester);
    split.hide(GlassSplitViewColumn.primary);
    await _frames(tester, probe, 90);
    expect(probe.takeJumps(), isEmpty);
    split.show(GlassSplitViewColumn.primary);
    await _frames(tester, probe, 90);
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets('the rows under an open submenu fade as the menu closes', (
    tester,
  ) async {
    final menu = GlassMenuController();
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: GlassMenuAnchor(
            controller: menu,
            menuChildren: [
              for (final name in ['Cut', 'Copy', 'Paste'])
                GlassMenuItem(title: name, onPressed: () {}),
              GlassSubmenu(
                title: 'Share',
                children: [GlassMenuItem(title: 'Mail', onPressed: () {})],
              ),
            ],
            builder: (_, menu, _) =>
                GlassButton(onPressed: menu.open, child: const Text('Menu')),
          ),
        ),
      ),
    );
    menu.open();
    await tester.settleMotion();
    await tester.tap(find.text('Share'));
    final probe = await _atRest(tester);
    await tester.tap(find.text('Mail'));
    await _frames(tester, probe, 90);
    expect(menu.isOpen, isFalse);
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets('under Reduce Motion the glass of an island that joins a union '
      'stands until the body of the union is there', (tester) async {
    Widget row({required bool united}) => GlassTestApp(
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Center(
          child: GlassContainer(
            spacing: 16,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final id in const ['a', 'b'])
                  Padding(
                    padding: const EdgeInsets.all(4),
                    child: GlassIsland(
                      id: id,
                      union: united || id == 'a' ? 'one' : null,
                      child: SizedBox(
                        width: 60,
                        height: 48,
                        child: Center(child: Text(id)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(row(united: false));
    final probe = await _atRest(tester);
    await tester.pumpWidget(row(united: true));
    await _frames(tester, probe, 90);
    expect(probe.takeJumps(), isEmpty);
    // And no longer: the union draws alone at rest.
    final drawn = GlassContainer.debugDrawn(tester.element(find.text('a')));
    expect(drawn.leaving.map((body) => body.opacity), everyElement(0));
  });

  testWidgets('under Reduce Motion the glass of an island that joins a union '
      'fades as the body of the union comes over it', (tester) async {
    Widget row({required bool united}) => GlassTestApp(
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Center(
          child: GlassContainer(
            spacing: 16,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                for (final id in const ['a', 'b'])
                  GlassIsland(
                    id: id,
                    union: united ? 'one' : null,
                    child: SizedBox(
                      width: 60,
                      height: 48,
                      child: Center(child: Text(id)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(row(united: false));
    final probe = await _atRest(tester);
    await tester.pumpWidget(row(united: true));
    final covered = <double>[];
    for (var i = 0; i < 60; i++) {
      await _frames(tester, probe, 1);
      final drawn = GlassContainer.debugDrawn(tester.element(find.text('a')));
      final body = drawn.unions.single.rect!;
      for (final standing in drawn.leaving) {
        final part = body.intersect(standing.rect!).width / 60;
        if (part < 0.8 && covered.isEmpty) {
          expect(standing.opacity, 1);
        } else {
          covered.add(standing.opacity);
        }
      }
    }
    // A second body over it for a few frames at most, though it goes on to
    // where that comes to rest for longer.
    expect(covered.length, greaterThan(8));
    expect(covered.skip(8), everyElement(lessThan(0.1)));
    expect(probe.takeJumps(), isEmpty);
  });

  for (final frames in const [6, 10, 14, 17, 20, 24]) {
    testWidgets('under Reduce Motion an island that leaves its union $frames '
        'frames after it joined keeps the glass it stood in', (tester) async {
      final united = ValueNotifier(false);
      addTearDown(united.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Center(
              child: GlassContainer(
                spacing: 16,
                child: ValueListenableBuilder(
                  valueListenable: united,
                  builder: (_, united, _) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final (id, width) in const [('a', 60.0), ('b', 110)])
                        Padding(
                          key: ValueKey(id),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: GlassIsland(
                            id: id,
                            union: united ? 'one' : null,
                            child: SizedBox(
                              width: width.toDouble(),
                              height: 48,
                              child: Center(child: Text(id)),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final probe = await _atRest(tester);
      united.value = true;
      await _frames(tester, probe, frames);
      united.value = false;
      await _frames(tester, probe, 90);
      expect(probe.takeJumps(), isEmpty);
    });
  }

  for (final frames in const [1, 2, 4, 8]) {
    testWidgets('under Reduce Motion islands still sliding to their places go '
        'on from the glass each has where their union ends $frames frames '
        'after it formed', (tester) async {
      final row = ValueNotifier((ids: const ['a', 'b', 'c'], united: false));
      addTearDown(row.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: Center(
              child: GlassContainer(
                spacing: 16,
                child: ValueListenableBuilder(
                  valueListenable: row,
                  builder: (_, row, _) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final id in row.ids)
                        Padding(
                          key: ValueKey(id),
                          padding: const EdgeInsets.all(4),
                          child: GlassIsland(
                            id: id,
                            union: row.united && id != 'b' ? 'one' : null,
                            child: SizedBox(
                              width: id == 'b' ? 100 : 60,
                              height: 48,
                              child: Center(child: Text(id)),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final probe = await _atRest(tester);
      const ids = ['c', 'a', 'b'];
      row.value = (ids: ids, united: false);
      await _frames(tester, probe, 3);
      row.value = (ids: ids, united: true);
      await _frames(tester, probe, frames);
      row.value = (ids: ids, united: false);
      await _frames(tester, probe, 90);
      expect(probe.takeJumps(), isEmpty);
    });
  }

  testWidgets('under Reduce Motion the glass of an island that joins a union '
      'goes along as its row closes up before the body is there', (
    tester,
  ) async {
    final row = ValueNotifier((ids: const ['a', 'b', 'c'], united: false));
    addTearDown(row.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Center(
            child: GlassContainer(
              spacing: 16,
              child: ValueListenableBuilder(
                valueListenable: row,
                builder: (_, row, _) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final id in row.ids)
                      Padding(
                        key: ValueKey(id),
                        padding: const EdgeInsets.all(4),
                        child: GlassIsland(
                          id: id,
                          union: row.united || id == 'b' ? 'one' : null,
                          child: SizedBox(
                            width: 60,
                            height: 48,
                            child: Center(child: Text(id)),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final probe = await _atRest(tester);
    withGlassContainerAnimation(
      () => row.value = (ids: const ['b', 'c'], united: true),
    );
    await _frames(tester, probe, 90);
    expect(probe.takeJumps(), isEmpty);
    row.value = (ids: const ['a', 'b', 'c'], united: false);
    await _frames(tester, probe, 90);
    probe.takeJumps();
    withGlassContainerAnimation(
      () => row.value = (ids: const ['a', 'b', 'c'], united: true),
    );
    await _frames(tester, probe, 5);
    withGlassContainerAnimation(
      () => row.value = (ids: const ['b', 'c'], united: true),
    );
    await _frames(tester, probe, 90);
    expect(probe.takeJumps(), isEmpty);
  });

  for (final gone in const [
    {0, 1, 2},
    {1, 2},
  ]) {
    testWidgets('${gone.length} rows deleted from the end of a list come back '
        'out from where they went under', (tester) async {
      final rows = ValueNotifier(const [0, 1, 2]);
      addTearDown(rows.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: ListView(
            padding: const EdgeInsets.only(top: 200),
            children: [
              ValueListenableBuilder(
                valueListenable: rows,
                builder: (_, rows, _) => GlassListSection(
                  ids: rows,
                  children: [
                    for (final i in rows)
                      GlassListRow(key: ValueKey(i), title: Text('row $i')),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
      final probe = await _atRest(tester);
      for (final frames in const [4, 8, 12]) {
        withSpring(
          Spring.smooth,
          () => rows.value = [
            for (var i = 0; i < 3; i++)
              if (!gone.contains(i)) i,
          ],
        );
        await _frames(tester, probe, frames);
        withSpring(Spring.smooth, () => rows.value = const [0, 1, 2]);
        await _frames(tester, probe, 60);
        expect(probe.takeJumps(), isEmpty, reason: '$frames frames');
        // And on, as another change sends them further down on the way.
        withSpring(Spring.smooth, () => rows.value = const [0]);
        await _frames(tester, probe, frames);
        withSpring(Spring.smooth, () => rows.value = const [0, 1, 2]);
        await _frames(tester, probe, 4);
        withSpring(Spring.smooth, () => rows.value = const [0, 5, 6, 7, 1, 2]);
        await _frames(tester, probe, 60);
        expect(
          probe.takeJumps().where((jump) => jump.value == 'reveal'),
          isEmpty,
          reason: 'further down after $frames frames',
        );
        withoutAnimation(() => rows.value = const [0, 1, 2]);
        await tester.settleMotion();
        probe
          ..sample(cut: true)
          ..takeJumps();
      }
    });
  }

  testWidgets('the last row, deleted as it comes up over another deleted one, '
      'goes on from where it shows', (tester) async {
    final rows = ValueNotifier(const [0, 1, 2, 3]);
    addTearDown(rows.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: ListView(
          padding: const EdgeInsets.only(top: 200),
          children: [
            ValueListenableBuilder(
              valueListenable: rows,
              builder: (_, rows, _) => GlassListSection(
                ids: rows,
                children: [
                  for (final i in rows) GlassListRow(title: Text('row $i')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    final probe = GlassContinuityProbe(tester);
    await probe.pump(3);
    withSpring(Spring.smooth, () => rows.value = const [0, 2, 3]);
    await probe.pump(1);
    withSpring(Spring.smooth, () => rows.value = const [0, 2]);
    await probe.pump(60);
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets(
    'a taller row on its way out ends with its list as another change '
    'leaves a lower one last over it',
    (tester) async {
      final rows = ValueNotifier(const [0, 1, 2, 3, 4]);
      addTearDown(rows.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: ListView(
            padding: const EdgeInsets.only(top: 200),
            children: [
              ValueListenableBuilder(
                valueListenable: rows,
                builder: (_, rows, _) => GlassListSection(
                  ids: rows,
                  children: [
                    for (final i in rows)
                      GlassListRow(
                        key: ValueKey(i),
                        title: Text('row $i'),
                        subtitle: i == 2 ? const Text('and more') : null,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
      await tester.settleMotion();
      withSpring(Spring.smooth, () => rows.value = const [0, 1, 3, 4]);
      await tester.pumpMotionFrames(5);
      withSpring(Spring.smooth, () => rows.value = const [0, 1, 3]);
      await tester.pumpMotionFrames(20);
      double endOf(int row) => tester.getRect(find.byKey(ValueKey(row))).bottom;
      expect(endOf(2), lessThan(endOf(3) + 0.5));
      await tester.settleMotion();
      expect(find.byKey(const ValueKey(2)), findsNothing);
    },
  );

  for (final next in const [0, 3, 4]) {
    testWidgets('a deleted row stays under the row that comes over it as row '
        '$next goes too', (tester) async {
      final gone = ValueNotifier(const <int>{});
      addTearDown(gone.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: ListView(
            children: [
              ValueListenableBuilder(
                valueListenable: gone,
                builder: (_, gone, _) {
                  final rows = [
                    for (var i = 0; i < 5; i++)
                      if (!gone.contains(i)) i,
                  ];
                  return GlassListSection(
                    ids: rows,
                    children: [
                      for (final i in rows)
                        GlassListRow(key: ValueKey(i), title: Text('row $i')),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      );
      final probe = await _atRest(tester);
      // Row 4 is on its way over row 3, or row 3 over row 2, as another goes.
      final first = next == 3 ? 2 : 3;
      withSpring(Spring.smooth, () => gone.value = {first});
      await _frames(tester, probe, 8);
      withSpring(Spring.smooth, () => gone.value = {first, next});
      await _frames(tester, probe, 60);
      expect(probe.takeJumps(), isEmpty);
      expect(find.text('row $first'), findsNothing);
    });
  }

  for (final (what, unions) in const [
    ('its one island', ['one', 'two']),
    ('its islands', ['one', 'one']),
  ]) {
    testWidgets('a union that ends far from where its islands have gone leaves '
        'its glass to $what', (tester) async {
      final row = ValueNotifier((right: false, united: true));
      addTearDown(row.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: Center(
            child: GlassContainer(
              spacing: 16,
              child: ValueListenableBuilder(
                valueListenable: row,
                builder: (_, row, _) => Align(
                  alignment: row.right
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final (i, id) in const ['a', 'b'].indexed)
                        Padding(
                          key: ValueKey(id),
                          padding: const EdgeInsets.all(4),
                          child: GlassIsland(
                            id: id,
                            union: row.united ? unions[i] : null,
                            child: SizedBox(
                              width: 60,
                              height: 48,
                              child: Center(child: Text(id)),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final probe = await _atRest(tester);
      withGlassContainerAnimation(
        () => row.value = (right: true, united: true),
      );
      await _frames(tester, probe, 8);
      withGlassContainerAnimation(
        () => row.value = (right: true, united: false),
      );
      await _frames(tester, probe, 90);
      expect(probe.takeJumps(), isEmpty);
    });
  }

  testWidgets('islands on their way in go on from the glass of a union that '
      'ends', (tester) async {
    final row = ValueNotifier((ids: ['c'], united: false));
    addTearDown(row.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: GlassContainer(
            spacing: 16,
            child: ValueListenableBuilder(
              valueListenable: row,
              builder: (_, row, _) => Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  for (final id in row.ids)
                    GlassIsland(
                      key: ValueKey(id),
                      id: id,
                      union: row.united && id != 'c' ? 'both' : null,
                      child: SizedBox(
                        width: 60,
                        height: 48,
                        child: Center(child: Text(id)),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final probe = await _atRest(tester);
    for (final (ids, united, frames) in const [
      (['a', 'c'], false, 14),
      (['a', 'b', 'c'], false, 3),
      (['a', 'b', 'c'], true, 6),
      (['a', 'b', 'c'], false, 90),
    ]) {
      row.value = (ids: ids, united: united);
      await _frames(tester, probe, frames);
    }
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets('the content of a member that leaves its union goes on from '
      'where it is drawn', (tester) async {
    final column = ValueNotifier((ids: const ['a', 'c', 'd'], wide: false));
    addTearDown(column.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: GlassContainer(
            spacing: 16,
            child: ValueListenableBuilder(
              valueListenable: column,
              builder: (_, column, _) => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final id in column.ids)
                    Padding(
                      key: ValueKey(id),
                      padding: const EdgeInsets.all(4),
                      child: GlassIsland(
                        id: id,
                        union: 'one',
                        child: SizedBox(
                          width: id == 'c' && column.wide ? 160 : 60,
                          height: 48,
                          child: Center(child: Text(id)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final probe = await _atRest(tester);
    void change(List<String> ids, {required bool wide}) =>
        withGlassContainerAnimation(
          () => column.value = (ids: ids, wide: wide),
        );
    for (final frames in [2, 8, 14]) {
      change(const ['a', 'c', 'd'], wide: true);
      await _frames(tester, probe, frames);
      change(const ['c', 'd'], wide: true);
      await _frames(tester, probe, 90);
      expect(probe.takeJumps(), isEmpty, reason: 'moving for $frames frames');
      change(const ['a', 'c', 'd'], wide: false);
      await _frames(tester, probe, frames + 6);
      change(const ['c', 'd'], wide: false);
      await _frames(tester, probe, 90);
      expect(
        probe.takeJumps(),
        isEmpty,
        reason: 'coming in for ${frames + 6} frames',
      );
      change(const ['a', 'c', 'd'], wide: false);
      await _frames(tester, probe, 90);
      probe.takeJumps();
    }
  });

  for (final (frames, what) in const [
    (7, 'swollen for a member that came parts from as it is drawn'),
    (48, 'whose last member is all but there parts with its content in place'),
  ]) {
    testWidgets('a union $what', (tester) async {
      final row = ValueNotifier((ids: 'ac', united: true));
      addTearDown(row.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: Center(
            child: GlassContainer(
              spacing: 16,
              child: ValueListenableBuilder(
                valueListenable: row,
                builder: (_, row, _) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final id in row.ids.split(''))
                      Padding(
                        key: ValueKey(id),
                        padding: const EdgeInsets.all(4),
                        child: GlassIsland(
                          id: id,
                          union: row.united ? 'one' : null,
                          child: SizedBox(
                            width: 60,
                            height: 48,
                            child: Center(child: Text(id)),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final probe = await _atRest(tester);
      withGlassContainerAnimation(() => row.value = (ids: 'acd', united: true));
      await _frames(tester, probe, frames);
      withGlassContainerAnimation(
        () => row.value = (ids: 'bacd', united: false),
      );
      await _frames(tester, probe, 90);
      expect(probe.takeJumps(), isEmpty);
    });
  }

  for (final (frames, covers) in const [
    (4, false),
    (12, false),
    (26, false),
    (4, true),
    (12, true),
    (26, true),
  ]) {
    testWidgets('a ${covers ? 'full screen' : 'page'} opened again $frames '
        'frames into its zoom back goes on from there', (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      final photo = MotionSource();
      await tester.pumpWidget(
        GlassTestApp(
          navigatorKey: navigator,
          home: Center(
            child: GlassZoomSource(
              source: photo,
              child: const SizedBox.square(
                dimension: 128,
                child: ColoredBox(color: Color(0xFF204060)),
              ),
            ),
          ),
        ),
      );
      Widget page(BuildContext _) => const ColoredBox(color: Color(0xFFFFFFFF));
      void open() => unawaited(
        covers
            ? showGlassFullScreen<void>(
                context: navigator.currentContext!,
                source: photo,
                builder: page,
              )
            : navigator.currentState!.push(
                GlassPageRoute<void>(source: photo, builder: page),
              ),
      );
      final probe = await _atRest(tester);
      open();
      await _frames(tester, probe, 60);
      navigator.currentState!.pop();
      await _frames(tester, probe, frames);
      open();
      await _frames(tester, probe, 60);
      expect(probe.takeJumps(), isEmpty);
    });
  }

  for (final (what, open) in [
    (
      'page',
      (BuildContext context, MotionSource source) => Navigator.push(
        context,
        GlassPageRoute<void>(
          source: source,
          builder: (_) => const ColoredBox(color: Color(0xFFFFFFFF)),
        ),
      ),
    ),
    (
      'sheet',
      (BuildContext context, MotionSource source) => showGlassSheet<void>(
        context: context,
        source: source,
        builder: (_) => const SizedBox.expand(),
      ),
    ),
  ]) {
    testWidgets('a $what on its way back into a photo stays on it as the app '
        'scrolls the photo away', (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final photo = MotionSource();
      await tester.pumpWidget(
        GlassTestApp(
          navigatorKey: navigator,
          home: ListView(
            controller: scroll,
            padding: const EdgeInsets.symmetric(vertical: 400),
            children: [
              Center(
                child: GlassZoomSource(
                  source: photo,
                  child: const SizedBox.square(
                    dimension: 128,
                    child: Center(child: Text('photo')),
                  ),
                ),
              ),
              const SizedBox(height: 1000),
            ],
          ),
        ),
      );
      unawaited(open(navigator.currentContext!, photo));
      await tester.settleMotion();
      navigator.currentState!.pop();
      final probe = GlassContinuityProbe(tester);
      await _frames(tester, probe, 18);
      unawaited(
        scroll.animateTo(
          240,
          duration: const Duration(milliseconds: 400),
          curve: Curves.linear,
        ),
      );
      await _frames(tester, probe, 2);
      var frames = 0;
      for (; find.text('photo').evaluate().length == 2; frames++) {
        final photos = find.text('photo');
        expect(
          tester.getCenter(photos.at(1)).dy,
          moreOrLessEquals(tester.getCenter(photos.at(0)).dy, epsilon: 3),
          reason: 'frame $frames',
        );
        await tester.pump(glassPumpStep);
      }
      expect(frames, greaterThan(3));
      await tester.settleMotion();
    });
  }

  for (final frames in const [6, 24]) {
    testWidgets('a page opened again grows out of its photo where that is now, '
        'its last way back cut short by a TickerMode $frames frames in', (
      tester,
    ) async {
      final navigator = GlobalKey<NavigatorState>();
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final runs = ValueNotifier(true);
      addTearDown(runs.dispose);
      final photo = MotionSource();
      await tester.pumpWidget(
        GlassTestApp(
          navigatorKey: navigator,
          builder: (context, child) => ValueListenableBuilder(
            valueListenable: runs,
            child: child,
            builder: (context, runs, child) =>
                TickerMode(enabled: runs, child: child!),
          ),
          home: ListView(
            controller: scroll,
            padding: const EdgeInsets.symmetric(vertical: 400),
            children: [
              Center(
                child: GlassZoomSource(
                  source: photo,
                  child: const SizedBox.square(
                    dimension: 128,
                    child: ColoredBox(
                      color: Color(0xFF204060),
                      child: Center(child: Text('photo')),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 1000),
            ],
          ),
        ),
      );
      void open() => unawaited(
        navigator.currentState!.push(
          GlassPageRoute<void>(
            source: photo,
            builder: (_) => const ColoredBox(color: Color(0xFFFFFFFF)),
          ),
        ),
      );
      open();
      await tester.settleMotion();
      navigator.currentState!.pop();
      for (var i = 0; i < frames; i++) {
        await tester.pump(glassPumpStep);
      }
      // As a tab that is left and come back to.
      runs.value = false;
      await tester.pump(glassPumpStep);
      runs.value = true;
      await tester.pumpMotionFrames(4);
      scroll.jumpTo(200);
      final probe = GlassContinuityProbe(tester);
      await _frames(tester, probe, 3);
      open();
      await _frames(tester, probe, 60);
      expect(probe.takeJumps(), isEmpty);
    });
  }

  testWidgets('a page a finger dismisses while it still fades in under Reduce '
      'Motion fades into its photo', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final navigator = GlobalKey<NavigatorState>();
    final photo = MotionSource();
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        home: Center(
          child: GlassZoomSource(
            source: photo,
            child: const SizedBox.square(
              dimension: 128,
              child: Center(child: Text('photo')),
            ),
          ),
        ),
      ),
    );
    final probe = await _atRest(tester);
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          source: photo,
          builder: (_) => const ColoredBox(color: Color(0xFFFFFFFF)),
        ),
      ),
    );
    await _frames(tester, probe, 4);
    final finger = await tester.startGesture(const Offset(200, 300));
    for (var i = 0; i < 4; i++) {
      await finger.moveBy(
        const Offset(0, 40),
        timeStamp: Duration(
          milliseconds: 16 * i,
        ),
      );
      await _frames(tester, probe, 1);
    }
    await finger.up(timeStamp: const Duration(milliseconds: 64));
    await _frames(tester, probe, 60);
    expect(
      probe.takeJumps().where((jump) => jump.value == 'appears'),
      isEmpty,
    );
  });

  testWidgets('a page whose photo the app has scrolled out of its grid fades '
      'out on its way back', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final photo = MotionSource();
    await tester.pumpWidget(
      GlassTestApp(
        navigatorKey: navigator,
        home: ListView.builder(
          controller: scroll,
          itemExtent: 128,
          itemCount: 60,
          itemBuilder: (_, i) => i != 2
              ? const SizedBox()
              : GlassZoomSource(
                  source: photo,
                  child: const ColoredBox(
                    color: Color(0xFF204060),
                    child: Center(child: Text('photo')),
                  ),
                ),
        ),
      ),
    );
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          source: photo,
          builder: (_) => const ColoredBox(color: Color(0xFFFFFFFF)),
        ),
      ),
    );
    final probe = await _atRest(tester);
    navigator.currentState!.pop();
    await _frames(tester, probe, 6);
    scroll.jumpTo(3000);
    await _frames(tester, probe, 60);
    expect(find.text('photo'), findsNothing);
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets('a form glides to the end of a selection that a finger drags '
      'under the keyboard', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final text = TextEditingController(text: 'some words to choose');
    addTearDown(text.dispose);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassPageScaffold(
          child: ListView(
            controller: scroll,
            children: [
              const SizedBox(height: 520),
              GlassTextField(controller: text),
              const SizedBox(height: 900),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.byType(EditableText));
    await tester.pump(const Duration(seconds: 1));
    tester.setGlassKeyboardInset(300);
    await tester.settleMotion();
    // 14 of the text's 17 points lie under the edge of the keyboard.
    double hidden() =>
        tester.getRect(find.byType(EditableText)).bottom - (874 - 300);
    scroll.jumpTo(scroll.offset + hidden() - 14);
    final probe = await _atRest(tester);
    expect(hidden(), moreOrLessEquals(14, epsilon: 0.5));
    tester
        .state<EditableTextState>(find.byType(EditableText))
        .userUpdateTextEditingValue(
          text.value.copyWith(
            selection: const TextSelection(baseOffset: 0, extentOffset: 10),
          ),
          SelectionChangedCause.drag,
        );
    await _frames(tester, probe, 12);
    expect(hidden(), lessThan(1));
    expect(probe.takeJumps(), isEmpty);
  });

  testWidgets('the content of an island that leaves the union it has just '
      'joined goes on from where it is drawn', (tester) async {
    final row = ValueNotifier((ids: const ['c', 'd'], united: false));
    addTearDown(row.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: GlassContainer(
            spacing: 16,
            child: ValueListenableBuilder(
              valueListenable: row,
              builder: (_, row, _) => MotionLayout(
                layoutBuilder: (_, children) =>
                    Row(mainAxisSize: MainAxisSize.min, children: children),
                children: [
                  for (final id in row.ids)
                    Padding(
                      key: ValueKey(id),
                      padding: const EdgeInsets.all(4),
                      child: GlassIsland(
                        id: id,
                        union: row.united ? 'one' : null,
                        child: SizedBox(
                          width: 60,
                          height: 48,
                          child: Center(child: Text(id)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final probe = await _atRest(tester);
    for (final frames in [3, 9]) {
      withGlassContainerAnimation(
        () => row.value = (ids: const ['a', 'c', 'd'], united: true),
      );
      await _frames(tester, probe, frames);
      withGlassContainerAnimation(
        () => row.value = (ids: const ['a', 'c'], united: true),
      );
      await _frames(tester, probe, 90);
      expect(probe.takeJumps(), isEmpty, reason: 'after $frames frames');
      withGlassContainerAnimation(
        () => row.value = (ids: const ['c', 'd'], united: false),
      );
      await _frames(tester, probe, 90);
      probe.takeJumps();
    }
  });

  for (final (left, back) in [
    (false, false),
    (false, true),
    (true, false),
    (true, true),
  ]) {
    String as(bool member) => member ? 'in a union' : 'by itself';
    testWidgets('an island that leaves ${as(left)} and comes back ${as(back)} '
        'before it has gone goes on from where it is', (tester) async {
      Widget row(List<String> ids, {required bool united}) => GlassTestApp(
        home: Center(
          child: GlassContainer(
            spacing: 16,
            child: MotionLayout(
              layoutBuilder: (_, children) =>
                  Row(mainAxisSize: MainAxisSize.min, children: children),
              children: [
                for (final id in ids)
                  Padding(
                    key: ValueKey(id),
                    padding: const EdgeInsets.all(4),
                    child: GlassIsland(
                      id: id,
                      union: united && id != 'c' ? 'one' : null,
                      child: SizedBox(
                        width: 60,
                        height: 48,
                        child: Center(child: Text(id)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      const all = ['a', 'b', 'c'];
      for (final frames in [2, 6, 35]) {
        final shown = ValueNotifier((ids: all, united: left));
        addTearDown(shown.dispose);
        await tester.pumpWidget(
          ValueListenableBuilder(
            valueListenable: shown,
            builder: (_, shown, _) => row(shown.ids, united: shown.united),
          ),
        );
        final probe = await _atRest(tester);
        withGlassContainerAnimation(
          () => shown.value = (ids: ['b', 'c'], united: left),
        );
        await _frames(tester, probe, frames);
        withGlassContainerAnimation(
          () => shown.value = (ids: all, united: back),
        );
        await _frames(tester, probe, 90);
        expect(probe.takeJumps(), isEmpty, reason: 'after $frames frames');
        await tester.pumpWidget(const SizedBox());
      }
    });
  }

  testWidgets(
    'an island that leaves on its way out of a union takes its content '
    'along from where it is, and leaves none of it behind',
    (tester) async {
      final row = ValueNotifier((ids: ['b', 'c', 'd'], together: true));
      addTearDown(row.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: Center(
            child: GlassContainer(
              spacing: 16,
              child: ValueListenableBuilder(
                valueListenable: row,
                builder: (context, row, _) => MotionLayout(
                  layoutBuilder: (_, children) =>
                      Row(mainAxisSize: MainAxisSize.min, children: children),
                  children: [
                    for (final id in row.ids)
                      Padding(
                        key: ValueKey(id),
                        padding: const EdgeInsets.all(4),
                        child: GlassIsland(
                          id: id,
                          union: row.together ? 'one' : null,
                          child: SizedBox(
                            width: 60,
                            height: 48,
                            child: Center(child: Text(id)),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final probe = await _atRest(tester);
      withGlassContainerAnimation(
        () => row.value = (ids: ['a', 'b', 'c', 'd'], together: false),
      );
      await _frames(tester, probe, 9);
      withGlassContainerAnimation(
        () => row.value = (ids: ['a', 'b', 'c'], together: false),
      );
      await _frames(tester, probe, 90);
      expect(
        probe.takeJumps().where((jump) => jump.widget.startsWith('"d"')),
        isEmpty,
      );
    },
  );

  for (final direction in TextDirection.values) {
    testWidgets("a bar's title cut to its room, and whole again, goes from the "
        '${direction.name} side its words start at', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final wide = ValueNotifier(false);
      addTearDown(wide.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          textDirection: direction,
          home: ValueListenableBuilder(
            valueListenable: wide,
            builder: (_, wide, _) => GlassPageScaffold(
              navigationBar: GlassNavigationBar(
                title: const Text('Letter'),
                trailing: [
                  if (wide)
                    GlassBarItem(
                      key: const ValueKey('Edit'),
                      label: const Text('Edit it all'),
                      onPressed: () {},
                    ),
                  GlassBarItem(
                    key: const ValueKey('Add'),
                    icon: const SizedBox.square(dimension: 20),
                    semanticLabel: 'Add',
                    onPressed: () {},
                  ),
                ],
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      );
      final title = find.text('Letter');
      final probe = await _atRest(tester);
      final whole = tester.getSize(title).width;
      for (final (cut, frames) in const [(true, 18), (false, 60)]) {
        wide.value = cut;
        await _frames(tester, probe, frames);
        expect(
          tester.getSize(title).width,
          cut ? inExclusiveRange(75, whole - 10) : whole,
        );
        expect(
          probe.takeJumps().where((jump) => jump.widget.contains('Letter')),
          isEmpty,
        );
      }
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }

  testWidgets('titles over subtitles stand in two bars of one page', (
    tester,
  ) async {
    GlassTestWindows.iPadFull.apply(tester);
    Widget page(String name) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: Text(name),
        subtitle: Text('The subtitle of $name'),
      ),
      child: const SizedBox.expand(),
    );
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassArrangement(
          primary: page('Mailboxes'),
          secondary: page('Inbox'),
        ),
      ),
    );
    await tester.settleMotion();
    expect(find.text('Mailboxes'), findsOne);
    expect(find.text('Inbox'), findsOne);
  });

  testWidgets("the search tab's word grows into the text of the field it turns "
      'into at a larger text size', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final search = GlassSearchController();
    addTearDown(search.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassTabScaffold(
          search: GlassTabBarSearch(controller: search),
          searchBuilder: (_) => const SizedBox.expand(),
          tabs: [
            for (final id in ['A', 'B'])
              GlassTab(
                id: id,
                icon: const SizedBox.square(dimension: 20),
                label: Text(id),
                builder: (_) => const SizedBox.expand(),
              ),
          ],
        ),
      ),
    );
    final probe = await _atRest(tester);
    for (final change in [search.openView, search.closeView]) {
      change();
      await _frames(tester, probe, 90);
      expect(
        probe.takeJumps().where((jump) => jump.widget.startsWith('"Search"')),
        isEmpty,
      );
    }
  });

  group('a page zoomed out of a row', () {
    late MotionSource source;
    late GlobalKey<NavigatorState> navigator;
    late ValueNotifier<double> width;

    Future<GlassContinuityProbe> open(WidgetTester tester) async {
      GlassTestWindows.iPhone.apply(tester);
      source = MotionSource();
      navigator = GlobalKey<NavigatorState>();
      width = ValueNotifier(160);
      addTearDown(width.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          navigatorKey: navigator,
          home: GlassPageScaffold(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 100),
                const Text('row above'),
                GlassZoomSource(
                  source: source,
                  child: ValueListenableBuilder(
                    valueListenable: width,
                    builder: (context, width, child) =>
                        SizedBox(width: width, height: 90, child: child),
                    child: const ColoredBox(
                      color: Color(0xFF204060),
                      child: Text('a longer photo'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      unawaited(
        navigator.currentState!.push(
          GlassPageRoute<void>(
            source: source,
            builder: (_) => const ColoredBox(
              color: Color(0xFF604020),
              child: Center(child: Text('zoomed')),
            ),
          ),
        ),
      );
      return _atRest(tester);
    }

    testWidgets('shows the page below until it is back from a finger that let '
        'it go', (tester) async {
      final probe = await open(tester);
      final finger = await tester.startGesture(const Offset(200, 300));
      for (var i = 0; i < 12; i++) {
        await finger.moveBy(const Offset(0, 6));
        await tester.pump(glassPumpStep);
        probe.sample(driven: 6);
      }
      expect(probe.drawn.join(), contains('"row above"'));
      await finger.up();
      await _frames(tester, probe, 4);
      expect(probe.drawn.join(), contains('"row above"'));
      await _frames(tester, probe, 90);
      expect(probe.takeJumps(), isEmpty);
      expect(navigator.currentState!.canPop(), isTrue);
      expect(navigator.currentState!.userGestureInProgress, isFalse);
      expect(probe.drawn.join(), isNot(contains('"row above"')));
    });

    testWidgets('goes back into the row at the size the row has got '
        'meanwhile, its text as large as there', (tester) async {
      final probe = await open(tester);
      width.value = 240;
      await _frames(tester, probe, 10);
      navigator.currentState!.pop();
      await _frames(tester, probe, 90);
      expect(probe.takeJumps(), isEmpty);
    });

    for (final (what, first, second) in [
      ('slides in as one zooms back', true, false),
      ('zooms in as one slides off', false, true),
    ]) {
      testWidgets(
        'lets the page below go on from where it is as another $what',
        (
          tester,
        ) async {
          await open(tester);
          final pages = navigator.currentState!..pop();
          await tester.settleMotion();
          Future<void> push({required bool zooms}) => pages.push(
            GlassPageRoute<void>(
              source: zooms ? source : null,
              builder: (_) => const ColoredBox(color: Color(0xFF206040)),
            ),
          );
          for (final frames in [3, 6, 10]) {
            unawaited(push(zooms: first));
            await tester.settleMotion();
            final probe = await _atRest(tester);
            pages.pop();
            await _frames(tester, probe, frames);
            unawaited(push(zooms: second));
            await _frames(tester, probe, 90);
            expect(
              probe.takeJumps().where((jump) => '$jump'.contains('row above')),
              isEmpty,
              reason: '$frames frames',
            );
            pages.pop();
            await tester.settleMotion();
          }
        },
      );
    }
  });

  group('a menu', () {
    late GlassMenuController menu;
    late ValueNotifier<({int entries, double top})> state;

    Future<GlassContinuityProbe> open(
      WidgetTester tester, {
      required double top,
    }) async {
      GlassTestWindows.iPhone.apply(tester);
      menu = GlassMenuController();
      state = ValueNotifier((entries: 4, top: top));
      addTearDown(state.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: ValueListenableBuilder(
            valueListenable: state,
            builder: (context, state, _) => Stack(
              children: [
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 400),
                  top: state.top,
                  left: 100,
                  child: GlassMenuAnchor(
                    controller: menu,
                    menuChildren: [
                      for (var i = 0; i < state.entries; i++)
                        GlassMenuItem(title: 'Entry $i', onPressed: () {}),
                    ],
                    builder: (context, menu, _) => GlassButton(
                      onPressed: menu.open,
                      child: const Text('Anchor'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      menu.open();
      return _atRest(tester);
    }

    testWidgets("goes back into a control that moves with the control's label "
        'in it', (tester) async {
      final probe = await open(tester, top: 200);
      menu.close();
      await _frames(tester, probe, 6);
      state.value = (entries: 4, top: 400);
      await _frames(tester, probe, 120);
      expect(
        probe.takeJumps().where(
          (jump) => !jump.widget.contains('MenuBackground'),
        ),
        isEmpty,
      );
    });

    testWidgets('that rows make taller than wide on its way open goes on from '
        'where they were', (tester) async {
      final probe = await open(tester, top: 200);
      menu.close();
      await _frames(tester, probe, 120);
      probe.takeJumps();
      menu.open();
      state.value = (entries: 8, top: 200);
      await _frames(tester, probe, 90);
      expect(probe.takeJumps(), isEmpty);
    });

    testWidgets('whose rows a finger pulls while it grows to hold more of them '
        'takes them back to their place at its own pace', (tester) async {
      final now = pinDeviceTime(tester);
      final probe = await open(tester, top: 700);
      state.value = (entries: 8, top: 700);
      await _frames(tester, probe, 12);
      final finger = await tester.startGesture(
        tester.getCenter(find.text('Entry 2')),
      );
      for (var i = 0; i < 16; i++) {
        await finger.moveBy(const Offset(0, 8), timeStamp: now());
        await tester.pump(glassPumpStep);
        probe.sample(driven: 8);
      }
      await finger.up(timeStamp: now());
      await _frames(tester, probe, 90);
      expect(probe.takeJumps(), isEmpty);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    for (final (what, frames, then) in <(String, int, void Function())>[
      ('beside one that still closes', 40, () {}),
      ('beside one that still closes, and turns back to that', 6, () {}),
      (
        'beside one that still closes as the menu closes',
        8,
        () => menu.close(),
      ),
      (
        'beside one that still closes as its rows change',
        4,
        () => state.value = (entries: 6, top: 60),
      ),
    ]) {
      testWidgets('that opens a submenu $what goes on with both', (
        tester,
      ) async {
        GlassTestWindows.iPhone.apply(tester);
        menu = GlassMenuController();
        state = ValueNotifier((entries: 2, top: 60));
        addTearDown(state.dispose);
        GlassSubmenu submenu(String name) => GlassSubmenu(
          title: name,
          children: [
            for (var i = 0; i < 4; i++)
              GlassMenuItem(title: '$name $i', onPressed: () {}),
          ],
        );
        await tester.pumpWidget(
          GlassTestApp(
            home: Align(
              alignment: const Alignment(0, -0.8),
              child: ValueListenableBuilder(
                valueListenable: state,
                builder: (context, state, _) => GlassMenuAnchor(
                  controller: menu,
                  menuChildren: [
                    submenu('Open'),
                    submenu('Share'),
                    for (var i = 0; i < state.entries; i++)
                      GlassMenuItem(title: 'Entry $i', onPressed: () {}),
                  ],
                  builder: (context, menu, _) => GlassButton(
                    onPressed: menu.open,
                    child: const Text('Anchor'),
                  ),
                ),
              ),
            ),
          ),
        );
        menu.open();
        await tester.settleMotion();
        await tester.tap(find.text('Open'));
        final probe = await _atRest(tester);
        // How strong the glass of the strongest card over the menu is, which
        // the probe leaves to the laws of the menu.
        double glass() {
          final strengths = [
            for (final draw in probe.drawn)
              if (draw.contains('MenuBackground') &&
                  draw.endsWith('color 1.00 1.00 1.00'))
                double.parse(RegExp(r'opacity ([\d.]+)').firstMatch(draw)![1]!),
          ]..sort();
          return strengths.length < 2 ? 0 : strengths[strengths.length - 2];
        }

        Future<void> run(int count) async {
          for (var i = 0; i < count; i++) {
            final was = glass();
            await _frames(tester, probe, 1);
            expect(was - glass(), lessThan(0.3), reason: '${probe.frame}');
          }
        }

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await run(4);
        await tester.tap(find.text('Share').first, warnIfMissed: false);
        await run(6 + frames);
        if (what.contains('turns back')) {
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await run(3);
          await tester.tap(find.text('Open').first, warnIfMissed: false);
        }
        then();
        await run(what.contains('menu closes') ? 0 : 90);
        await _frames(tester, probe, 60);
        expect(probe.takeJumps(), isEmpty);
      });
    }

    testWidgets('under Reduce Motion opens a submenu out of a row that still '
        'fades in', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      menu = GlassMenuController();
      await tester.pumpWidget(
        GlassTestApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: Center(
            child: GlassMenuAnchor(
              controller: menu,
              menuChildren: [
                GlassSubmenu(
                  title: 'More',
                  children: [GlassMenuItem(title: 'Deeper', onPressed: () {})],
                ),
                for (var i = 0; i < 3; i++)
                  GlassMenuItem(title: 'Entry $i', onPressed: () {}),
              ],
              builder: (_, menu, _) => GlassButton(
                onPressed: menu.open,
                child: const Text('Anchor'),
              ),
            ),
          ),
        ),
      );
      final probe = await _atRest(tester);
      menu.open();
      await _frames(tester, probe, 8);
      await tester.tap(find.text('More'));
      await _frames(tester, probe, 60);
      expect(find.text('Deeper'), findsOneWidget);
      expect(probe.takeJumps(), isEmpty);
    });

    testWidgets('that went with its page opens anew once the page is back', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      menu = GlassMenuController();
      final shown = ValueNotifier(true);
      addTearDown(shown.dispose);
      await tester.pumpWidget(
        GlassTestApp(
          home: ValueListenableBuilder(
            valueListenable: shown,
            builder: (_, shown, child) =>
                TickerMode(enabled: shown, child: child!),
            child: Center(
              child: GlassMenuAnchor(
                controller: menu,
                menuChildren: [
                  GlassMenuItem(title: 'Entry', onPressed: () {}),
                ],
                builder: (_, menu, _) => GlassButton(
                  onPressed: menu.open,
                  child: const Text('Anchor'),
                ),
              ),
            ),
          ),
        ),
      );
      final probe = await _atRest(tester);
      Future<Rect> opened() async {
        menu.open();
        await _frames(tester, probe, 1);
        return tester.getRect(find.text('Entry'));
      }

      final first = await opened();
      await _frames(tester, probe, 60);
      shown.value = false;
      await probe.pump(3, cut: true);
      expect(find.text('Entry'), findsNothing);
      shown.value = true;
      await probe.pump(3, cut: true);
      probe.takeJumps();
      expect(await opened(), rectMoreOrLessEquals(first, epsilon: 1));
      await _frames(tester, probe, 60);
      expect(probe.takeJumps(), isEmpty);
    });

    testWidgets('that opened upward keeps its first rows at the control as '
        'others come and go', (tester) async {
      final probe = await open(tester, top: 760);
      Rect first() => tester.getRect(find.text('Entry 0'));
      final stood = first();
      for (final entries in [6, 4]) {
        state.value = (entries: entries, top: 760);
        for (var i = 0; i < 60; i++) {
          await _frames(tester, probe, 1);
          expect(first(), rectMoreOrLessEquals(stood, epsilon: 0.5));
        }
      }
    });

    testWidgets('that grows for other entries shows no scroll thumb on the '
        'way, and one that has no room for them does', (tester) async {
      final probe = await open(tester, top: 200);
      bool thumb() => probe.drawn.any(
        (draw) =>
            draw.startsWith('fill (RenderCustomPaint') &&
            draw.contains(RegExp('[0-9.]+, [0-9.]+, 3.0 x')) &&
            !draw.contains('opacity 0.00'),
      );
      // The menu's scroll view tells of the new room as a drag starts on it.
      for (final (entries, scrolls) in [(6, false), (40, true)]) {
        state.value = (entries: entries, top: 200);
        await _frames(tester, probe, 4);
        final finger = await tester.startGesture(
          tester.getCenter(find.text('Entry 1')),
        );
        var shown = false;
        for (var i = 0; i < 40; i++) {
          if (i < 8) await finger.moveBy(const Offset(0, -6));
          await _frames(tester, probe, 1);
          shown = shown || thumb();
        }
        await finger.cancel();
        await tester.settleMotion();
        expect(shown, scrolls, reason: '$entries entries');
      }
    });
  });

  testWidgets(
    'a medium sheet goes to its largest detent on its own spring under '
    'a keyboard no one announced, its footer on the keyboard in every frame',
    (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      final navigator = GlobalKey<NavigatorState>();
      const footer = Key('footer');
      await tester.pumpWidget(
        GlassTestApp(navigatorKey: navigator, home: const SizedBox.expand()),
      );
      unawaited(
        showGlassSheet<void>(
          context: navigator.currentContext!,
          detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
          builder: (_) => const GlassKeyboardBar(
            bar: SizedBox(key: footer, height: 50, child: Text('footer')),
            child: Align(
              alignment: Alignment.topCenter,
              child: Text('top of the sheet'),
            ),
          ),
        ),
      );
      final probe = await _atRest(tester);
      double top() => tester.getRect(find.text('top of the sheet')).top;
      final medium = top();
      for (final up in [true, false]) {
        for (var i = 1; i <= 18; i++) {
          final height =
              300 * Curves.easeOut.transform(up ? i / 18 : 1 - i / 18);
          tester.setGlassKeyboardInset(height);
          await _frames(tester, probe, 1);
          final bar = tester.getRect(find.byKey(footer));
          // In the safe area once the keyboard is lower than that, 8 points
          // over it before, and the sheet's own space below it where it floats.
          if (height > 34) {
            expect(
              bar.bottom,
              inInclusiveRange(874 - height - 16, 874 - height),
            );
          }
          expect(top(), lessThan(bar.top));
        }
        await _frames(tester, probe, 90);
        expect(probe.takeJumps(), isEmpty);
        expect(top(), up ? lessThan(medium - 300) : closeTo(medium, 0.01));
      }
    },
  );

  testWidgets('a fitted sheet goes to the height its content takes with the '
      'content at its top, or follows one that animates it', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final navigator = GlobalKey<NavigatorState>();
    final content = ValueNotifier((height: 180.0, animates: false));
    addTearDown(content.dispose);
    await tester.pumpWidget(
      GlassTestApp(navigatorKey: navigator, home: const SizedBox.expand()),
    );
    unawaited(
      showGlassSheet<void>(
        context: navigator.currentContext!,
        detents: const [GlassSheetDetent.fitted],
        builder: (_) => ValueListenableBuilder(
          valueListenable: content,
          builder: (context, content, _) => AnimatedContainer(
            duration: content.animates
                ? const Duration(milliseconds: 300)
                : Duration.zero,
            height: content.height,
            child: Stack(
              children: [
                const Align(alignment: Alignment.topCenter, child: Text('top')),
                if (content.animates) const Center(child: Text('middle')),
              ],
            ),
          ),
        ),
      ),
    );
    final probe = await _atRest(tester);
    for (final animates in [false, true]) {
      content.value = (height: content.value.height, animates: animates);
      await _frames(tester, probe, 10);
      probe.takeJumps();
      for (final height in [320.0, 180.0]) {
        content.value = (height: height, animates: animates);
        await _frames(tester, probe, 60);
        expect(
          probe.takeJumps(),
          isEmpty,
          reason: '$height, animated: $animates',
        );
      }
    }
  });

  testWidgets('the menu of a bar item held as its capsule narrows grows out of '
      'the capsule as it is', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final both = ValueNotifier(true);
    addTearDown(both.dispose);
    Widget glyph(int color) =>
        SizedBox.square(dimension: 20, child: ColoredBox(color: Color(color)));
    await tester.pumpWidget(
      GlassTestApp(
        home: ValueListenableBuilder(
          valueListenable: both,
          builder: (_, both, _) => GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: const Text('Page'),
              trailing: [
                if (both)
                  GlassBarItem(
                    key: const ValueKey('gone'),
                    icon: glyph(0xFF904020),
                    onPressed: () {},
                  ),
                GlassBarItem(
                  key: const ValueKey('menu'),
                  icon: glyph(0xFF102030),
                  menuChildren: [
                    GlassMenuItem(title: 'Entry', onPressed: () {}),
                  ],
                ),
              ],
            ),
            child: const SizedBox(),
          ),
        ),
      ),
    );
    final probe = await _atRest(tester);
    final item = tester.getCenter(
      find.byWidgetPredicate(
        (widget) =>
            widget is ColoredBox && widget.color == const Color(0xFF102030),
      ),
    );
    both.value = false;
    await _frames(tester, probe, 1);
    final finger = await tester.startGesture(item);
    await _frames(tester, probe, 40);
    expect(find.text('Entry'), findsOneWidget);
    expect(
      probe.takeJumps().where((jump) => jump.widget.contains('ColoredBox')),
      isEmpty,
    );
    await finger.up();
    await tester.settleMotion();
  });

  testWidgets('the lens of a segmented control stays in its track as a layout '
      'moves the control down and makes it wider', (tester) async {
    final moved = ValueNotifier(false);
    addTearDown(moved.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: ValueListenableBuilder(
          valueListenable: moved,
          builder: (context, moved, _) => Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: EdgeInsets.only(top: moved ? 180 : 100),
              child: SizedBox(
                width: moved ? 240 : 200,
                child: GlassSegmentedControl<int>(
                  segments: const [
                    GlassSegment(value: 0, label: Text('One')),
                    GlassSegment(value: 1, label: Text('Two')),
                  ],
                  value: 0,
                  onChanged: (_) {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final probe = await _atRest(tester);
    withSpring(Spring.smooth, () => moved.value = true);
    await _frames(tester, probe, 1);
    // The track is 32 points high and its lens 28, each drawn as a fill.
    double topOf(String height) => [
      for (final item in probe.drawn)
        if (RegExp('^fill.*, (.*), .* x $height ').firstMatch(item)
            case final drawn?)
          double.parse(drawn[1]!),
    ].first;
    expect(topOf('28.0') - topOf('32.0'), closeTo(2, 0.1));
  });

  for (final (host, move) in [
    ('a container', withGlassContainerAnimation),
    ('a layout', (VoidCallback change) => withSpring(Spring.smooth, change)),
  ]) {
    for (final size in const [Size(240, 60), Size(200, 80)]) {
      testWidgets('a segmented control goes along with what $host moves and '
          'makes $size', (tester) async {
        final moved = ValueNotifier(false);
        addTearDown(moved.dispose);
        final control = Center(
          child: GlassSegmentedControl<int>(
            segments: const [
              GlassSegment(value: 0, label: Text('One')),
              GlassSegment(value: 1, label: Text('Two')),
            ],
            value: 0,
            onChanged: (_) {},
          ),
        );
        await tester.pumpWidget(
          GlassTestApp(
            home: Padding(
              padding: const EdgeInsets.all(200),
              child: ValueListenableBuilder(
                valueListenable: moved,
                builder: (context, moved, _) {
                  Widget place(Widget child) => Positioned.fromRect(
                    key: const ValueKey('place'),
                    rect: moved
                        ? const Offset(150, 80) & size
                        : Offset.zero & const Size(200, 60),
                    child: child,
                  );
                  return host == 'a layout'
                      ? MotionLayout(
                          layoutBuilder: (context, children) =>
                              Stack(children: children),
                          children: [place(control)],
                        )
                      : GlassContainer(
                          child: Stack(
                            children: [
                              place(GlassIsland(id: 'a', child: control)),
                            ],
                          ),
                        );
                },
              ),
            ),
          ),
        );
        final probe = await _atRest(tester);
        move(() => moved.value = true);
        await _frames(tester, probe, 60);
        expect(probe.takeJumps(), isEmpty);
      });
    }
  }

  testWidgets('the back button of a page going back goes on as another page '
      'is pushed', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    Widget page(String name) => GlassPageScaffold(
      navigationBar: GlassNavigationBar(title: Text(name)),
      child: Center(child: Text('$name body')),
    );
    for (final frames in [1, 2, 4, 7, 10]) {
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        GlassTestApp(
          key: ValueKey(frames),
          navigatorKey: navigator,
          home: page('Home'),
        ),
      );
      void push(String name) => unawaited(
        navigator.currentState!.push(
          GlassPageRoute<void>(builder: (_) => page(name)),
        ),
      );
      push('One');
      final probe = await _atRest(tester);
      final finger = await tester.startGesture(const Offset(3, 400));
      for (var i = 0; i < 12; i++) {
        await finger.moveBy(const Offset(22, 0));
        await _frames(tester, probe, 1);
      }
      await finger.up();
      await _frames(tester, probe, frames);
      probe.takeJumps();
      push('Two');
      await _frames(tester, probe, 60);
      expect(
        probe.takeJumps().where((jump) => jump.widget.contains('_BarIslands')),
        isEmpty,
        reason: '$frames frames after the finger',
      );
    }
  });

  for (final reduced in [false, true]) {
    testWidgets('a bar menu that closes while a search fades the bar goes with '
        'the bar${reduced ? ', under Reduce Motion' : ''}', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      if (reduced) {
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
      }
      const icon = Key('icon');
      await tester.pumpWidget(
        GlassTestApp(
          home: GlassPageScaffold(
            navigationBar: const GlassNavigationBar(
              title: Text('Page'),
              searchField: GlassSearchField(placeholder: 'Find'),
              trailing: [
                GlassBarItem(
                  icon: SizedBox.square(
                    key: icon,
                    dimension: 22,
                    child: ColoredBox(color: Color(0xFF204060)),
                  ),
                  semanticLabel: 'More',
                  menuChildren: [GlassMenuItem(title: 'Sort')],
                ),
              ],
            ),
            child: ListView(children: const [SizedBox(height: 2000)]),
          ),
        ),
      );
      final probe = await _atRest(tester);
      final menu = tester.getCenter(find.byKey(icon));
      await tester.tapAt(menu);
      await _frames(tester, probe, 40);
      expect(find.text('Sort'), findsOneWidget);
      // The search is presented by its app, as a tap would close the menu.
      await tester.showKeyboard(find.byType(EditableText));
      await _frames(tester, probe, 4);
      await tester.tapAt(const Offset(30, 700));
      probe.takeJumps();
      var glass = 1.0;
      var seen = 0;
      for (var frame = 0; frame < 120; frame++) {
        await _frames(tester, probe, 1);
        final live = find.byType(MenuBackground);
        if (live.evaluate().isEmpty) break;
        seen++;
        glass = tester.widget<MenuBackground>(live.last).frameOf().opacity;
      }
      expect(seen, inInclusiveRange(5, 119));
      expect(glass, lessThan(0.05), reason: 'the glass as the menu ends');
      await _frames(tester, probe, 5);
      expect(probe.takeJumps(), isEmpty);
    });
  }
}
