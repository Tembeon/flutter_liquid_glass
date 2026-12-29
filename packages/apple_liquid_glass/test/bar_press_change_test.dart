// A bar whose buttons change under a finger, as a tap that puts it in another
// mode changes them: the glass of a capsule that comes apart hands its press
// on to one of its parts, and what stood lifted on it goes home from there.
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _names = ['first', 'edit', 'last'];

void main() {
  late ValueNotifier<bool> edits;
  late ValueNotifier<bool> bare;

  setUp(() {
    edits = ValueNotifier(false);
    bare = ValueNotifier(false);
    addTearDown(edits.dispose);
    addTearDown(bare.dispose);
  });

  GlassBarItem item(String name, [VoidCallback? onPressed]) => GlassBarItem(
    key: ValueKey(name),
    icon: SizedBox.square(key: ValueKey('$name glyph'), dimension: 20),
    semanticLabel: name,
    onPressed: onPressed ?? () {},
  );

  Future<void> pumpBar(WidgetTester tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        home: ListenableBuilder(
          listenable: Listenable.merge([edits, bare]),
          builder: (_, _) => GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: const Text('Page'),
              trailing: [
                if (!bare.value) ...[
                  item('first'),
                  if (edits.value)
                    GlassBarItem.prominent(
                      key: const ValueKey('done'),
                      label: const Text('Done'),
                      onPressed: () => edits.value = false,
                    )
                  else
                    item('edit', () => edits.value = true),
                  item('last'),
                ],
              ],
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.settleMotion();
  }

  Map<String, Rect> glyphs() => {
    for (final name in _names)
      for (final element in find.byKey(ValueKey('$name glyph')).evaluate())
        name: switch (element.renderObject! as RenderBox) {
          final box => MatrixUtils.transformRect(
            box.getTransformTo(null),
            Offset.zero & box.size,
          ),
        },
  };

  // The farthest an edge of a glyph moves within one of [frames] frames.
  Future<double> farthest(WidgetTester tester, int frames) async {
    var most = 0.0;
    var before = glyphs();
    for (var frame = 0; frame < frames; frame++) {
      await tester.pump(glassPumpStep);
      final now = glyphs();
      for (final MapEntry(key: name, value: was) in before.entries) {
        if (now[name] case final rect?) {
          most = [
            most,
            (rect.topLeft - was.topLeft).distance,
            (rect.bottomRight - was.bottomRight).distance,
          ].reduce(math.max);
        }
      }
      before = now;
    }
    return most;
  }

  for (final held in _names) {
    testWidgets('no glyph jumps as the capsule comes apart with a finger on '
        'the $held item', (tester) async {
      await pumpBar(tester);
      final finger = await tester.startGesture(
        tester.getCenter(find.byKey(ValueKey('$held glyph'))),
      );
      await tester.pumpMotionFrames(12);
      expect(glyphs()['first']!.width, greaterThan(22));
      edits.value = true;
      // The change waits before anything heads elsewhere.
      expect(await farthest(tester, 4), lessThan(1.5));
      await finger.up();
      await tester.settleMotion();
      expect(glyphs()['first']!.width, closeTo(20, 0.1));
      expect(glyphs()['last']!.width, closeTo(20, 0.1));
    });
  }

  testWidgets('nor as a second change comes on its way', (tester) async {
    await pumpBar(tester);
    final finger = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('last glyph'))),
    );
    await tester.pumpMotionFrames(12);
    edits.value = true;
    await tester.pumpMotionFrames(4);
    expect(glyphs()['first']!.width, greaterThan(21));
    edits.value = false;
    expect(await farthest(tester, 1), lessThan(1.5));
    await finger.up();
    await tester.settleMotion();
    expect(glyphs()['first']!.width, closeTo(20, 0.1));
  });

  testWidgets('nor as they all go and come back', (tester) async {
    await pumpBar(tester);
    final finger = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('last glyph'))),
    );
    await tester.pumpMotionFrames(12);
    bare.value = true;
    await tester.pumpMotionFrames(3);
    expect(glyphs()['first']!.width, greaterThan(21));
    bare.value = false;
    expect(await farthest(tester, 1), lessThan(1.5));
    await finger.up();
    await tester.settleMotion();
    expect(glyphs()['first']!.width, closeTo(20, 0.1));
  });

  testWidgets('nor as a tap on the item changes it', (tester) async {
    await pumpBar(tester);
    final finger = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('edit glyph'))),
    );
    await tester.pumpMotionFrames(6);
    await finger.up();
    expect(await farthest(tester, 5), lessThan(3));
    expect(edits.value, isTrue);
    await tester.settleMotion();
  });

  group(
    'a tapped item that stands on the next page too, in a wider capsule,',
    () {
      for (final (variant, rtl, toolbar, menu) in [
        ('', false, false, false),
        (', right to left', true, false, false),
        (', in a toolbar', false, true, false),
        (', its menu open', false, false, true),
      ]) {
        for (final pops in [false, true]) {
          testWidgets('goes there evenly however soon the page is '
              '${pops ? 'popped' : 'pushed'}$variant', (tester) async {
            GlassTestWindows.iPhone.apply(tester);
            for (final frames in [0, 1, 4, 8, 12, 20]) {
              final navigator = GlobalKey<NavigatorState>();
              Widget page({required bool wide}) {
                final items = [
                  GlassBarItem(
                    key: const ValueKey('more'),
                    icon: const SizedBox.square(
                      key: ValueKey('glyph'),
                      dimension: 20,
                      child: ColoredBox(color: Color(0xFF305070)),
                    ),
                    semanticLabel: 'More',
                    onPressed: menu ? null : () {},
                    menuChildren: menu
                        ? const [GlassMenuItem(title: 'Copy')]
                        : null,
                  ),
                  if (wide) const GlassBarItem(label: Text('Edit')),
                ];
                return GlassPageScaffold(
                  navigationBar: GlassNavigationBar(
                    title: const Text('Page'),
                    trailing: toolbar ? const [] : items,
                  ),
                  toolbar: toolbar ? GlassToolbar(items: items) : null,
                  child: const SizedBox.expand(),
                );
              }

              await tester.pumpWidget(
                GlassTestApp(
                  key: UniqueKey(),
                  home: Directionality(
                    textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                    child: Navigator(
                      key: navigator,
                      onGenerateInitialRoutes: (_, _) => [
                        GlassPageRoute<void>(builder: (_) => page(wide: false)),
                        if (pops)
                          GlassPageRoute<void>(
                            builder: (_) => page(wide: true),
                          ),
                      ],
                    ),
                  ),
                ),
              );
              await tester.settleMotion();
              final glyph = find.byKey(const ValueKey('glyph')).last;
              final finger = await tester.startGesture(tester.getCenter(glyph));
              await tester.pumpMotionFrames(6);
              await finger.up();
              await tester.pumpMotionFrames(frames);
              // A menu that is open goes at once, and its item from the bar.
              final gone = menu && frames == 20;
              final probe = GlassContinuityProbe(tester);
              if (!gone) probe.sample();
              if (pops) {
                navigator.currentState!.pop();
              } else {
                navigator.currentState!
                    .push(
                      GlassPageRoute<void>(builder: (_) => page(wide: true)),
                    )
                    .ignore();
              }
              if (gone) {
                expect(find.text('Copy'), findsOneWidget);
                await tester.pump(glassPumpStep);
                expect(find.text('Copy'), findsNothing);
                probe.sample();
              }
              await probe.pump(60);
              expect(
                probe.takeJumps(),
                isEmpty,
                reason: '$frames frames after the tap',
              );
            }
          });
        }
      }
    },
  );

  testWidgets('a press whose capsule stays has the bar move no longer than '
      'the change alone', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final search = GlassSearchController();
    addTearDown(search.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassPageScaffold(
          toolbar: GlassToolbar(
            items: [
              item('first'),
              GlassBarItem.search(
                controller: search,
                field: GlassSearchField(controller: search),
              ),
              item('last'),
            ],
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.settleMotion();

    Future<int> framesOf(Future<void> Function() open) async {
      await open();
      var frames = 0;
      do {
        await tester.pump(glassPumpStep);
        frames++;
      } while (tester.binding.transientCallbackCount > 0);
      search.closeView();
      await tester.settleMotion();
      return frames;
    }

    final alone = await framesOf(() async => search.openView());
    final pressed = await framesOf(() async {
      final finger = await tester.startGesture(
        tester.getCenter(find.byType(GlassSearchField)),
      );
      await tester.pumpMotionFrames(5);
      await finger.up();
    });
    expect(pressed, lessThanOrEqualTo(alone + 6));
  });
}
