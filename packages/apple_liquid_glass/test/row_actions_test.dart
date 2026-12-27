// The actions of a held menu and of swipe actions around a control, as a
// screen reader finds them: on a node with a name, which it stops at.

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final log = <String>[];
  setUp(log.clear);

  Widget menu(Widget child) => GlassContextMenu(
    menuChildren: [
      GlassMenuItem(title: 'Water', onPressed: () => log.add('Water')),
    ],
    child: child,
  );
  Widget swipe(Widget child) => GlassSwipeActions(
    trailing: [
      GlassSwipeAction(title: 'Delete', onPressed: () => log.add('Delete')),
    ],
    child: child,
  );
  final around = <String, (Widget Function(Widget), List<String>)>{
    'a held menu': (menu, ['Water']),
    'swipe actions': (swipe, ['Delete']),
    'both': ((child) => menu(swipe(child)), ['Water', 'Delete']),
  };
  Widget button(String label) =>
      GlassButton(onPressed: () => log.add(label), child: Text(label));
  // What each reads as, one name per node that offers the actions.
  final controls = <String, (Widget, Set<String>)>{
    'a button': (button('Fern'), {'Fern'}),
    'a switch': (
      GlassSwitch(value: true, semanticLabel: 'Lamp', onChanged: (_) {}),
      {'Lamp'},
    ),
    'a slider': (
      GlassSlider(value: 0.5, semanticLabel: 'Light', onChanged: (_) {}),
      {'Light'},
    ),
    'a stepper': (
      GlassStepper(value: 1, semanticLabel: 'Pots', onChanged: (_) {}),
      {'Pots'},
    ),
    'a segmented control': (
      GlassSegmentedControl<int>(
        segments: const [
          GlassSegment(value: 0, label: Text('Day')),
          GlassSegment(value: 1, label: Text('Week')),
        ],
        value: 0,
        onChanged: (_) {},
      ),
      {'Day', 'Week'},
    ),
    'a tab bar': (
      GlassTabBar(
        destinations: const [
          GlassTabDestination(
            icon: SizedBox.square(dimension: 24),
            label: Text('Home'),
          ),
          GlassTabDestination(
            icon: SizedBox.square(dimension: 24),
            label: Text('Shop'),
          ),
        ],
        selectedIndex: 0,
        onDestinationSelected: (_) {},
      ),
      {'Home', 'Shop'},
    ),
    'a page control': (
      GlassPageControl(
        count: 5,
        page: 1,
        semanticLabel: 'Pages',
        onChanged: (_) {},
      ),
      {'Pages'},
    ),
    'a time picker': (
      GlassTimePicker(value: DateTime(2026, 11, 27, 10, 30), onChanged: (_) {}),
      {'Hour', 'Minute', 'AM/PM'},
    ),
    'a compact date picker': (
      GlassCompactDatePicker(
        value: DateTime(2026, 11, 27),
        onChanged: (_) {},
      ),
      {'Nov 27, 2026'},
    ),
    'a search field': (const GlassSearchField(), {'Search'}),
    'two buttons': (
      Row(children: [button('Fern'), button('Moss')]),
      {'Fern', 'Moss'},
    ),
    'a text beside a button': (
      Row(children: [const Text('Fern'), button('Buy')]),
      {'Fern', 'Buy'},
    ),
    'a text': (const Text('Fern'), {'Fern'}),
    'a toolbar': (
      GlassToolbar(
        items: [
          GlassBarItem(label: const Text('Reply'), onPressed: () {}),
          GlassBarItem(
            icon: const SizedBox.square(dimension: 24),
            semanticLabel: 'Archive',
            menuChildren: [GlassMenuItem(title: 'All', onPressed: () {})],
          ),
        ],
      ),
      {'Reply', 'Archive'},
    ),
    'a navigation bar': (
      GlassNavigationBar(
        title: const Text('Trip'),
        trailing: [GlassBarItem(label: const Text('Edit'), onPressed: () {})],
      ),
      {'Trip', 'Edit'},
    ),
    'a bar with a large title': (
      const GlassNavigationBar(largeTitle: Text('Trips')),
      {'Trips'},
    ),
    'a bar with a title alone': (
      const GlassNavigationBar(title: Text('Trip')),
      {'Trip'},
    ),
  };

  for (final MapEntry(key: place, value: (wrap, actions)) in around.entries) {
    for (final MapEntry(key: name, value: (child, names)) in controls.entries) {
      testWidgets('$name in $place offers its actions by name', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xFF000000),
            builder: (context, _) => GlassTestScope(
              child: Center(child: SizedBox(width: 300, child: wrap(child))),
            ),
          ),
        );
        final offering = [
          for (final node in _nodes(tester))
            if (node.getSemanticsData().customSemanticsActionIds case final ids?
                when ids.isNotEmpty)
              node,
        ];
        expect({
          for (final node in offering) node.getSemanticsData().label,
        }, names);
        expect(offering, hasLength(names.length));
        for (final node in offering) {
          final data = node.getSemanticsData();
          final ids = {
            for (final id in data.customSemanticsActionIds!)
              CustomSemanticsAction.getAction(id)!.label!: id,
          };
          expect(ids.keys, actions);
          expect(
            data.hasAction(SemanticsAction.longPress),
            actions.contains('Water'),
          );
          log.clear();
          for (final id in ids.values) {
            node.owner!.performAction(
              node.id,
              SemanticsAction.customAction,
              id,
            );
          }
          await tester.settleMotion();
          expect(log, actions);
        }
        semantics.dispose();
      });
    }
  }

  Future<SemanticsNode> pumpNamed(
    WidgetTester tester,
    String name,
    Widget child,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(GlassTestApp(home: Center(child: child)));
    await tester.settleMotion();
    return _nodes(tester).singleWhere((node) => node.label == name);
  }

  testWidgets('something that is dragged has the long press of the menu around '
      'it, one with no command to offer too', (tester) async {
    final semantics = tester.ensureSemantics();
    for (final card in [
      const Text('Fern'),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [const Text('Fern'), button('Buy')],
      ),
    ]) {
      final fern = await pumpNamed(
        tester,
        'Fern',
        GlassContextMenu(
          key: UniqueKey(),
          menuChildren: const [GlassMenuItem(title: 'Water')],
          child: MotionDragSource<String>(item: 'fern', child: card),
        ),
      );
      expect(
        fern.getSemanticsData().hasAction(SemanticsAction.longPress),
        isTrue,
      );
      fern.owner!.performAction(fern.id, SemanticsAction.longPress);
      await tester.settleMotion();
      expect(find.text('Water'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
    semantics.dispose();
  });

  testWidgets('a text with a long press of its own keeps it in a held menu, '
      'and has the commands of the menu', (tester) async {
    final semantics = tester.ensureSemantics();
    final fern = await pumpNamed(
      tester,
      'Fern',
      menu(
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              onLongPress: () => log.add('copied'),
              child: const Text('Fern'),
            ),
            button('Buy'),
          ],
        ),
      ),
    );
    fern.owner!.performAction(fern.id, SemanticsAction.longPress);
    await tester.settleMotion();
    expect(log, ['copied']);
    expect(find.text('Water'), findsNothing);
    fern.owner!.performAction(
      fern.id,
      SemanticsAction.customAction,
      fern.getSemanticsData().customSemanticsActionIds!.single,
    );
    await tester.settleMotion();
    expect(log, ['copied', 'Water']);
    semantics.dispose();
  });
}

List<SemanticsNode> _nodes(WidgetTester tester) {
  final nodes = <SemanticsNode>[];
  bool visit(SemanticsNode node) {
    nodes.add(node);
    node.visitChildren(visit);
    return true;
  }

  visit(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return nodes;
}
