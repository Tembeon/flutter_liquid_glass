import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bar_items.dart';
import 'support/duo_column.dart';

const _field = Key('field');
const _hints = Key('hints');

// A search field of the app's own with its suggestions right under it.
class const _Search({final double width = 120, final double height = 36})
    extends StatefulWidget {
  @override
  State<_Search> createState() => _SearchState();
}

class _SearchState() extends State<_Search> {
  final _portal = OverlayPortalController()..show();

  @override
  Widget build(BuildContext context) => OverlayPortal.overlayChildLayoutBuilder(
    controller: _portal,
    overlayChildBuilder: (context, info) {
      final field = MatrixUtils.transformRect(
        info.childPaintTransform,
        Offset.zero & info.childSize,
      );
      return Positioned(
        left: field.left,
        top: field.bottom + 8,
        width: field.width,
        height: 120,
        child: const ColoredBox(key: _hints, color: Color(0xFFEEEEEE)),
      );
    },
    child: SizedBox(key: _field, width: widget.width, height: widget.height),
  );
}

Widget _inTitle(List<GlassBarEntry> buttons) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(
    title: const Text('Library'),
    titleItem: const GlassBarItem.custom(
      key: ValueKey('search'),
      child: _Search(),
    ),
    trailing: buttons,
  ),
  child: const SizedBox.expand(),
);

Widget _inToolbar(List<GlassBarEntry> buttons) => GlassPageScaffold(
  toolbar: GlassToolbar(
    items: [
      const GlassBarItem.custom(
        key: ValueKey('search'),
        child: _Search(),
      ),
      const GlassBarSpacer.flexible(),
      ...buttons,
    ],
  ),
  child: const SizedBox.expand(),
);

Widget _inColumn(List<GlassBarEntry> buttons) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(
    title: const Text('Library'),
    trailing: [
      ...buttons,
      const GlassBarItem(
        key: ValueKey('search'),
        icon: _Search(width: 22, height: 22),
        semanticLabel: 'Search',
      ),
    ],
  ),
  toolbar: GlassToolbar(
    items: [for (var i = 0; i < buttons.length; i++) barIcon('tool $i')],
  ),
  child: const SizedBox.expand(),
);

/// Where an app may put a page: all but the route build it in a frame's
/// layout, the pages and the list only as it first shows, and the last one
/// deeper in the tree than the bar's items.
enum _Around(final String label) {
  route('a route'),
  pages('a PageView'),
  list('a lazy list'),
  layoutBuilder('a LayoutBuilder'),
  deep('a LayoutBuilder deep in its route');

  Widget put(Widget Function(int index) page, {PageController? controller}) =>
      switch (this) {
        route => page(0),
        pages => PageView.builder(
          controller: controller,
          itemCount: 3,
          itemBuilder: (context, index) => page(index),
        ),
        list => CustomScrollView(
          slivers: [
            SliverFillViewport(
              delegate: SliverChildBuilderDelegate(
                (context, index) => page(index),
                childCount: 1,
              ),
            ),
          ],
        ),
        layoutBuilder => LayoutBuilder(builder: (context, _) => page(0)),
        deep => Iterable<int>.generate(80).fold(
          layoutBuilder.put(page),
          (child, _) => Padding(padding: EdgeInsets.zero, child: child),
        ),
      };
}

Widget _app({
  required Widget home,
  GlobalKey<NavigatorState>? navigator,
  TextDirection direction = TextDirection.ltr,
  bool inLayoutBuilder = false,
  DuoPose? duo,
}) => WidgetsApp(
  navigatorKey: navigator,
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, child) {
    final app = Directionality(
      textDirection: direction,
      child: GlassTestScope(
        child: duo == null
            ? child!
            : GlassEnvironmentOverride(
                barColumn: duo.column,
                occlusions: [duo.cluster],
                child: child!,
              ),
      ),
    );
    return inLayoutBuilder ? LayoutBuilder(builder: (_, _) => app) : app;
  },
  home: home,
);

