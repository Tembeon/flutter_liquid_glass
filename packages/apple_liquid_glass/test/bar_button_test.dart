import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 16);

Widget _app(Widget page) => MediaQuery(
  data: const MediaQueryData(
    size: Size(402, 874),
    devicePixelRatio: 3,
    padding: EdgeInsets.only(top: 62, bottom: 34),
    viewPadding: EdgeInsets.only(top: 62, bottom: 34),
  ),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: GlassTestScope(
      child: WidgetsApp(
        color: const Color(0xFFFFFFFF),
        pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(
          settings: settings,
          pageBuilder: (context, _, _) => builder(context),
        ),
        home: page,
      ),
    ),
  ),
);

Widget _toolbar(List<GlassBarEntry> items) => _app(
  GlassPageScaffold(
    toolbar: GlassToolbar(items: items),
    child: const SizedBox.expand(),
  ),
);

Future<void> _phone(WidgetTester tester) async {
  tester.view.physicalSize = const Size(402 * 3, 874 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 90; i++) {
    await tester.pump(_frame);
  }
}

// The tint of every glass body the bars draw now.
List<int?> _tints(WidgetTester tester) => [
  for (final element in find.byType(GlassContainer).evaluate())
    for (final frame in [
      ...GlassContainer.debugDrawn(element).unions,
      ...GlassContainer.debugDrawn(element).islands.values,
    ])
      frame.tint?.toARGB32(),
];

