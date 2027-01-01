import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bar_items.dart';

const _content = Key('content');
const _metrics = GlassBarMetrics.navigation;

Widget _app(
  Widget home, {
  GlobalKey<NavigatorState>? navigator,
  TextDirection direction = TextDirection.ltr,
}) => WidgetsApp(
  navigatorKey: navigator,
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, child) => Directionality(
    textDirection: direction,
    child: GlassTestScope(child: child!),
  ),
  home: home,
);

Widget _page({
  GlassTitleItemWidth width = const GlassTitleItemWidth.fitted(),
  Widget child = const SizedBox(key: _content, width: 150),
  GlassBarItem? titleItem,
  List<GlassBarEntry> leading = const [],
  List<GlassBarEntry> trailing = const [],
}) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(
    title: const Text('Thread'),
    titleItem:
        titleItem ??
        GlassBarItem.custom(key: const ValueKey('title'), child: child),
    titleItemWidth: width,
    leading: leading,
    trailing: trailing,
  ),
  child: const ColoredBox(color: Color(0xFFFFFFFF)),
);

void _window(WidgetTester tester, double width) {
  tester.view.physicalSize = Size(width * 2, 900 * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

// Every capsule body the bars draw now, in global coordinates.
List<Rect> _capsules(WidgetTester tester) => [
  for (final probe in tester.probeGlassContainers())
    for (final body in probe.unions)
      if (body.frame.rect != null && body.isShown) body.scaledRect,
];

Rect _capsuleAt(WidgetTester tester, Finder finder) => _capsules(
  tester,
).singleWhere((rect) => rect.contains(tester.getCenter(finder)));

Matcher _near(double value) => moreOrLessEquals(value, epsilon: 0.01);

void main() {
  for (final direction in TextDirection.values) {
    for (final width in [402.0, 820.0, 1366.0]) {
      testWidgets('a fitted title item is as wide as its content, in the '
          'middle of a bar $width points wide (${direction.name})', (
        tester,
      ) async {
        _window(tester, width);
        await tester.pumpWidget(
          _app(_page(trailing: [barIcon('a')]), direction: direction),
        );
        await tester.settleMotion();
        final title = _capsuleAt(tester, find.byKey(_content));
        expect(title.width, _near(150 + 2 * _metrics.capsulePadding));
        expect(title.center.dx, _near(width / 2));
        expect(tester.getSize(find.byKey(_content)).width, _near(150));
        expect(
          tester.getSize(find.byKey(_content)).height,
          _near(_metrics.buttonHeight),
        );
      });
    }

    testWidgets('a fitted title item gives way to a side that reaches the '
        'middle, 12 points from it (${direction.name})', (tester) async {
      _window(tester, 402);
      await tester.pumpWidget(
        _app(
          _page(
            leading: [for (final name in 'abc'.split('')) barIcon(name)],
          ),
          direction: direction,
        ),
      );
      await tester.settleMotion();
      final title = _capsuleAt(tester, find.byKey(_content));
      final side = _capsuleAt(tester, find.byKey(const Key('a')));
      expect(title.width, _near(150 + 2 * _metrics.capsulePadding));
      expect(
        direction == TextDirection.ltr
            ? title.left - side.right
            : side.left - title.right,
        _near(_metrics.groupGap),
      );
    });
  }

  testWidgets('a content wider than the room takes all of it and no more', (
    tester,
  ) async {
    _window(tester, 402);
    Future<Rect> title(GlassTitleItemWidth width) async {
      await tester.pumpWidget(
        _app(
          _page(
            width: width,
            leading: [barIcon('a')],
            trailing: [barIcon('b')],
            child: const Text(
              'A name that is a good deal longer than the bar has room for',
              key: _content,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      );
      await tester.settleMotion();
      return _capsuleAt(tester, find.byKey(_content));
    }

    final fills = await title(const GlassTitleItemWidth.fill());
    expect(await title(const GlassTitleItemWidth.fitted()), fills);
  });

  for (final (name, width, child) in [
    (
      'a filling title item',
      const GlassTitleItemWidth.fill(max: 240),
      const SizedBox(key: _content, width: 100),
    ),
    (
      'a fitted one with more to show',
      const GlassTitleItemWidth.fitted(max: 240),
      const SizedBox(key: _content, width: 400),
    ),
    (
      'a fitted one whose content expands',
      const GlassTitleItemWidth.fitted(max: 240),
      const SizedBox.expand(key: _content),
    ),
  ]) {
    testWidgets('$name stands no wider than its max', (tester) async {
      _window(tester, 820);
      await tester.pumpWidget(_app(_page(width: width, child: child)));
      await tester.settleMotion();
      final title = _capsuleAt(tester, find.byKey(_content));
      expect(title.width, _near(240));
      expect(title.center.dx, _near(410));
      expect(
        tester.getSize(find.byKey(_content)).width,
        _near(240 - 2 * _metrics.capsulePadding),
      );
    });
  }

  testWidgets('a content narrower than the capsule is tall leaves it round', (
    tester,
  ) async {
    _window(tester, 402);
    await tester.pumpWidget(
      _app(_page(child: const SizedBox(key: _content, width: 10))),
    );
    await tester.settleMotion();
    final title = _capsuleAt(tester, find.byKey(_content));
    expect(title.width, _near(_metrics.capsuleHeight));
    expect(tester.getCenter(find.byKey(_content)).dx, _near(title.center.dx));
  });

  testWidgets('a fitted button title item is as wide as the same button among '
      'the trailing items', (tester) async {
    _window(tester, 820);
    for (final button in [
      (String name) => GlassBarItem(
        key: ValueKey(name),
        label: Text('Thread', key: Key(name)),
        onPressed: () {},
      ),
      (String name) => GlassBarItem(
        key: ValueKey(name),
        icon: SizedBox(key: Key(name), width: 60, height: 20),
        onPressed: () {},
      ),
    ]) {
      await tester.pumpWidget(
        _app(_page(titleItem: button('title'), trailing: [button('side')])),
      );
      await tester.settleMotion();
      expect(
        _capsuleAt(tester, find.byKey(const Key('title'))).width,
        _near(_capsuleAt(tester, find.byKey(const Key('side'))).width),
      );
    }
  });

  testWidgets('the capsule follows its content in the frame that lays it out '
      'anew', (tester) async {
    _window(tester, 402);
    final width = ValueNotifier<double>(150);
    addTearDown(width.dispose);
    await tester.pumpWidget(
      _app(
        _page(
          child: ValueListenableBuilder(
            valueListenable: width,
            builder: (context, width, _) =>
                SizedBox(key: _content, width: width),
          ),
        ),
      ),
    );
    await tester.settleMotion();
    for (final next in [160.0, 170.0, 200.0, 120.0]) {
      width.value = next;
      await tester.pump(const Duration(milliseconds: 16));
      final title = _capsuleAt(tester, find.byKey(_content));
      expect(title.width, _near(next + 2 * _metrics.capsulePadding));
      expect(title.center.dx, _near(201));
      expect(tester.getCenter(find.byKey(_content)).dx, _near(201));
    }
    await tester.settleMotion();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('another width of the title item is a change of the bar, its '
      'capsule on the way in every frame', (tester) async {
    _window(tester, 402);
    final width = ValueNotifier<GlassTitleItemWidth>(
      const GlassTitleItemWidth.fitted(),
    );
    addTearDown(width.dispose);
    await tester.pumpWidget(
      _app(
        ValueListenableBuilder(
          valueListenable: width,
          builder: (context, width, _) => _page(width: width),
        ),
      ),
    );
    await tester.settleMotion();
    final fitted = _capsuleAt(tester, find.byKey(_content));
    width.value = const GlassTitleItemWidth.fill();
    final widths = <double>[];
    for (var frame = 0; frame < 60; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      widths.add(_capsuleAt(tester, find.byKey(_content)).width);
    }
    await tester.settleMotion();
    final fills = _capsuleAt(tester, find.byKey(_content));
    expect(fills.width, greaterThan(fitted.width + 100));
    expect(widths.first, lessThan(fitted.width + 40));
    expect(
      widths.where((at) => at > fitted.width + 20 && at < fills.width - 20),
      hasLength(greaterThan(5)),
    );
  });

  testWidgets('one title item of two pages goes from the width it has on the '
      'one to that on the other and back', (tester) async {
    _window(tester, 402);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(_app(_page(), navigator: navigator));
    await tester.settleMotion();
    final home = _capsuleAt(tester, find.byKey(_content));
    unawaited(
      navigator.currentState!.push(
        GlassPageRoute<void>(
          builder: (_) => _page(
            width: const GlassTitleItemWidth.fitted(max: 200),
            child: const SizedBox(key: _content, width: 300),
            trailing: [barIcon('a')],
          ),
        ),
      ),
    );
    await tester.pump();
    for (var frame = 0; frame < 60; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.takeException(), isNull);
      expect(
        _capsuleAt(tester, find.byKey(_content)).width,
        inInclusiveRange(home.width - 12, 212),
      );
    }
    await tester.settleMotion();
    expect(_capsuleAt(tester, find.byKey(_content)).width, _near(200));
    navigator.currentState!.pop();
    await tester.settleMotion();
    expect(_capsuleAt(tester, find.byKey(_content)), home);
  });

  for (final direction in TextDirection.values) {
    testWidgets('a name cut in its title item stays so as the item leaves and '
        'comes back, ${direction.name}', (tester) async {
      _window(tester, 402);
      final navigator = GlobalKey<NavigatorState>();
      const name = 'Persian buttercups in pots, and some more';
      await tester.pumpWidget(
        _app(
          _page(
            width: const GlassTitleItemWidth.fitted(max: 216),
            titleItem: GlassBarButton(
              onPressed: () {},
              label: const Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          navigator: navigator,
          direction: direction,
        ),
      );
      await tester.settleMotion();
      final label = find.text(name);
      final rest = tester.getSize(label);
      expect(rest.width, lessThan(216));
      unawaited(
        navigator.currentState!.push(
          GlassPageRoute<void>(
            builder: (_) => const GlassPageScaffold(
              navigationBar: GlassNavigationBar(title: Text('Next')),
              child: ColoredBox(color: Color(0xFFFFFFFF)),
            ),
          ),
        ),
      );
      var left = 0;
      await tester.pump();
      for (; label.evaluate().isNotEmpty; left++) {
        expect(tester.getSize(label), rest, reason: 'frame $left away');
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(left, greaterThan(5));
      await tester.settleMotion();
      navigator.currentState!.pop();
      await tester.pump();
      for (var frame = 0; frame < 40; frame++) {
        expect(tester.getSize(label), rest, reason: 'frame $frame back');
        await tester.pump(const Duration(milliseconds: 16));
      }
    });
  }

  testWidgets(
    'the menu of a title item that cuts its name grows out of it with '
    'the name cut so',
    (tester) async {
      _window(tester, 402);
      const name = 'Persian buttercups in pots, and some more';
      await tester.pumpWidget(
        _app(
          _page(
            width: const GlassTitleItemWidth.fitted(max: 216),
            titleItem: GlassBarButton(
              label: const Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              menuChildren: [GlassMenuItem(title: 'Mute', onPressed: () {})],
            ),
          ),
        ),
      );
      await tester.settleMotion();
      final rest = tester.getSize(find.text(name));
      await tester.tap(find.text(name));
      var copied = 0;
      for (var frame = 0; frame < 30; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        final shown = [
          for (final element in find.text(name).evaluate()) element.size,
        ];
        expect(shown, everyElement(rest), reason: 'frame $frame');
        if (shown.length > 1) copied++;
      }
      expect(copied, greaterThan(3));
      expect(find.text('Mute'), findsOneWidget);
      await tester.settleMotion();
    },
  );

  test('widths compare by value and say what they are', () {
    expect(
      const GlassTitleItemWidth.fitted(max: 200),
      const GlassTitleItemWidth.fitted(max: 100.0 * 2),
    );
    expect(
      const GlassTitleItemWidth.fitted(),
      isNot(const GlassTitleItemWidth.fill()),
    );
    expect(
      const GlassTitleItemWidth.fitted(max: 200).toString(),
      'GlassTitleItemWidth.fitted(max: 200.0)',
    );
    expect(
      const GlassTitleItemWidth.fill().toString(),
      'GlassTitleItemWidth.fill()',
    );
  });
}