void main() {
  void expectUnder(WidgetTester tester) {
    expect(tester.takeException(), isNull);
    final field = tester.getRect(find.byKey(_field));
    final hints = tester.getRect(find.byKey(_hints));
    expect(hints.left, moreOrLessEquals(field.left, epsilon: 0.01));
    expect(hints.width, moreOrLessEquals(field.width, epsilon: 0.01));
    expect(hints.top, moreOrLessEquals(field.bottom + 8, epsilon: 0.01));
  }

  Future<void> change(
    WidgetTester tester,
    ValueNotifier<List<String>> names,
  ) async {
    for (final next in [
      ['a', 'b', 'c'],
      <String>[],
      ['a'],
    ]) {
      names.value = next;
      for (var frame = 0; frame < 30; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        expectUnder(tester);
      }
      await tester.settleMotion();
      expectUnder(tester);
    }
  }

  const pages = [
    ('a title item', _inTitle, null),
    ('a toolbar item', _inToolbar, null),
    ("an item of iPhone Duo's column", _inColumn, duoCover),
  ];
  for (final (name, page, duo) in pages) {
    final window = duo?.window ?? GlassTestWindows.iPhone;
    for (final direction in TextDirection.values) {
      testWidgets('what OverlayPortal.overlayChildLayoutBuilder shows under '
          '$name stays under it in every frame as the buttons beside it come '
          'and go (${direction.name})', (tester) async {
        window.apply(tester);
        final navigator = GlobalKey<NavigatorState>();
        final names = ValueNotifier(['a']);
        addTearDown(names.dispose);
        Widget shown() => ValueListenableBuilder(
          valueListenable: names,
          builder: (context, names, _) =>
              page([for (final name in names) barIcon(name)]),
        );
        await tester.pumpWidget(
          _app(
            navigator: navigator,
            direction: direction,
            duo: duo,
            home: shown(),
          ),
        );
        await tester.settleMotion();
        expectUnder(tester);
        await change(tester, names);

        unawaited(
          navigator.currentState!.push(
            GlassPageRoute<void>(builder: (_) => shown()),
          ),
        );
        for (var frame = 0; frame < 30; frame++) {
          await tester.pump(const Duration(milliseconds: 16));
          expect(tester.takeException(), isNull);
        }
        await tester.settleMotion();
        expectUnder(tester);
      });
    }

    for (final (where, around, inLayoutBuilder) in [
      ('a PageView', _Around.pages, false),
      ('a lazy list', _Around.list, false),
      ('a LayoutBuilder', _Around.layoutBuilder, false),
      ('a LayoutBuilder deep in its route', _Around.deep, false),
      ('a LayoutBuilder of an app in one', _Around.layoutBuilder, true),
      ('an app in a LayoutBuilder', _Around.route, true),
    ]) {
      testWidgets('what it shows under $name stays under it where the page '
          'stands in $where', (tester) async {
        window.apply(tester);
        final names = ValueNotifier(['a']);
        addTearDown(names.dispose);
        await tester.pumpWidget(
          _app(
            inLayoutBuilder: inLayoutBuilder,
            duo: duo,
            home: ValueListenableBuilder(
              valueListenable: names,
              builder: (context, names, _) => around.put(
                (_) => page([for (final name in names) barIcon(name)]),
              ),
            ),
          ),
        );
        await tester.settleMotion();
        expectUnder(tester);
        await change(tester, names);
      });
    }
  }

  for (final (around, duo) in [
    for (final around in _Around.values) ...[
      (around, null),
      (around, duoCover),
    ],
  ]) {
    testWidgets('a page in ${around.label} has its bars from the frame that '
        'builds it on, and changes them in the frame that changes it'
        "${duo == null ? '' : " in iPhone Duo's column"}", (
      tester,
    ) async {
      (duo?.window ?? GlassTestWindows.iPhone).apply(tester);
      final navigator = GlobalKey<NavigatorState>();
      final names = ValueNotifier(['a']);
      addTearDown(names.dispose);
      final controller = PageController();
      addTearDown(controller.dispose);
      Widget shown(String on, {PageController? controller}) =>
          ValueListenableBuilder(
            valueListenable: names,
            builder: (context, names, _) => around.put(
              controller: controller,
              (index) => GlassPageScaffold(
                navigationBar: GlassNavigationBar(
                  title: Text('Library $index'),
                  trailing: [
                    for (final name in names) barIcon('$on $name$index'),
                  ],
                ),
                toolbar: GlassToolbar(
                  items: [
                    for (final name in names) barIcon('$on tool $name$index'),
                  ],
                ),
                child: const SizedBox.expand(),
              ),
            ),
          );
      Future<void> expectShown(String name) async {
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.takeException(), isNull);
        final [on, item] = name.split(' ');
        expect(find.byKey(Key('$on $item')), findsOne);
        expect(find.byKey(Key('$on tool $item')), findsOne);
        for (var frame = 0; frame < 20; frame++) {
          await tester.pump(const Duration(milliseconds: 16));
          expect(tester.takeException(), isNull);
        }
        await tester.settleMotion();
      }

      await tester.pumpWidget(
        _app(
          navigator: navigator,
          duo: duo,
          home: shown('home', controller: controller),
        ),
      );
      await expectShown('home a0');
      names.value = ['a', 'b'];
      await expectShown('home b0');
      if (around == _Around.pages) {
        controller.jumpToPage(1);
        await expectShown('home b1');
      }
      unawaited(
        navigator.currentState!.push(
          GlassPageRoute<void>(builder: (_) => shown('next')),
        ),
      );
      await tester.pump();
      await expectShown('next b0');
      names.value = ['a'];
      await expectShown('next a0');
      navigator.currentState!.pop();
      await tester.pump();
      await expectShown('home ${around == _Around.pages ? 'a1' : 'a0'}');
    });
  }

  for (final (name, page, duo) in pages) {
    testWidgets('what it shows under $name stays under it as the buttons and '
        'the brightness change in one frame', (tester) async {
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      (duo?.window ?? GlassTestWindows.iPhone).apply(tester);
      final names = ValueNotifier(['a']);
      addTearDown(names.dispose);
      await tester.pumpWidget(
        _app(
          duo: duo,
          home: ValueListenableBuilder(
            valueListenable: names,
            builder: (context, names, _) =>
                page([for (final name in names) barIcon(name)]),
          ),
        ),
      );
      await tester.settleMotion();
      for (final brightness in [Brightness.dark, Brightness.light]) {
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        await change(tester, names);
      }
    });
  }

  // An item in both bars stands for one thing, so its glass shows in one.
  testWidgets('an item both bars come to have in one frame shows where a page '
      'that is built with it has it', (tester) async {
    GlassTestWindows.iPhone.apply(tester);
    Widget page(ValueNotifier<String> name) => ValueListenableBuilder(
      valueListenable: name,
      builder: (context, name, _) => GlassPageScaffold(
        navigationBar: GlassNavigationBar(
          title: const Text('Library'),
          trailing: [barIcon('$name top', key: ValueKey(name))],
        ),
        toolbar: GlassToolbar(
          items: [barIcon('$name foot', key: ValueKey(name))],
        ),
        child: const SizedBox.expand(),
      ),
    );
    ValueNotifier<String> named(String name) {
      final notifier = ValueNotifier(name);
      addTearDown(notifier.dispose);
      return notifier;
    }

    Rect glass() => [
      for (final container in tester.probeGlassContainers())
        for (final body in container.bodies)
          if (body.isShown) body.scaledRect,
    ].single;

    await tester.pumpWidget(_app(home: page(named('flag'))));
    await tester.settleMotion();
    final built = glass();

    final navigator = GlobalKey<NavigatorState>();
    final name = named('add');
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(_app(navigator: navigator, home: page(name)));
    await tester.settleMotion();
    Future<void> expectBuilt(String next) async {
      name.value = next;
      await tester.pump();
      await tester.settleMotion();
      expect(glass(), rectMoreOrLessEquals(built, epsilon: 0.01));
    }

    await expectBuilt('flag');
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(builder: (_) => page(named('trash'))),
      ),
    );
    await tester.pump();
    await tester.settleMotion();
    navigator.currentState!.pop();
    await tester.pump();
    await tester.settleMotion();
    await expectBuilt('share');
  });

  for (final around in _Around.values) {
    testWidgets('a page outside a glass page route changes its own bars in the '
        'frame that changes it, in ${around.label}', (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      final names = ValueNotifier(['a']);
      addTearDown(names.dispose);
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: GlassTestScope(
            child: Overlay.wrap(
              child: ValueListenableBuilder(
                valueListenable: names,
                builder: (context, names, _) => around.put(
                  (_) => _inTitle([for (final name in names) barIcon(name)]),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.settleMotion();
      expect(tester.takeException(), isNull);
      names.value = ['a', 'b'];
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.byKey(const Key('b')), findsOne);
      expect(tester.takeException(), isNull);
      await change(tester, names);
    });
  }
}