void main() {
  testWidgets('a prominent button takes a menu, a badge, a selection and a '
      'tint of its own: its capsule wears the tint, it draws the badge, and a '
      'tap opens its menu', (tester) async {
    await _phone(tester);
    await tester.pumpWidget(
      _toolbar([
        const GlassBarSpacer.flexible(),
        GlassBarItem.prominent(
          icon: const SizedBox(key: Key('add'), width: 22, height: 22),
          semanticLabel: 'Add',
          tint: const Color(0xFFFF2D55),
          selected: true,
          badge: const GlassBadge.count(3),
          menuChildren: [GlassMenuItem(title: 'New entry', onPressed: () {})],
        ),
      ]),
    );
    await _settle(tester);
    expect(_tints(tester), contains(0xFFFF2D55));
    expect(_tints(tester), isNot(contains(0xFF0088FF)));
    expect(find.byType(GlassBadge), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Add'));
    await _settle(tester);
    expect(find.text('New entry'), findsOneWidget);
  });

  testWidgets("screen readers hear a bar button's selection and its badge's "
      'count on the button', (tester) async {
    await _phone(tester);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _toolbar([
        GlassBarItem(
          icon: const SizedBox(width: 22, height: 22),
          semanticLabel: 'Filter',
          selected: true,
          badge: const GlassBadge.count(3),
          onPressed: () {},
        ),
        GlassBarItem(
          icon: const SizedBox(width: 22, height: 22),
          semanticLabel: 'Share',
          onPressed: () {},
        ),
      ]),
    );
    await _settle(tester);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Filter')),
      isSemantics(label: 'Filter', value: '3', isSelected: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Share')),
      isNot(isSemantics(isSelected: true)),
    );
    semantics.dispose();
  });

  testWidgets("a bar button's states controller follows its press, its "
      'selection and its action, and outlives the bar', (tester) async {
    await _phone(tester);
    final states = WidgetStatesController();
    addTearDown(states.dispose);
    Widget bar({bool selected = false, bool enabled = true}) => _toolbar([
      GlassBarItem(
        icon: const SizedBox(key: Key('share'), width: 22, height: 22),
        semanticLabel: 'Share',
        selected: selected,
        statesController: states,
        onPressed: enabled ? () {} : null,
      ),
    ]);
    await tester.pumpWidget(bar());
    await _settle(tester);
    expect(states.value, isEmpty);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('share'))),
    );
    await tester.pump(_frame);
    expect(states.value, {WidgetState.pressed});
    await gesture.up();
    await tester.pump(_frame);
    expect(states.value, isEmpty);
    await tester.pumpWidget(bar(selected: true));
    expect(states.value, {WidgetState.selected});
    await tester.pumpWidget(bar(enabled: false));
    expect(states.value, {WidgetState.disabled});
    await tester.pumpWidget(_app(const SizedBox.expand()));
    await _settle(tester);
    expect(() => states.addListener(() {}), returnsNormally);
    states.value = {WidgetState.hovered};
    await tester.pump(_frame);
    expect(states.value, {WidgetState.hovered});
  });

  testWidgets("a bar button's states controller follows its row in the "
      'overflow menu once it overflows', (tester) async {
    await _phone(tester);
    final states = WidgetStatesController();
    addTearDown(states.dispose);
    await tester.pumpWidget(
      _app(
        GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('Title'),
            trailing: [
              for (var i = 0; i < 8; i++)
                GlassBarItem(
                  icon: SizedBox.square(key: Key('i$i'), dimension: 22),
                  semanticLabel: 'Item $i',
                  statesController: i == 7 ? states : null,
                  onPressed: () {},
                ),
            ],
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await _settle(tester);
    await tester.tap(find.bySemanticsLabel('More'));
    await _settle(tester);
    final row = find.text('Item 7');
    expect(row, findsOneWidget);
    expect(states.value, isEmpty);
    final gesture = await tester.startGesture(tester.getCenter(row));
    for (var i = 0; i < 10; i++) {
      await tester.pump(_frame);
    }
    expect(states.value, {WidgetState.pressed});
    await gesture.up();
    await _settle(tester);
    expect(states.value, isEmpty);
  });

  testWidgets('a bar button takes focus with the node it is given', (
    tester,
  ) async {
    await _phone(tester);
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      _toolbar([
        GlassBarItem(
          label: const Text('Edit'),
          focusNode: node,
          onPressed: () {},
        ),
      ]),
    );
    await _settle(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(node.hasPrimaryFocus, isTrue);
    await tester.pumpWidget(_app(const SizedBox.expand()));
    await _settle(tester);
    expect(() => node.addListener(() {}), returnsNormally);
  });

  testWidgets("an item builder draws a button's content in its place, from "
      "its states and color, and the bar keeps the button's input, menu and "
      'what screen readers hear', (tester) async {
    await _phone(tester);
    final semantics = tester.ensureSemantics();
    final heard = <String, Set<WidgetState>>{};
    var shared = 0;
    await tester.pumpWidget(
      _app(
        GlassPageScaffold(
          toolbar: GlassToolbar(
            style: GlassToolbar.styleFrom(
              foregroundColor: const Color(0xFF00AA00),
            ),
            itemBuilder: (context, details) {
              heard[details.item.semanticLabel!] = details.states;
              return SizedBox.square(
                key: ValueKey('built ${details.item.semanticLabel}'),
                dimension: 30,
                child: ColoredBox(color: details.foregroundColor),
              );
            },
            items: [
              GlassBarItem(
                icon: const SizedBox(key: Key('share'), width: 22, height: 22),
                semanticLabel: 'Share',
                onPressed: () => shared++,
              ),
              GlassBarItem(
                icon: const SizedBox(width: 22, height: 22),
                semanticLabel: 'Sort',
                selected: true,
                menuChildren: [
                  GlassMenuItem(title: 'By date', onPressed: () {}),
                ],
              ),
            ],
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
    await _settle(tester);
    final share = find.byKey(const ValueKey('built Share'));
    expect(find.byKey(const Key('share')), findsNothing);
    expect(tester.getSize(share), const Size(30, 30));
    expect(
      tester
          .widget<ColoredBox>(
            find.descendant(of: share, matching: find.byType(ColoredBox)),
          )
          .color,
      const Color(0xFF00AA00),
    );
    expect(heard['Sort'], {WidgetState.selected});
    final gesture = await tester.startGesture(tester.getCenter(share));
    await tester.pump(_frame);
    expect(heard['Share'], {WidgetState.pressed});
    await gesture.up();
    await _settle(tester);
    expect(shared, 1);
    expect(heard['Share'], isEmpty);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Share')),
      isSemantics(label: 'Share', isButton: true),
    );
    await tester.tap(find.byKey(const ValueKey('built Sort')));
    await _settle(tester);
    expect(find.text('By date'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets("a navigation bar's item builder draws its buttons' content, "
      'and the bar draws its own once the builder goes', (tester) async {
    await _phone(tester);
    Widget page({GlassBarItemBuilder? itemBuilder}) => _app(
      GlassPageScaffold(
        navigationBar: GlassNavigationBar(
          title: const Text('Title'),
          itemBuilder: itemBuilder,
          trailing: [
            GlassBarItem(
              icon: const SizedBox(key: Key('add'), width: 22, height: 22),
              semanticLabel: 'Add',
              onPressed: () {},
            ),
          ],
        ),
        child: const SizedBox.expand(),
      ),
    );
    await tester.pumpWidget(
      page(
        itemBuilder: (context, details) =>
            const SizedBox.square(key: Key('built'), dimension: 26),
      ),
    );
    await _settle(tester);
    expect(find.byKey(const Key('built')), findsOneWidget);
    expect(find.byKey(const Key('add')), findsNothing);
    await tester.pumpWidget(page());
    await _settle(tester);
    expect(find.byKey(const Key('built')), findsNothing);
    expect(find.byKey(const Key('add')), findsOneWidget);
  });
}
