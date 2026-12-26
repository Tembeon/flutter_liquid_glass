// A menu opened from code on a page nobody sees, which another page of its tab
// covers or whose tab is not shown: it goes with its place, as one that was
// open when the page came does, and what is shown takes the touches.
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
