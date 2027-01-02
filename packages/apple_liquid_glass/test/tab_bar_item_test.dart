import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _glyph = SizedBox.square(dimension: 24);

const _tabs = [
  GlassTabDestination(id: 'home', icon: _glyph, label: Text('Home')),
  GlassTabDestination(
    id: 'dunes',
    icon: _glyph,
    label: Text('Dunes'),
    sidebarOnly: true,
  ),
  GlassTabDestination(
    id: 'inbox',
    icon: _glyph,
    label: Text('Inbox'),
    badge: GlassBadge.count(3),
  ),
  GlassTabDestination(
    id: 'me',
    icon: _glyph,
    label: Text('Me'),
    prominent: true,
  ),
];

class const _Host({
  final GlassTabBarItemBuilder? itemBuilder,
  final int start = 0,
}) extends StatefulWidget {
  @override
  State<_Host> createState() => _HostState();
}

class _HostState() extends State<_Host> {
  late int selected = widget.start;

  void select(int index) => setState(() => selected = index);

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.bottomCenter,
    child: GlassTabBar(
      destinations: _tabs,
      selectedIndex: selected,
      onDestinationSelected: select,
      style: GlassTabBarStyle(itemBuilder: widget.itemBuilder),
    ),
  );
}

Future<_HostState> _pump(
  WidgetTester tester,
  Widget host, {
  Size size = const Size(402, 874),
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(GlassTestApp(home: host));
  await tester.settleMotion();
  return tester.state(find.byType(_Host));
}

final _menuOfAll = _Host(
  itemBuilder: (context, details) => GlassContextMenu(
    menuChildren: [
      GlassMenuItem(title: 'Mute ${details.destination.id}', onPressed: () {}),
    ],
    child: GlassTabBarItem(details: details),
  ),
);

void main() {
  testWidgets('a tab bar asks for each of its tabs by its place among the '
      'destinations', (tester) async {
    final asked = <(String?, int, bool, bool)>{};
    await _pump(
      tester,
      _Host(
        start: 2,
        itemBuilder: (context, details) {
          asked.add((
            details.destination.id,
            details.index,
            details.isCopy,
            details.states.contains(WidgetState.selected),
          ));
          return GlassTabBarItem(details: details);
        },
      ),
    );
    expect(asked, {
      ('home', 0, false, false),
      ('home', 0, true, true),
      ('inbox', 2, false, false),
      ('inbox', 2, true, true),
      ('me', 3, false, false),
    });
  });

  for (final (name, size) in const [
    ('a compact', Size(402, 874)),
    ('a wide', Size(874, 402)),
  ]) {
    testWidgets('a GlassTabBarItem stands in $name bar as the bar draws it '
        'itself', (tester) async {
      List<Rect> places() => [
        for (final text
            in find
                .descendant(
                  of: find.byType(GlassTabBar),
                  matching: find.byType(Text, skipOffstage: false),
                )
                .evaluate())
          MatrixUtils.transformRect(
            text.renderObject!.getTransformTo(null),
            Offset.zero & text.size!,
          ),
      ];
      await _pump(tester, const _Host(), size: size);
      final stock = places();
      expect(stock, isNotEmpty);
      await _pump(
        tester,
        _Host(
          itemBuilder: (context, details) => GlassTabBarItem(details: details),
        ),
        size: size,
      );
      expect(places(), stock);
    });
  }

  testWidgets('a tab that shows what an app gives it stays a tab of the bar', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final host = await _pump(
      tester,
      _Host(
        itemBuilder: (context, details) => GlassTabBarItem(
          details: details,
          child: SizedBox.square(
            key: details.isCopy ? null : ValueKey(details.destination.id!),
            dimension: 30,
          ),
        ),
      ),
    );
    for (final (index, id) in [(2, 'inbox'), (3, 'me'), (0, 'home')]) {
      await tester.tapAt(tester.getCenter(find.byKey(ValueKey(id))));
      await tester.settleMotion();
      expect(host.selected, index);
    }
    final inbox = find.semantics.byLabel('Inbox').evaluate().single;
    expect(inbox.value, isNotEmpty);
    expect(
      inbox.getSemanticsData().hasAction(SemanticsAction.tap),
      isTrue,
    );
    semantics.dispose();
  });

  testWidgets('a style of one tab lies over the style of the bar', (
    tester,
  ) async {
    const red = Color(0xFFFF0000);
    await _pump(
      tester,
      _Host(
        itemBuilder: (context, details) => GlassTabBarItem(
          details: details,
          style: details.destination.id == 'inbox'
              ? GlassTabBar.styleFrom(foregroundColor: red)
              : null,
        ),
      ),
    );
    Color? colorOf(String label) => (tester.renderObject(
      find.text(label).first,
    ) as RenderParagraph).text.style?.color;
    expect(colorOf('Inbox'), red);
    expect(colorOf('Home'), isNot(red));
  });

  for (final (id, label) in [('inbox', 'Inbox'), ('me', 'Me')]) {
    group('a menu around the tab $id', () {
      testWidgets('opens under a hold, and a tap selects the tab', (
        tester,
      ) async {
        final host = await _pump(tester, _menuOfAll);
        final tab = find
            .byWidgetPredicate(
              (widget) =>
                  widget is GlassTabBarItem &&
                  widget.details.destination.id == id,
            )
            .first;
        final at = tester.getCenter(tab);
        await tester.tapAt(at);
        await tester.settleMotion();
        expect(host.selected, id == 'me' ? 3 : 2);
        expect(find.text('Mute $id'), findsNothing);

        host.select(0);
        await tester.settleMotion();
        await tester.longPressAt(at);
        await tester.settleMotion();
        expect(find.text('Mute $id'), findsOneWidget);
      });

      testWidgets('opens by the context menu key, and is no Tab stop', (
        tester,
      ) async {
        final host = await _pump(tester, _menuOfAll);
        host.select(id == 'me' ? 0 : 2);
        await tester.settleMotion();
        Future<void> key(LogicalKeyboardKey key) async {
          await tester.sendKeyEvent(key);
          await tester.settleMotion();
        }

        await key(LogicalKeyboardKey.tab);
        final bar = primaryFocus;
        if (id == 'me') await key(LogicalKeyboardKey.tab);
        await key(LogicalKeyboardKey.contextMenu);
        expect(find.text('Mute $id'), findsOneWidget);
        await key(LogicalKeyboardKey.escape);
        expect(find.text('Mute $id'), findsNothing);
        await key(LogicalKeyboardKey.tab);
        if (id != 'me') await key(LogicalKeyboardKey.tab);
        expect(primaryFocus, bar);
      });

      testWidgets('is found on the tab by a screen reader', (tester) async {
        final semantics = tester.ensureSemantics();
        await _pump(tester, _menuOfAll);
        final node = find.semantics.byLabel(label).evaluate().single;
        final data = node.getSemanticsData();
        expect(data.hasAction(SemanticsAction.longPress), isTrue);
        expect(
          [
            for (final action in data.customSemanticsActionIds!)
              CustomSemanticsAction.getAction(action)?.label,
          ],
          ['Mute $id'],
        );
        semantics.dispose();
      });
    });
  }
}
