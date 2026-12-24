import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/list_host.dart';
import 'support/painted_fills.dart';

/// The rows of [ids] that draw the separator below them.
List<String> _separated(WidgetTester tester, List<String> ids) => [
  for (final id in ids)
    if (paintedFills(
      tester.renderObject(
        find.ancestor(of: find.text(id), matching: find.byType(GlassListRow)),
      ),
      GlassColors.separator.color,
    ).isNotEmpty)
      id,
];

void main() {
  testWidgets('a row that moves to another section while it is open takes its '
      'separators along', (tester) async {
    final controller = GlassSwipeActionsController();
    addTearDown(controller.dispose);
    final open = GlobalKey();
    Widget section(List<String> ids) => GlassListSection(
      children: [
        for (final id in ids)
          GlassSwipeActions(
            key: id == 'open' ? open : ValueKey(id),
            controller: id == 'open' ? controller : null,
            trailing: [GlassSwipeAction(title: 'Move', onPressed: () {})],
            child: GlassListRow(title: Text(id)),
          ),
      ],
    );
    Widget list(List<String> one, List<String> two) => listHost(
      SizedBox(
        height: 600,
        child: ListView(children: [section(one), section(two)]),
      ),
    );
    const ids = ['a', 'open', 'b', 'c', 'd', 'e'];
    await tester.pumpWidget(list(['a', 'open', 'b', 'c'], ['d', 'e']));
    controller.open();
    await tester.settleMotion();
    expect(_separated(tester, ids), ['b', 'd']);
    await tester.pumpWidget(list(['a', 'b', 'c'], ['d', 'open', 'e']));
    await tester.settleMotion();
    expect(controller.openSide, GlassSwipeSide.trailing);
    expect(_separated(tester, ids), ['a', 'b']);
  });

  for (final sliver in [false, true]) {
    final where = sliver ? 'sliver' : 'box';

    Widget list(
      List<String> ids, {
      Map<String, GlassSwipeActionsController> controllers = const {},
      ValueChanged<String>? onDelete,
    }) {
      Widget row(String id) => GlassSwipeActions(
        key: ValueKey(id),
        controller: controllers[id],
        trailing: [
          GlassSwipeAction(
            title: 'Delete $id',
            destructive: true,
            onPressed: () => onDelete?.call(id),
          ),
        ],
        child: GlassListRow(title: Text(id)),
      );
      return listHost(
        SizedBox(
          height: 600,
          child: CustomScrollView(
            slivers: [
              if (sliver)
                GlassSliverListSection(
                  ids: ids,
                  itemCount: ids.length,
                  itemBuilder: (context, i) => row(ids[i]),
                )
              else
                SliverToBoxAdapter(
                  child: GlassListSection(
                    ids: ids,
                    children: [for (final id in ids) row(id)],
                  ),
                ),
            ],
          ),
        ),
      );
    }

    testWidgets('the separators above and below a swiped row of a $where '
        'section hide, until it starts home', (tester) async {
      const ids = ['a', 'b', 'c', 'd', 'e'];
      const more = ['new', ...ids];
      final controllers = {
        for (final id in more) id: GlassSwipeActionsController(),
      };
      for (final controller in controllers.values) {
        addTearDown(controller.dispose);
      }
      await tester.pumpWidget(list(ids, controllers: controllers));
      expect(_separated(tester, ids), ['a', 'b', 'c', 'd']);

      final finger = await tester.startGesture(
        tester.getCenter(find.text('b')),
      );
      await finger.moveBy(const Offset(-26, 0));
      await tester.pump(glassPumpStep);
      expect(_separated(tester, ids), ['c', 'd']);
      await finger.up();
      await tester.settleMotion();
      expect(_separated(tester, ids), ['a', 'b', 'c', 'd']);

      controllers['b']!.open();
      await tester.settleMotion();
      expect(_separated(tester, ids), ['c', 'd']);
      // A row put in above it moves it down, and its lines with it.
      await tester.pumpWidget(list(more, controllers: controllers));
      await tester.settleMotion();
      expect(controllers['b']!.openSide, GlassSwipeSide.trailing);
      expect(_separated(tester, more), ['new', 'c', 'd']);

      // Another row that opens takes them over as this one goes home.
      controllers['d']!.open();
      await tester.pump();
      await tester.pump(glassPumpStep);
      expect(_separated(tester, more), ['new', 'a', 'b']);
      await tester.settleMotion();
      controllers['d']!.close();
      await tester.pump();
      expect(_separated(tester, more), ['new', 'a', 'b', 'c', 'd']);

      // The first row has none above it, the last none below.
      controllers['new']!.open();
      await tester.settleMotion();
      expect(_separated(tester, more), ['a', 'b', 'c', 'd']);
    });

    testWidgets('a row that leaves a $where section swiped hides its own '
        'separator and the one above it, not that of the row after it', (
      tester,
    ) async {
      final ids = ValueNotifier(['a', 'b', 'c', 'd']);
      final b = GlassSwipeActionsController();
      addTearDown(ids.dispose);
      addTearDown(b.dispose);
      await tester.pumpWidget(
        ValueListenableBuilder(
          valueListenable: ids,
          builder: (context, shown, _) => list(
            shown,
            controllers: {'b': b},
            onDelete: (id) => withSpring(
              const Spring.response(0.5),
              () => ids.value = [
                for (final other in ids.value)
                  if (other != id) other,
              ],
            ),
          ),
        ),
      );
      b.open();
      await tester.settleMotion();
      await tester.tap(find.text('Delete b'));
      for (var i = 0; i < 5; i++) {
        await tester.pump(glassPumpStep);
        expect(_separated(tester, ['a', 'b', 'c']), ['c']);
      }
      await tester.settleMotion();
      expect(find.text('b'), findsNothing);
      expect(_separated(tester, ids.value), ['a', 'c']);
    });
  }
}
