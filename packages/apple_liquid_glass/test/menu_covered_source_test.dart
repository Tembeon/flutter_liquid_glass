// A menu opened from code on a page nobody sees, which another page of its tab
// covers or whose tab is not shown: it goes with its place, as one that was
// open when the page came does, and what is shown takes the touches.
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/capturing_view.dart';

void main() {
  for (final pushed in [true, false]) {
    for (final held in [true, false]) {
      testWidgets('a ${held ? 'context menu' : "button's menu"} opened '
          '${pushed ? 'under a page of its tab' : 'in a tab that is not '
                    'shown'} closes again and leaves the app its touches', (
        tester,
      ) async {
        GlassTestWindows.iPhone.apply(tester);
        final semantics = tester.ensureSemantics();
        final menu = GlassMenuController();
        final tabs = GlassTabController(initialTab: 'one');
        final log = <String>[];
        final entries = [GlassMenuItem(title: 'Copy', onPressed: () {})];
        final other = Center(
          child: GlassButton(
            onPressed: () => log.add('pressed'),
            child: const Text('Other'),
          ),
        );
        final source = held
            ? GlassContextMenu(
                controller: menu,
                onOpen: () => log.add('opened'),
                onClose: () => log.add('closed'),
                menuChildren: entries,
                child: const SizedBox(width: 100, height: 50),
              )
            : GlassMenuAnchor(
                controller: menu,
                onOpen: () => log.add('opened'),
                onClose: () => log.add('closed'),
                menuChildren: entries,
                builder: (context, controller, _) => GlassButton(
                  onPressed: controller.open,
                  child: const Text('Menu'),
                ),
              );
        await tester.pumpWidget(
          GlassTestApp(
            home: GlassTabScaffold(
              controller: tabs,
              tabs: [
                for (final (id, page) in [
                  ('one', Center(child: source)),
                  ('two', other),
                ])
                  GlassTab(
                    id: id,
                    icon: const SizedBox.square(dimension: 24),
                    label: Text(id),
                    builder: (context) => page,
                  ),
              ],
            ),
          ),
        );
        if (pushed) {
          tabs.push('one', GlassPage(child: other));
        } else {
          tabs.selectedTab = 'two';
        }
        await tester.settleMotion();
        menu.open();
        await tester.pump();
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(menu.isOpen, isFalse);
        expect(log, ['opened', 'closed']);
        await tester.tap(find.text('Other'));
        await tester.settleMotion();
        expect(log.last, 'pressed');
        expect(find.text('Copy'), findsNothing);

        // Back on its page, it opens.
        if (pushed) {
          tabs.pop('one');
        } else {
          tabs.selectedTab = 'one';
        }
        await tester.settleMotion();
        menu.open();
        await tester.settleMotion();
        expect(find.text('Copy'), findsOneWidget);
        semantics.dispose();
      });
    }
  }

  // A tab an app changes takes the place of the page in one frame.
  group('the tab that comes shows nothing of the menu', () {
    for (final inBar in [false, true]) {
      for (final (name, frames, heard) in [
        ('tapped before', 1, isEmpty),
        ('that opens in that frame', 6, ['opened', 'closed']),
        ('that has just opened', 9, ['opened', 'closed']),
        ('that is open', 90, ['opened', 'closed']),
      ]) {
        testWidgets('of ${inBar ? 'a bar item' : 'a button'} $name', (
          tester,
        ) async {
          GlassTestWindows.iPhone.apply(tester);
          final log = <String>[];

          // The frames from the change of the tab on.
          Future<List<RgbaPixels>> change({required bool tapped}) async {
            final tabs = GlassTabController(initialTab: 'one');
            final entries = [
              for (var i = 0; i < 9; i++)
                GlassMenuItem(title: 'Row $i', onPressed: () {}),
            ];
            const icon = SizedBox.square(dimension: 24);
            await tester.pumpWidget(
              RepaintBoundary(
                key: _screen,
                child: GlassTestApp(
                  home: GlassTabScaffold(
                    controller: tabs,
                    tabs: [
                      GlassTab(
                        id: 'one',
                        icon: icon,
                        label: const Text('one'),
                        builder: (_) => GlassPageScaffold(
                          toolbar: GlassToolbar(
                            items: [
                              if (inBar)
                                GlassBarItem(
                                  icon: icon,
                                  semanticLabel: 'Menu',
                                  menuChildren: entries,
                                ),
                            ],
                          ),
                          child: Center(
                            child: inBar
                                ? null
                                : GlassMenuAnchor(
                                    onOpen: () => log.add('opened'),
                                    onClose: () => log.add('closed'),
                                    menuChildren: entries,
                                    builder: (_, controller, _) => GlassButton(
                                      onPressed: controller.open,
                                      child: const Text('Menu'),
                                    ),
                                  ),
                          ),
                        ),
                      ),
                      GlassTab(
                        id: 'two',
                        icon: icon,
                        label: const Text('two'),
                        builder: (_) => const SizedBox.expand(),
                      ),
                    ],
                  ),
                ),
              ),
            );
            await tester.settleMotion();
            if (tapped) {
              await tester.tap(
                inBar ? find.bySemanticsLabel('Menu') : find.text('Menu'),
              );
            }
            await tester.pumpMotionFrames(frames);
            tabs.selectedTab = 'two';
            final seen = <RgbaPixels>[];
            for (var i = 0; i < 3; i++) {
              await tester.pump(glassPumpStep);
              seen.add(await boundaryPixels(tester, find.byKey(_screen)));
            }
            await tester.settleMotion();
            await tester.pumpWidget(const SizedBox());
            tabs.dispose();
            return seen;
          }

          final plain = await change(tapped: false);
          expect(log, isEmpty);
          final seen = await change(tapped: true);
          if (!inBar) expect(log, heard);
          for (final (i, frame) in seen.indexed) {
            var differs = 0;
            for (var at = 0; at < frame.bytes.length; at++) {
              if ((frame.bytes[at] - plain[i].bytes[at]).abs() > 2) differs++;
            }
            expect(differs, 0, reason: 'frame $i');
          }
        });
      }
    }
  });
}

const _screen = ValueKey('screen');
