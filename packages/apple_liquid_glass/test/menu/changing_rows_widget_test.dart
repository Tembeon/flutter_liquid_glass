import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'menu_stage.dart';

void main() {
  // An open menu whose entries the test changes under it.
  Future<ValueNotifier<List<GlassMenuEntry>>> open(
    WidgetTester tester,
    GlassMenuController controller,
    List<GlassMenuEntry> entries,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    final rows = ValueNotifier(entries);
    addTearDown(rows.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: ValueListenableBuilder(
            valueListenable: rows,
            builder: (context, rows, _) => GlassMenuAnchor(
              controller: controller,
              menuChildren: rows,
              child: const SizedBox(width: 90, height: 44),
            ),
          ),
        ),
      ),
    );
    controller.open();
    await tester.settleMotion();
    return rows;
  }

  testWidgets('a submenu that leaves the menu while its card is open takes '
      'the card with it in that frame', (tester) async {
    final controller = GlassMenuController();
    final rows = await open(tester, controller, const [
      GlassMenuItem(title: 'Copy'),
      GlassSubmenu(
        title: 'More',
        children: [GlassMenuItem(title: 'Deep')],
      ),
    ]);
    await tester.tap(find.text('More'));
    await tester.settleMotion();
    expect(find.text('Deep'), findsOneWidget);

    rows.value = const [GlassMenuItem(title: 'Copy')];
    await tester.pump(glassPumpStep);
    expect(tester.takeException(), isNull);
    expect(find.text('Deep'), findsNothing);
    await tester.settleMotion();
    expect(menuLayerMotion(tester)!.cards, hasLength(1));
    await tester.tap(find.text('Copy'));
    await tester.settleMotion();
    expect(controller.isOpen, isFalse);
  });

  testWidgets('rows that come and go under an open menu are read as its rows '
      'in each frame', (tester) async {
    final controller = GlassMenuController();
    const copy = [GlassMenuItem(title: 'Copy')];
    final rows = await open(tester, controller, copy);
    for (final entries in [
      const <GlassMenuEntry>[],
      copy,
      const <GlassMenuEntry>[],
      copy,
    ]) {
      rows.value = List.of(entries);
      await tester.pump(glassPumpStep);
      expect(tester.takeException(), isNull);
      expect(
        find.semantics.byLabel('Copy').evaluate(),
        hasLength(entries.length),
      );
    }
    controller.close();
    await tester.pump(glassPumpStep);
    rows.value = const [];
    controller.open();
    await tester.pump(glassPumpStep);
    rows.value = copy;
    for (var i = 0; i < 5; i++) {
      await tester.pump(glassPumpStep);
      expect(tester.takeException(), isNull);
    }
    expect(find.semantics.byLabel('Copy').evaluate(), hasLength(1));
  });

  testWidgets('a menu of a free-form row that says nothing opens for a screen '
      'reader', (tester) async {
    await open(tester, GlassMenuController(), [
      GlassMenuWidget(height: 44, builder: (_) => const SizedBox()),
    ]);
    expect(tester.takeException(), isNull);
  });

  // A disabled row is no target, whose zone stands where it ends up, but reads
  // where it is drawn: clear and cut to a small shape in the first frame.
  testWidgets('a disabled row alone in a menu is read from its first frame, '
      'also where a build turns the menu off', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final controller = GlassMenuController();
    final enabled = ValueNotifier(true);
    addTearDown(enabled.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: ValueListenableBuilder(
            valueListenable: enabled,
            builder: (context, enabled, _) => GlassContextMenu(
              controller: controller,
              enabled: enabled,
              menuChildren: const [
                GlassMenuItem(title: 'Copy', enabled: false),
              ],
              child: const SizedBox(width: 140, height: 70),
            ),
          ),
        ),
      ),
    );
    controller.open();
    await tester.pump();
    expect(menuLayerMotion(tester)!.progress, 0);
    expect(tester.takeException(), isNull);
    expect(find.semantics.byLabel('Copy').evaluate(), hasLength(1));
    await tester.settleMotion();

    enabled.value = false;
    for (var i = 0; i < 5; i++) {
      await tester.pump(glassPumpStep);
      expect(tester.takeException(), isNull);
    }
    expect(controller.isOpen, isFalse);
    await tester.settleMotion();
    expect(menuLayerMotion(tester), isNull);
  });

  testWidgets('the "More" menu of a toolbar stays open with no row, as every '
      'item it holds turns into one without a row', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final custom = ValueNotifier(false);
    addTearDown(custom.dispose);
    await tester.pumpWidget(
      GlassTestApp(
        home: ValueListenableBuilder(
          valueListenable: custom,
          builder: (context, custom, _) => GlassPageScaffold(
            toolbar: GlassToolbar(
              items: [
                for (var i = 0; i < 12; i++)
                  if (custom)
                    GlassBarItem.custom(
                      key: ValueKey(i),
                      child: const SizedBox(width: 60, height: 22),
                    )
                  else
                    GlassBarItem(
                      key: ValueKey(i),
                      icon: const SizedBox.square(dimension: 22),
                      semanticLabel: 'Item $i',
                      menuChildren: [GlassMenuItem(title: 'Row $i')],
                    ),
              ],
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    await tester.tap(find.bySemanticsLabel('More'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.settleMotion();
    await tester.tap(find.text('Item 11'));
    await tester.settleMotion();
    expect(find.text('Row 11'), findsOneWidget);

    custom.value = true;
    for (var i = 0; i < 60; i++) {
      await tester.pump(glassPumpStep);
      expect(tester.takeException(), isNull);
    }
    await tester.settleMotion();
    expect(find.text('Row 11'), findsNothing);
    expect(menuLayerMotion(tester)!.layout.elements, isEmpty);
    await tester.tapAt(const Offset(200, 300));
    await tester.settleMotion();
    expect(menuLayerMotion(tester), isNull);
  });
}
