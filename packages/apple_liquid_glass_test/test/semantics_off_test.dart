import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _navigator = GlobalKey<NavigatorState>();

BuildContext get _context => _navigator.currentContext!;

Future<void> _pump(WidgetTester tester, Widget child) async {
  GlassTestWindows.iPhone.apply(tester);
  await tester.pumpWidget(
    GlassTestApp(
      navigatorKey: _navigator,
      home: Center(child: SizedBox(width: 370, child: child)),
    ),
  );
}

/// The actions that find what they act on by what a screen reader reads, in
/// tests that run without semantics (`semanticsEnabled: false`).
void main() {
  void test(String name, WidgetTesterCallback body) => testWidgets(
    '$name acts in a test without semantics, and leaves them off',
    semanticsEnabled: false,
    (tester) async {
      await body(tester);
      expect(tester.binding.semanticsEnabled, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  test('selectGlassSegment', (tester) async {
    final calls = <int>[];
    await _pump(
      tester,
      GlassSegmentedControl<int>(
        groupValue: 0,
        segments: const [
          GlassSegment(value: 0, label: Text('List')),
          GlassSegment(value: 1, label: Text('Grid')),
        ],
        onChanged: calls.add,
      ),
    );
    await tester.selectGlassSegment(
      find.byType(GlassSegmentedControl<int>),
      1,
    );
    expect(calls, [1]);
  });

  test('selectGlassDate', (tester) async {
    final calls = <DateTime>[];
    await _pump(
      tester,
      GlassDatePicker(value: DateTime(2026, 10, 14), onChanged: calls.add),
    );
    await tester.selectGlassDate(
      find.byType(GlassDatePicker),
      DateTime(2026, 11, 3),
    );
    expect(calls, [DateTime(2026, 11, 3)]);
  });

  test('clearGlassField', (tester) async {
    final field = TextEditingController(text: 'fern');
    addTearDown(field.dispose);
    await _pump(tester, GlassSearchField(controller: field));
    await tester.clearGlassField(find.byType(GlassSearchField));
    expect(field.text, isEmpty);
  });

  test('deleteGlassRow, insertGlassRow, tapGlassRowDetail', (tester) async {
    final calls = <String>[];
    Widget row(String title, GlassListAccessory accessory) =>
        GlassListRow(title: Text(title), accessories: [accessory]);
    Widget list({required bool editing}) => GlassListEditing(
      editing: editing,
      child: GlassListSection(
        children: [
          row(
            'Moss',
            GlassListAccessory.delete(onPressed: () => calls.add('delete')),
          ),
          row(
            'Fern',
            GlassListAccessory.insert(onPressed: () => calls.add('insert')),
          ),
          row(
            'Ivy',
            GlassListAccessory.detail(onPressed: () => calls.add('detail')),
          ),
        ],
      ),
    );
    await _pump(tester, list(editing: true));
    await tester.deleteGlassRow(find.text('Moss'));
    await tester.insertGlassRow(find.text('Fern'));
    await _pump(tester, list(editing: false));
    await tester.settleMotion();
    await tester.tapGlassRowDetail(find.text('Ivy'));
    expect(calls, ['delete', 'insert', 'detail']);
  });

  test('pickGlassMenuItem, pickGlassContextMenuItem and '
      'holdAndSlideGlassMenu', (tester) async {
    final calls = <String>[];
    await _pump(
      tester,
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GlassMenuAnchor(
            menuChildren: [
              GlassSubmenu(
                title: 'Sort',
                children: [
                  GlassMenuItem(
                    title: 'By name',
                    onPressed: () => calls.add('name'),
                  ),
                ],
              ),
            ],
            builder: (context, menu, _) =>
                GlassButton(onPressed: menu.open, child: const Text('View')),
          ),
          const SizedBox(height: 40),
          GlassContextMenu(
            menuChildren: [
              GlassMenuItem(title: 'Copy', onPressed: () => calls.add('copy')),
            ],
            child: const SizedBox(width: 90, height: 60, child: Text('Photo')),
          ),
        ],
      ),
    );
    await tester.pickGlassMenuItem(
      find.text('View'),
      'By name',
      submenus: ['Sort'],
    );
    await tester.holdAndSlideGlassMenu(
      find.text('View'),
      'By name',
      submenus: ['Sort'],
    );
    await tester.pickGlassContextMenuItem(find.text('Photo'), 'Copy');
    expect(calls, ['name', 'name', 'copy']);
  });

  test('pickGlassAlertAction and dismissGlassPresentation', (tester) async {
    await _pump(tester, const SizedBox.expand());
    final alert = showGlassAlert(
      context: _context,
      title: const Text('Delete it?'),
      actions: const [GlassAlertAction(value: 'Delete', child: Text('Delete'))],
    );
    await tester.settleMotion();
    await tester.pickGlassAlertAction('Delete');
    expect(await alert, isNotNull);
    final sheet = showGlassSheet<void>(
      context: _context,
      builder: (context) => const Text('Filters'),
    );
    await tester.settleMotion();
    await tester.dismissGlassPresentation();
    expect(find.text('Filters'), findsNothing);
    await sheet;
  });

  test('selectGlassSheetDetent and dragGlassSheet', (tester) async {
    final sheet = GlassSheetController();
    addTearDown(sheet.dispose);
    await _pump(tester, const SizedBox.expand());
    final closed = showGlassSheet<void>(
      context: _context,
      controller: sheet,
      detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
      builder: (context) => const Text('Filters'),
    );
    await tester.settleMotion();
    await tester.selectGlassSheetDetent(
      find.text('Filters'),
      GlassSheetDetent.large,
    );
    expect(sheet.detent, GlassSheetDetent.large);
    await tester.dragGlassSheet(find.text('Filters'), 300);
    expect(sheet.detent, GlassSheetDetent.medium);
    await tester.dragGlassSheetAway(find.text('Filters'));
    await closed;
  });

  test('selectGlassTab, toggleGlassSidebar', (tester) async {
    GlassTestWindows.iPadFull.apply(tester);
    await tester.pumpWidget(
      GlassTestApp(
        home: GlassTabScaffold(
          layout: GlassTabLayoutPolicy.custom(
            (environment, size) => const GlassTabLayout.sidebar(),
          ),
          tabs: [
            for (final name in ['Beds', 'Plants'])
              GlassTab(
                id: name,
                icon: const SizedBox.square(dimension: 24),
                label: Text(name),
                builder: (context) => Text('$name page'),
              ),
          ],
        ),
      ),
    );
    await tester.settleMotion();
    await tester.toggleGlassSidebar();
    await tester.selectGlassTab('Plants');
    expect(find.text('Plants page'), findsOneWidget);
  });

  test('pickGlassIndexTitle', (tester) async {
    final picked = <int>[];
    await _pump(
      tester,
      SizedBox(
        height: 400,
        child: GlassSectionIndex(
          titles: const ['A', 'B', 'C'],
          onSelected: picked.add,
          child: const SizedBox.expand(),
        ),
      ),
    );
    await tester.pickGlassIndexTitle(find.byType(GlassSectionIndex), 'B');
    expect(picked, [1]);
  });
}
