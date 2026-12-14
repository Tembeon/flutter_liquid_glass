import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = Duration(milliseconds: 16);

Widget _app(
  GlobalKey<NavigatorState> navigator,
  Widget home, {
  TextDirection direction = TextDirection.ltr,
}) => WidgetsApp(
  navigatorKey: navigator,
  color: const Color(0xFF000000),
  pageRouteBuilder: <T>(settings, builder) =>
      GlassPageRoute<T>(builder: builder, settings: settings),
  builder: (context, child) => Directionality(
    textDirection: direction,
    child: MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(padding: const EdgeInsets.only(top: 62, bottom: 34)),
      child: GlassTestScope(child: child!),
    ),
  ),
  home: home,
);

Widget _page(
  String title, {
  GlassBarItem? titleItem,
  List<GlassBarEntry> leading = const [],
  List<GlassBarEntry> trailing = const [],
  GlassNavigationBarStyle? style,
}) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(
    title: Text(title),
    titleItem: titleItem,
    leading: leading,
    trailing: trailing,
    style: style,
  ),
  child: const ColoredBox(color: Color(0xFFFFFFFF)),
);

GlassBarItem _icon(String name) => GlassBarItem(
  icon: SizedBox(key: Key(name), width: 22, height: 22),
  semanticLabel: name,
  onPressed: () {},
);

const _content = Key('content');

GlassBarItem _custom() => const GlassBarItem.custom(
  child: SizedBox.expand(key: _content),
);

Future<void> _phone(WidgetTester tester, {double width = 402}) async {
  tester.view.physicalSize = Size(width * 3, 874 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 120; i++) {
    await tester.pump(_frame);
  }
}

// Every capsule body the bars draw now, in global coordinates.
List<Rect> _capsules(WidgetTester tester) => [
  for (final element in find.byType(GlassContainer).evaluate())
    for (final frame in GlassContainer.debugDrawn(element).unions)
      if (frame.rect case final rect? when frame.opacity > 0)
        Rect.fromCenter(
          center: (element.renderObject! as RenderBox).localToGlobal(
            rect.center,
          ),
          width: rect.width * frame.scaleX,
          height: rect.height * frame.scaleY,
        ),
];

Rect _capsuleAt(WidgetTester tester, Finder finder) => _capsules(
  tester,
).singleWhere((rect) => rect.contains(tester.getCenter(finder)));

Future<void> _pushed(
  WidgetTester tester,
  GlobalKey<NavigatorState> navigator,
  Widget page,
) async {
  unawaited(
    navigator.currentState!.push(GlassPageRoute<void>(builder: (_) => page)),
  );
  await _settle(tester);
}

void main() {
  for (final direction in TextDirection.values) {
    testWidgets('a title item fills the room between the back button and the '
        'trailing capsule, 12 points from each, its content as wide as its '
        'capsule (${direction.name})', (tester) async {
      await _phone(tester);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        _app(navigator, _page('Home'), direction: direction),
      );
      await _pushed(
        tester,
        navigator,
        _page(
          'Thread',
          titleItem: _custom(),
          trailing: [_icon('a'), _icon('b')],
        ),
      );
      final title = _capsuleAt(tester, find.byKey(_content));
      final trailing = _capsuleAt(tester, find.byKey(const Key('a')));
      final back = _capsules(tester).singleWhere(
        (rect) => rect != title && rect != trailing,
      );
      final rtl = direction == TextDirection.rtl;
      final (before, after) = rtl ? (trailing, back) : (back, trailing);
      expect(title.left - before.right, moreOrLessEquals(12, epsilon: 0.01));
      expect(after.left - title.right, moreOrLessEquals(12, epsilon: 0.01));
      const metrics = GlassBarMetrics.navigation;
      expect(
        tester.getSize(find.byKey(_content)).width,
        moreOrLessEquals(
          title.width - 2 * metrics.capsulePadding,
          epsilon: 0.01,
        ),
      );
      expect(
        tester.getCenter(find.byKey(_content)).dx,
        moreOrLessEquals(title.center.dx, epsilon: 0.01),
      );
      expect(find.text('Thread'), findsNothing);
    });
  }

  testWidgets('a button title item centres its label in its capsule', (
    tester,
  ) async {
    await _phone(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _app(
        navigator,
        _page(
          'Home',
          titleItem: GlassBarItem(
            label: const Text('Thread', key: Key('label')),
            onPressed: () {},
          ),
          trailing: [_icon('a')],
        ),
      ),
    );
    await _settle(tester);
    final title = _capsuleAt(tester, find.byKey(const Key('label')));
    expect(title.width, greaterThan(200));
    expect(
      tester.getCenter(find.byKey(const Key('label'))).dx,
      moreOrLessEquals(title.center.dx, epsilon: 0.5),
    );
  });

  testWidgets('a press on a button title item lifts its capsule', (
    tester,
  ) async {
    await _phone(tester);
    final navigator = GlobalKey<NavigatorState>();
    const label = Key('label');
    await tester.pumpWidget(
      _app(
        navigator,
        _page(
          'Home',
          titleItem: GlassBarItem(
            label: const Text('Thread', key: label),
            onPressed: () {},
          ),
        ),
      ),
    );
    await _settle(tester);
    final rest = _capsuleAt(tester, find.byKey(label));
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(label)),
    );
    for (var i = 0; i < 20; i++) {
      await tester.pump(_frame);
    }
    expect(
      _capsuleAt(tester, find.byKey(label)).width,
      greaterThan(rest.width + 1),
    );
    await gesture.up();
    await _settle(tester);
  });

  testWidgets('as the bar narrows the trailing and leading buttons fold into '
      'the overflow menu before a title item narrows below its minimum, at '
      'metrics of its own', (tester) async {
    await _phone(tester, width: 320);
    final navigator = GlobalKey<NavigatorState>();
    final metrics = GlassBarMetrics.navigation.copyWith(
      groupGap: 16,
      capsulePadding: 6,
      titleItemMinWidth: 200,
    );
    await tester.pumpWidget(
      _app(
        navigator,
        _page(
          'Home',
          titleItem: _custom(),
          leading: [_icon('x')],
          trailing: [
            for (final name in ['a', 'b', 'c', 'd']) _icon(name),
          ],
          style: GlassNavigationBarStyle(metrics: metrics),
        ),
      ),
    );
    await _settle(tester);
    expect(find.bySemanticsLabel('x'), findsNothing);
    expect(find.bySemanticsLabel('a'), findsNothing);
    final title = _capsuleAt(tester, find.byKey(_content));
    expect(title.width, greaterThanOrEqualTo(200 - 0.01));
    final others = _capsules(tester).where((rect) => rect != title).toList();
    expect(others, hasLength(1), reason: 'the overflow button alone');
    expect(
      others.single.left - title.right,
      moreOrLessEquals(16, epsilon: 0.01),
    );
  });

  testWidgets('a push to a page without a title item takes it away, and the '
      'pop brings it back', (tester) async {
    await _phone(tester);
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      _app(navigator, _page('Home', titleItem: _custom())),
    );
    await _settle(tester);
    expect(find.byKey(_content), findsOneWidget);
    await _pushed(tester, navigator, _page('Next'));
    expect(find.byKey(_content), findsNothing);
    expect(find.text('Next'), findsOneWidget);
    navigator.currentState!.pop();
    await _settle(tester);
    expect(find.byKey(_content), findsOneWidget);
    expect(_capsuleAt(tester, find.byKey(_content)).width, greaterThan(200));
  });
}
