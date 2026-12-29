import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/glass_failure.dart';

Widget _app(Widget child) => GlassTestApp(
  home: Align(
    alignment: Alignment.topCenter,
    child: SizedBox(width: 402, child: child),
  ),
);

Widget _editing(List<Widget> rows, {bool editing = true}) => _app(
  GlassListEditing(
    editing: editing,
    child: GlassListSection(children: rows),
  ),
);

class const _Letter({
  required final String from,
  required final String subject,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [Text(from), Text(subject)],
  );
}

class const _Flagged({required final Widget flag, required final String from})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Row(
    children: [
      flag,
      _Letter(from: from, subject: 'Tickets'),
    ],
  );
}

class const _Flag() extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      const Icon(IconData(0xe000, fontFamily: 'X'));
}

void main() {
  testWidgets('a row whose title holds a text in a role is found by it', (
    tester,
  ) async {
    await tester.pumpWidget(
      const GlassTestApp(
        home: GlassListSection(
          children: [
            GlassListRow(
              title: Row(
                children: [
                  Expanded(
                    child: GlassDefaultTextStyle(
                      role: GlassTextRole.headline,
                      child: Text('Noor'),
                    ),
                  ),
                  Text('9:13'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    expect(find.glassListRow('Noor'), findsOneWidget);
  });

  testWidgets("a row whose words are in a widget of the app's own is found by "
      'the first of them', (tester) async {
    await tester.pumpWidget(
      const GlassTestApp(
        home: GlassListSection(
          children: [
            GlassListRow(
              leading: Text('A'),
              detail: Text('Unread'),
              child: _Letter(from: 'Noor', subject: 'Tickets'),
            ),
            GlassListRow(
              title: _Letter(from: 'Ines', subject: 'Tickets'),
            ),
          ],
        ),
      ),
    );
    expect(find.glassListRow('Noor'), findsOneWidget);
    expect(find.glassListRow('Ines'), findsOneWidget);
    for (final other in ['A', 'Unread', 'Tickets']) {
      expect(find.glassListRow(other), findsNothing);
    }
  });

  testWidgets("a row is found by its words behind an icon in the app's own "
      'widget, or by what the icon reads', (tester) async {
    await tester.pumpWidget(
      const GlassTestApp(
        home: GlassListSection(
          children: [
            GlassListRow(
              child: _Flagged(
                flag: Icon(IconData(0xe000, fontFamily: 'X')),
                from: 'Noor',
              ),
            ),
            GlassListRow(
              title: _Flagged(flag: _Flag(), from: 'Ines'),
            ),
            GlassListRow(
              child: _Flagged(
                flag: Icon(
                  IconData(0xe000, fontFamily: 'X'),
                  semanticLabel: 'Flagged',
                ),
                from: 'Omar',
              ),
            ),
          ],
        ),
      ),
    );
    expect(find.glassListRow('Noor'), findsOneWidget);
    expect(find.glassListRow('Ines'), findsOneWidget);
    expect(find.glassListRow('Flagged'), findsOneWidget);
    expect(find.glassListRow('Omar'), findsNothing);
  });

  testWidgets('deleteGlassRow taps the minus, then the Delete action it '
      'opens, found by the row or by its title', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(
      _editing([
        for (final title in ['One', 'Two'])
          GlassListRow(
            title: Text(title),
            onPressed: () => log.add('pressed $title'),
            accessories: [
              GlassListAccessory.delete(onPressed: () => log.add(title)),
            ],
          ),
      ]),
    );
    await tester.deleteGlassRow(find.glassListRow('One'));
    expect(log, ['One']);
    await tester.deleteGlassRow(find.text('Two'));
    expect(log, ['One', 'Two']);
  });

  testWidgets('deleteGlassRow fails on a row with no minus showing', (
    tester,
  ) async {
    await tester.pumpWidget(
      _editing(editing: false, [
        GlassListRow(
          title: const Text('One'),
          accessories: [GlassListAccessory.delete(onPressed: () {})],
        ),
      ]),
    );
    await expectLater(
      tester.deleteGlassRow(find.glassListRow('One')),
      throwsGlassFailure('The row shows no delete control'),
    );
  });

  testWidgets('insertGlassRow taps the plus', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(
      _editing([
        GlassListRow(
          title: const Text('One'),
          onPressed: () => log.add('pressed'),
          accessories: [
            GlassListAccessory.insert(onPressed: () => log.add('inserted')),
          ],
        ),
      ]),
    );
    await tester.insertGlassRow(find.text('One'));
    expect(log, ['inserted']);
  });

  testWidgets('selectGlassRow selects a row of a selecting list, and fails '
      'where the list does not select', (tester) async {
    final selection = GlassListSelectionController<String>();
    addTearDown(selection.dispose);
    Widget list({required bool selects}) => _app(
      GlassListEditing<String>(
        editing: true,
        selection: selects ? selection : null,
        child: const GlassListSection(
          children: [
            GlassListRow(title: Text('A'), id: 'a'),
            GlassListRow(title: Text('B'), id: 'b'),
          ],
        ),
      ),
    );
    await tester.pumpWidget(list(selects: true));
    await tester.selectGlassRow(find.glassListRow('b'));
    expect(selection.value, {'b'});
    await tester.selectGlassRow(find.text('A'));
    expect(selection.value, {'a', 'b'});
    await tester.pumpWidget(list(selects: false));
    await expectLater(
      tester.selectGlassRow(find.glassListRow('a')),
      throwsGlassFailure("The row's list does not edit and select"),
    );
  });

  testWidgets('reorderGlassRow drags a row by its reorder control', (
    tester,
  ) async {
    final ids = ['One', 'Two', 'Three', 'Four'];
    final moves = <(int, int)>[];
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => GlassListEditing(
            editing: true,
            child: CustomScrollView(
              slivers: [
                GlassSliverListSection(
                  ids: [...ids],
                  itemCount: ids.length,
                  onReorderItem: (from, to) {
                    moves.add((from, to));
                    setState(() => ids.insert(to, ids.removeAt(from)));
                  },
                  itemBuilder: (context, i) => GlassListRow(
                    title: Text(ids[i]),
                    accessories: const [GlassListAccessory.reorder()],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final height = tester.getSize(find.glassListRow('One')).height;
    await tester.reorderGlassRow(find.glassListRow('One'), height * 2);
    expect(moves, [(0, 2)]);
    expect(ids, ['Two', 'Three', 'One', 'Four']);
    await tester.reorderGlassRow(find.text('Four'), -height * 3);
    expect(ids, ['Four', 'Two', 'Three', 'One']);
  });

  testWidgets('reorderGlassRow fails where the list does not reorder', (
    tester,
  ) async {
    await tester.pumpWidget(
      _editing(const [
        GlassListRow(
          title: Text('One'),
          accessories: [GlassListAccessory.reorder()],
        ),
      ]),
    );
    await expectLater(
      tester.reorderGlassRow(find.glassListRow('One'), 40),
      throwsGlassFailure('The row shows no reorder control that drags'),
    );
  });

  testWidgets('toggleGlassOutlineRow expands and collapses an outline row; '
      'tapGlassRowDetail refuses it', (tester) async {
    var expanded = false;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) => GlassListSection(
            children: [
              GlassListRow(
                title: const Text('Folder'),
                expanded: expanded,
                accessories: [
                  GlassListAccessory.outlineDisclosure(
                    onPressed: () => setState(() => expanded = !expanded),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.toggleGlassOutlineRow(find.glassListRow('Folder'));
    expect(expanded, isTrue);
    await tester.toggleGlassOutlineRow(find.text('Folder'));
    expect(expanded, isFalse);
    await expectLater(
      tester.tapGlassRowDetail(find.glassListRow('Folder')),
      throwsGlassFailure('The row shows an outline chevron'),
    );
  });

  testWidgets('tapGlassRowDetail taps the info button, by its own label too, '
      'not the row', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(
      _app(
        GlassListSection(
          children: [
            GlassListRow(
              title: const Text('Wi-Fi'),
              onPressed: () => log.add('row'),
              accessories: [
                GlassListAccessory.detail(onPressed: () => log.add('wifi')),
              ],
            ),
            GlassListRow(
              title: const Text('Home'),
              accessories: [
                GlassListAccessory.detail(
                  onPressed: () => log.add('home'),
                  semanticLabel: 'About Home',
                ),
              ],
            ),
          ],
        ),
      ),
    );
    await tester.tapGlassRowDetail(find.glassListRow('Wi-Fi'));
    await tester.tapGlassRowDetail(find.text('Home'));
    expect(log, ['wifi', 'home']);
  });

  testWidgets('swipeGlassRow opens the side it names, and '
      'closeGlassSwipeActions closes it without pressing the row, in either '
      'reading direction', (tester) async {
    final log = <String>[];
    final controller = GlassSwipeActionsController();
    addTearDown(controller.dispose);
    Widget list(TextDirection direction) => _app(
      Directionality(
        textDirection: direction,
        child: GlassListSection(
          children: [
            GlassSwipeActions(
              controller: controller,
              leading: [GlassSwipeAction(title: 'Pin', onPressed: () {})],
              trailing: [
                GlassSwipeAction(title: 'Flag', onPressed: () {}),
                GlassSwipeAction(title: 'Mute', onPressed: () {}),
                GlassSwipeAction(title: 'Move', onPressed: () {}),
              ],
              child: GlassListRow(
                title: const Text('Fern'),
                onPressed: () => log.add('pressed'),
              ),
            ),
          ],
        ),
      ),
    );
    for (final direction in TextDirection.values) {
      await tester.pumpWidget(list(direction));
      for (final side in GlassSwipeSide.values) {
        await tester.swipeGlassRow(find.text('Fern'), side: side);
        expect(controller.openSide, side, reason: '$direction');
        await tester.closeGlassSwipeActions(find.text('Fern'));
        expect(controller.openSide, isNull);
      }
    }
    expect(log, isEmpty);
  });

  testWidgets('swipeGlassRow opens a row whose actions are wide on a page '
      'that has settled', (tester) async {
    final controller = GlassSwipeActionsController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        Center(
          child: SizedBox(
            width: 320,
            child: GlassListSection(
              children: [
                GlassSwipeActions(
                  controller: controller,
                  trailing: [
                    GlassSwipeAction(title: 'Delete', onPressed: () {}),
                    GlassSwipeAction(title: 'Archive', onPressed: () {}),
                  ],
                  child: const GlassListRow(title: Text('Fern')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    await tester.swipeGlassRow(find.text('Fern'));
    expect(controller.openSide, GlassSwipeSide.trailing);
  });

  testWidgets('closeGlassSwipeActions closes the Delete action a minus '
      'opened, and fails on a closed row', (tester) async {
    await tester.pumpWidget(
      _editing([
        GlassListRow(
          title: const Text('One'),
          accessories: [GlassListAccessory.delete(onPressed: () {})],
        ),
      ]),
    );
    final semantics = tester.ensureSemantics();
    await tester.tap(find.bySemanticsLabel('Delete, One'));
    semantics.dispose();
    await tester.settleMotion();
    expect(find.text('Delete').hitTestable(), findsOneWidget);
    await tester.closeGlassSwipeActions(find.glassListRow('One'));
    expect(find.text('Delete').hitTestable(), findsNothing);
    await expectLater(
      tester.closeGlassSwipeActions(find.glassListRow('One')),
      throwsGlassFailure('The row is not open on its swipe actions'),
    );
  });
  testWidgets('pickGlassIndexTitle touches the title on the strip and waits '
      'for the list to land on its section; a title the index lacks fails', (
    tester,
  ) async {
    final picked = <int>[];
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      _app(
        GlassSectionIndex(
          titles: const ['A', 'B', 'C', 'D', 'E'],
          onSelected: picked.add,
          child: CustomScrollView(
            controller: scroll,
            slivers: [
              for (final title in ['A', 'B', 'C', 'D', 'E'])
                GlassSectionIndexTarget(
                  sliver: SliverMainAxisGroup(
                    slivers: [
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: 28,
                          child: Text('Section $title'),
                        ),
                      ),
                      SliverList.builder(
                        itemCount: 8,
                        itemBuilder: (context, row) => SizedBox(
                          height: 44,
                          child: Text('Row $title$row'),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    await tester.pickGlassIndexTitle(find.byType(GlassSectionIndex), 'D');
    expect(picked, [3]);
    expect(tester.getTopLeft(find.text('Section D')).dy, 0);
    await tester.pickGlassIndexTitle(find.byType(GlassSectionIndex), 'B');
    expect(picked, [3, 1]);
    expect(tester.getTopLeft(find.text('Section B')).dy, 0);
    await expectLater(
      tester.pickGlassIndexTitle(find.byType(GlassSectionIndex), 'Z'),
      throwsGlassFailure('The index has no title "Z"'),
    );
    expect(picked, [3, 1]);
  });

  testWidgets('pickGlassSwipeAction opens a row and taps its action', (
    tester,
  ) async {
    final actions = <String>[];
    await tester.pumpWidget(
      _app(
        GlassListSection(
          children: [
            GlassSwipeActions(
              trailing: [
                GlassSwipeAction(
                  title: 'Flag',
                  onPressed: () => actions.add('flag'),
                ),
              ],
              child: const GlassListRow(title: Text('Fern')),
            ),
          ],
        ),
      ),
    );
    await tester.pickGlassSwipeAction(find.text('Fern'), 'Flag');
    expect(actions, ['flag']);
  });

  testWidgets("an app's own row widget names the row it builds, to swipe, to "
      'pick from and to lift; one that builds several names none', (
    tester,
  ) async {
    final told = <String>[];
    await tester.pumpWidget(
      _app(
        Column(
          key: const ValueKey('all'),
          children: [
            _LetterRow('Ada', told.add),
            _LetterRow('Bo', told.add),
            MotionDropTarget<String>(
              onDrop: (drop) => told.add('drop ${drop.items.single}'),
              child: const SizedBox(height: 60, child: Text('Folder')),
            ),
          ],
        ),
      ),
    );
    final bo = find.byType(_LetterRow).last;
    await tester.pickGlassSwipeAction(bo, 'Flag');
    expect(told, ['flag Bo']);
    await tester.dragGlassItem(bo, onto: find.text('Folder'));
    expect(told, ['flag Bo', 'drop Bo']);
    await expectLater(
      () => tester.swipeGlassRow(find.byKey(const ValueKey('all'))),
      throwsGlassFailure(
        'An action takes one widget that is, holds or lies in a '
        'GlassSwipeActions',
      ),
    );
  });

  testWidgets('pickGlassSwipeAction opens a row of a raw core and taps its '
      'action', (tester) async {
    final actions = <int>[];
    await tester.pumpWidget(
      _app(
        RawGlassSwipeActions(
          trailing: [
            GlassSwipeAction(title: 'Pin', onPressed: () => actions.add(0)),
          ],
          actionBuilder: (context, details) =>
              const SizedBox(width: 80, child: Text('Pin')),
          child: const SizedBox(
            width: double.infinity,
            height: 44,
            child: Text('Fern'),
          ),
        ),
      ),
    );
    await tester.pickGlassSwipeAction(find.text('Fern'), 'Pin');
    expect(actions, [0]);
  });

  testWidgets('pickGlassSwipeAction opens a row whose actions take most of '
      'it, as a quick finger does', (tester) async {
    final actions = <String>[];
    await tester.pumpWidget(
      GlassTestApp(
        home: Center(
          child: SizedBox(
            width: 360,
            child: GlassListSection(
              children: [
                GlassSwipeActions(
                  trailing: [
                    for (final title in ['Alpha1', 'Bravo2', 'Charl3'])
                      GlassSwipeAction(
                        title: title,
                        onPressed: () => actions.add(title),
                      ),
                  ],
                  child: const GlassListRow(title: Text('Fern')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pickGlassSwipeAction(find.text('Fern'), 'Charl3');
    expect(actions, ['Charl3']);
  });
}

class const _LetterRow(final String from, final ValueChanged<String> tell)
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) => MotionDragSource<String>(
    item: from,
    child: GlassSwipeActions(
      trailing: [
        GlassSwipeAction(title: 'Flag', onPressed: () => tell('flag $from')),
      ],
      child: GlassListRow(title: Text(from)),
    ),
  );
}
