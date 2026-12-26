import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(Widget page) => MediaQuery(
  data: MediaQueryData(
    size: GlassTestWindows.iPhone.size,
    devicePixelRatio: GlassTestWindows.iPhone.devicePixelRatio,
    padding: GlassTestWindows.iPhone.padding,
    viewPadding: GlassTestWindows.iPhone.padding,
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

// The tint of every glass body the bars draw now.
List<int?> _tints(WidgetTester tester) => [
  for (final probe in tester.probeGlassContainers())
    for (final body in [...probe.unions, ...probe.islands])
      body.frame.tint?.toARGB32(),
];

void main() {
  testWidgets('a prominent button takes a menu, a badge, a selection and a '
      'tint of its own: its capsule wears the tint, it draws the badge, and a '
      'tap opens its menu', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(
      _toolbar([
        const GlassBarSpacer.flexible(),
        GlassBarItem.prominent(
          icon: const SizedBox(key: Key('add'), width: 22, height: 22),
          semanticLabel: 'Add',
          tint: const Color(0xFFFF2D55),
          isSelected: true,
          badge: const GlassBadge.count(3),
          menuChildren: [GlassMenuItem(title: 'New entry', onPressed: () {})],
        ),
      ]),
    );
    await tester.settleMotion();
    expect(_tints(tester), contains(0xFFFF2D55));
    expect(_tints(tester), isNot(contains(0xFF0088FF)));
    expect(find.byType(GlassBadge), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Add'));
    await tester.settleMotion();
    expect(find.text('New entry'), findsOneWidget);
  });

  testWidgets("screen readers hear a bar button's selection and its badge's "
      'count on the button', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _toolbar([
        GlassBarItem(
          icon: const SizedBox(width: 22, height: 22),
          semanticLabel: 'Filter',
          isSelected: true,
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
    await tester.settleMotion();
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
    GlassTestWindows.iPhone.apply(tester);
    final states = WidgetStatesController();
    addTearDown(states.dispose);
    Widget bar({bool selected = false, bool enabled = true}) => _toolbar([
      GlassBarItem(
        icon: const SizedBox(key: Key('share'), width: 22, height: 22),
        semanticLabel: 'Share',
        isSelected: selected,
        statesController: states,
        onPressed: enabled ? () {} : null,
      ),
    ]);
    await tester.pumpWidget(bar());
    await tester.settleMotion();
    expect(states.value, isEmpty);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('share'))),
    );
    await tester.pump(glassPumpStep);
    expect(states.value, {WidgetState.pressed});
    await gesture.up();
    await tester.pump(glassPumpStep);
    expect(states.value, isEmpty);
    await tester.pumpWidget(bar(selected: true));
    expect(states.value, {WidgetState.selected});
    await tester.pumpWidget(bar(enabled: false));
    expect(states.value, {WidgetState.disabled});
    await tester.pumpWidget(_app(const SizedBox.expand()));
    await tester.settleMotion();
    expect(() => states.addListener(() {}), returnsNormally);
    states.value = {WidgetState.hovered};
    await tester.pump(glassPumpStep);
    expect(states.value, {WidgetState.hovered});
  });

  testWidgets('a bar button that goes under a finger, alone or with its bar, '
      'ends its press on the states controller', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    final states = WidgetStatesController();
    addTearDown(states.dispose);
    for (final (gone, page) in [
      ('the button', _toolbar(const [])),
      ('the bar', _app(const SizedBox.expand())),
      ('the app', const SizedBox()),
    ]) {
      await tester.pumpWidget(
        _toolbar([
          GlassBarItem(
            icon: const SizedBox(key: Key('share'), width: 22, height: 22),
            semanticLabel: 'Share',
            statesController: states,
            onPressed: () {},
          ),
        ]),
      );
      await tester.settleMotion();
      final finger = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('share'))),
      );
      await tester.pump(glassPumpStep);
      expect(states.value, {WidgetState.pressed}, reason: gone);
      await tester.pumpWidget(page);
      await tester.settleMotion();
      expect(states.value, isEmpty, reason: gone);
      await finger.up();
      await tester.settleMotion();
    }
  });

  testWidgets("a bar button's states controller follows its row in the "
      'overflow menu once it overflows', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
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
    await tester.settleMotion();
    await tester.tap(find.bySemanticsLabel('More'));
    await tester.settleMotion();
    final row = find.text('Item 7');
    expect(row, findsOneWidget);
    expect(states.value, isEmpty);
    final gesture = await tester.startGesture(tester.getCenter(row));
    await tester.pumpMotionFrames(10);
    expect(states.value, {WidgetState.pressed});
    await gesture.up();
    await tester.settleMotion();
    expect(states.value, isEmpty);
  });

  testWidgets('a bar button takes focus with the node it is given', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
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
    await tester.settleMotion();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(node.hasPrimaryFocus, isTrue);
    await tester.pumpWidget(_app(const SizedBox.expand()));
    await tester.settleMotion();
    expect(() => node.addListener(() {}), returnsNormally);
  });

  testWidgets("an item builder draws a button's content in its place, from "
      "its states and color, and the bar keeps the button's input, menu and "
      'what screen readers hear', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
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
                isSelected: true,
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
    await tester.settleMotion();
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
    await tester.pump(glassPumpStep);
    expect(heard['Share'], {WidgetState.pressed});
    await gesture.up();
    await tester.settleMotion();
    expect(shared, 1);
    expect(heard['Share'], isEmpty);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Share')),
      isSemantics(label: 'Share', isButton: true),
    );
    await tester.tap(find.byKey(const ValueKey('built Sort')));
    await tester.settleMotion();
    expect(find.text('By date'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets("a navigation bar's item builder draws its buttons' content, "
      'and the bar draws its own once the builder goes', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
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
    await tester.settleMotion();
    expect(find.byKey(const Key('built')), findsOneWidget);
    expect(find.byKey(const Key('add')), findsNothing);
    await tester.pumpWidget(page());
    await tester.settleMotion();
    expect(find.byKey(const Key('built')), findsNothing);
    expect(find.byKey(const Key('add')), findsOneWidget);
  });

  for (final direction in TextDirection.values) {
    testWidgets("a navigation bar's item builder draws its back button, whose "
        'capsule takes the width of what it builds, ${direction.name}', (
      tester,
    ) async {
      GlassTestWindows.iPhone.apply(tester);
      final semantics = tester.ensureSemantics();
      GlassBarItemDetails? heard;
      final navigator = GlobalKey<NavigatorState>();
      Widget page(String title, {required bool built, double width = 90}) =>
          GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: Text(title),
              previousPageTitle: 'Trips',
              itemBuilder: !built
                  ? null
                  : (context, details) {
                      heard = details;
                      return details.isBackButton
                          ? SizedBox(
                              key: const Key('arrow'),
                              width: width,
                              height: 20,
                            )
                          : details.child;
                    },
            ),
            child: const SizedBox.expand(),
          );
      await tester.pumpWidget(
        WidgetsApp(
          navigatorKey: navigator,
          color: const Color(0xFF000000),
          builder: (context, child) => Directionality(
            textDirection: direction,
            child: GlassTestScope(child: child!),
          ),
          onGenerateRoute: (_) =>
              GlassPageRoute<void>(builder: (_) => page('One', built: false)),
        ),
      );
      Future<Rect> capsule({required double width}) async {
        unawaited(
          navigator.currentState!.push(
            GlassPageRoute<void>(
              builder: (_) => page('Two', built: true, width: width),
            ),
          ),
        );
        await tester.settleMotion();
        return tester.getRect(find.byKey(const Key('arrow')));
      }

      final wide = await capsule(width: 90);
      expect(wide.width, 90);
      final rtl = direction == TextDirection.rtl;
      final window = tester.view.physicalSize / tester.view.devicePixelRatio;
      expect(rtl ? window.width - wide.right : wide.left, 16);
      expect(heard!.isBackButton, isTrue);
      expect(heard!.item.icon, isA<GlassBackChevron>());
      expect((heard!.item.label! as Text).data, 'Trips');
      expect(heard!.states, isEmpty);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Trips')),
        isSemantics(label: 'Trips', isButton: true),
      );
      final finger = await tester.startGesture(wide.center);
      await tester.pump(glassPumpStep);
      expect(heard!.states, {WidgetState.pressed});
      await finger.up();
      await tester.settleMotion();
      expect(find.text('Two'), findsNothing);
      expect(navigator.currentState!.canPop(), isFalse);

      final small = await capsule(width: 20);
      expect(small.width, 20);
      expect(
        rtl ? window.width - small.center.dx : small.center.dx,
        moreOrLessEquals(38, epsilon: 0.01),
      );
      await tester.tap(find.backButton());
      await tester.settleMotion();
      expect(navigator.currentState!.canPop(), isFalse);
      semantics.dispose();
    });
  }

  testWidgets("a bar's items are drawn by its own builder, then its style's, "
      "then the theme's", (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    Widget box(String name) =>
        SizedBox.square(key: ValueKey(name), dimension: 24);
    GlassToolbarStyle style(String name) => GlassToolbarStyle(
      itemStyle: GlassBarItemStyle(builder: (_, _) => box(name)),
    );
    final theme = GlassThemeData(styles: [style('theme')]);
    Future<void> pump({GlassToolbarStyle? own, GlassBarItemBuilder? builder}) =>
        tester.pumpWidget(
          _app(
            GlassTheme(
              data: theme,
              child: GlassPageScaffold(
                toolbar: GlassToolbar(
                  style: own,
                  itemBuilder: builder,
                  items: [
                    GlassBarItem(
                      icon: const SizedBox(width: 22, height: 22),
                      semanticLabel: 'Share',
                      onPressed: () {},
                    ),
                  ],
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        );
    final own = style('style');
    for (final (name, style, builder) in [
      ('theme', null, null),
      ('style', own, null),
      ('call', own, (BuildContext _, GlassBarItemDetails _) => box('call')),
    ]) {
      await pump(own: style, builder: builder);
      await tester.settleMotion();
      expect(find.byKey(ValueKey(name)), findsOneWidget);
    }
  });
}
