import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/duo_column.dart';

// The search tab of a tab scaffold in iPhone Duo's column of bars, on the
// iOS 27.3 simulator: a search tab that activates its search by itself.

final _field = find.byType(GlassSearchField);
final _circle = find.byWidgetPredicate(
  (widget) => widget is RawGlassButton && widget.semanticLabel == 'Search',
);
final _close = find.byWidgetPredicate(
  (widget) => widget is GlassButton && widget.semanticLabel == 'Close',
);

Rect _glassOf(WidgetTester tester, Finder part) => tester.getRect(
  find.descendant(of: part, matching: find.byType(GlassSurface)).first,
);

bool _focused(WidgetTester tester) => [
  for (final element in find.byType(EditableText).evaluate())
    (element.widget as EditableText).focusNode.hasFocus,
].contains(true);

Widget _page(String title) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(
    title: Text(title),
    trailing: [
      GlassBarItem(
        icon: const SizedBox.square(dimension: 24),
        onPressed: () {},
      ),
    ],
  ),
  child: ListView(
    children: [
      for (var i = 0; i < 30; i++)
        SizedBox(height: 60, child: Text('$title row $i')),
    ],
  ),
);

Widget _app(
  GlassSearchController controller, {
  Widget? accessory,
  FocusNode? circleFocus,
}) => GlassTabScaffold(
  tabs: [
    for (final name in ['One', 'Two', 'Three'])
      GlassTab(
        id: name,
        icon: SizedBox.square(key: Key(name), dimension: 24),
        label: Text(name),
        builder: (_) => _page('$name page'),
      ),
  ],
  bottomAccessory: accessory,
  search: GlassTabBarSearch(controller: controller, focusNode: circleFocus),
  searchBuilder: (_) => _page('Results'),
);

Future<GlassSearchController> _pump(
  WidgetTester tester,
  DuoPose pose, {
  TextDirection direction = TextDirection.ltr,
  Widget? accessory,
}) async {
  final controller = GlassSearchController();
  addTearDown(controller.dispose);
  pose.window.apply(tester);
  await tester.pumpWidget(
    duoApp(_app(controller, accessory: accessory), pose, direction: direction),
  );
  await tester.settleMotion();
  return controller;
}

// The keyboard as it stood in the captures.
void _keyboard(WidgetTester tester, double height) {
  tester.view.viewInsets = FakeViewPadding(
    bottom: height * tester.view.devicePixelRatio,
  );
  addTearDown(tester.view.resetViewInsets);
}

Finder get _tabs => find.byType(RawGlassSelector);

Rect _tabsOf(WidgetTester tester) => tester.getRect(_tabs);

typedef _Capture = ({
  DuoPose pose,
  Rect tabs,
  Rect circle,
  double keyboard,
  Rect resting,
  Rect field,
  Rect close,
});

const List<_Capture> _captures = [
  (
    pose: duoCover,
    tabs: Rect.fromLTWH(394, 432, 48, 162),
    circle: Rect.fromLTWH(394, 606, 48, 48),
    keyboard: 304,
    resting: Rect.fromLTWH(28, 606, 414, 48),
    field: Rect.fromLTWH(24, 318, 362, 48),
    close: Rect.fromLTWH(394, 318, 48, 48),
  ),
  (
    pose: duoInner,
    tabs: Rect.fromLTWH(879, 423, 48, 162),
    circle: Rect.fromLTWH(879, 597, 48, 48),
    keyboard: 264,
    resting: Rect.fromLTWH(495.5, 597, 431.5, 48),
    field: Rect.fromLTWH(152.2, 349, 590.7, 48),
    close: Rect.fromLTWH(750.8, 349, 48, 48),
  ),
];

Matcher _at(Rect rect) => rectMoreOrLessEquals(rect, epsilon: 0.3);

void main() {
  for (final capture in _captures) {
    final name = capture.pose.window.name;
    final (:pose, :tabs, :circle, :keyboard, :resting, :field, :close) =
        capture;

    testWidgets('$name: the search tab is a circle at the foot of the column, '
        '12 points under the tabs', (tester) async {
      await _pump(tester, pose);
      expect(_tabsOf(tester), _at(tabs));
      expect(_glassOf(tester, _circle), _at(circle));
      expect(_field, findsNothing);
    });

    testWidgets('$name: one tap opens the page and has the field over the '
        'keyboard', (tester) async {
      final controller = await _pump(tester, pose);
      await tester.tapAt(circle.center);
      await tester.settleMotion();
      expect(controller.isOpen, isTrue);
      expect(_focused(tester), isTrue);
      expect(find.text('Results'), findsWidgets);
      _keyboard(tester, keyboard);
      await tester.settleMotion();
      expect(_glassOf(tester, _field), _at(field));
      expect(_glassOf(tester, _close), _at(close));
      expect(_tabsOf(tester), _at(tabs));
    });

    testWidgets('$name: a field that lost the focus rests in the bottom row, '
        'up to the column', (tester) async {
      final controller = await _pump(tester, pose);
      await tester.tapAt(circle.center);
      await tester.settleMotion();
      _keyboard(tester, keyboard);
      await tester.settleMotion();
      FocusManager.instance.primaryFocus!.unfocus();
      _keyboard(tester, 0);
      await tester.settleMotion();
      expect(controller.isOpen, isTrue);
      expect(_glassOf(tester, _field), _at(resting));
      expect(_tabsOf(tester), _at(tabs));
      final last = find.text('Results row 29');
      await tester.fling(
        find.text('Results row 5'),
        const Offset(0, -300),
        9000,
      );
      await tester.settleMotion();
      expect(tester.getBottomLeft(last).dy, lessThanOrEqualTo(resting.top));
    });

    testWidgets('$name: a tab ends the search', (tester) async {
      final controller = await _pump(tester, pose);
      controller.openView();
      await tester.settleMotion();
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.settleMotion();
      for (final tab in ['One', 'Two']) {
        await tester.tap(find.byKey(Key(tab)).first);
        await tester.settleMotion();
        expect(controller.isOpen, isFalse, reason: tab);
        expect(find.text('$tab page'), findsWidgets);
        expect(_glassOf(tester, _circle), _at(circle));
        controller.openView();
        await tester.settleMotion();
        FocusManager.instance.primaryFocus!.unfocus();
        await tester.settleMotion();
      }
    });
  }

  testWidgets(
    'on the cover the close button ends the search with its page, and '
    'the tab from before shows again',
    (tester) async {
      final controller = await _pump(tester, duoCover);
      await tester.tap(find.byKey(const Key('Two')).first);
      await tester.settleMotion();
      await tester.tapAt(_captures.first.circle.center);
      _keyboard(tester, _captures.first.keyboard);
      await tester.settleMotion();
      await tester.enterText(_field, 'bird');
      await tester.tap(_close);
      _keyboard(tester, 0);
      await tester.settleMotion();
      expect(controller.isOpen, isFalse);
      expect(controller.text, isEmpty);
      expect(_focused(tester), isFalse);
      expect(_field, findsNothing);
      expect(find.text('Two page'), findsWidgets);
      expect(_glassOf(tester, _circle), _at(_captures.first.circle));
    },
  );

  testWidgets('on the inner display the close button ends the search, and its '
      'page stays', (tester) async {
    final controller = await _pump(tester, duoInner);
    await tester.tapAt(_captures.last.circle.center);
    _keyboard(tester, _captures.last.keyboard);
    await tester.settleMotion();
    await tester.enterText(_field, 'bird');
    await tester.tap(_close);
    _keyboard(tester, 0);
    await tester.settleMotion();
    expect(controller.isOpen, isTrue);
    expect(controller.text, isEmpty);
    expect(_focused(tester), isFalse);
    expect(_glassOf(tester, _field), _at(_captures.last.resting));
  });

  testWidgets('no tab is selected while the search page shows', (
    tester,
  ) async {
    final controller = await _pump(tester, duoInner);
    int? selected() => tester.widget<RawGlassSelector>(_tabs).selectedIndex;
    expect(selected(), 0);
    controller.openView();
    await tester.settleMotion();
    expect(selected(), isNull);
    controller.closeView();
    await tester.settleMotion();
    expect(selected(), 0);
  });

  testWidgets('with the column on the left the field starts at its other side, '
      'whichever way the text reads', (tester) async {
    for (final direction in TextDirection.values) {
      await _pump(tester, duoCoverCameraLeft, direction: direction);
      final circle = _glassOf(tester, _circle);
      expect(circle.left, 24);
      await tester.tapAt(circle.center);
      await tester.settleMotion();
      _keyboard(tester, 200);
      await tester.settleMotion();
      final field = _glassOf(tester, _field);
      final close = _glassOf(tester, _close);
      expect(close.left, 24, reason: '$direction');
      expect(field.left, 80, reason: '$direction');
      expect(field.right, duoCoverCameraLeft.window.size.width - 24);
      _keyboard(tester, 0);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the accessory stands over the resting field, and comes back '
      'down with the end of the search', (tester) async {
    const text = Text('Now playing');
    final controller = await _pump(tester, duoInner, accessory: text);
    final before = tester.getRect(find.byWidget(text));
    controller.openView();
    await tester.settleMotion();
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.settleMotion();
    expect(tester.getRect(find.byWidget(text)), before.translate(0, -56));
    controller.closeView();
    await tester.settleMotion();
    expect(tester.getRect(find.byWidget(text)), before);
  });

  testWidgets('the accessory stands over the field of a search that is open as '
      'the column comes', (tester) async {
    const text = Text('Now playing');
    for (final before in [null, duoCoverClassic]) {
      final controller = GlassSearchController()..openView();
      addTearDown(controller.dispose);
      for (final pose in [?before, duoInner]) {
        pose.window.apply(tester);
        await tester.pumpWidget(
          duoApp(_app(controller, accessory: text), pose),
        );
        await tester.settleMotion();
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.settleMotion();
      }
      expect(
        tester.getRect(find.byWidget(text)).bottom,
        lessThan(_glassOf(tester, _field).top),
      );
      controller.closeView();
      await tester.settleMotion();
      expect(tester.getRect(find.byWidget(text)).bottom, 637);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('Escape does what the close button does', (tester) async {
    for (final (pose, stays) in [(duoCover, false), (duoInner, true)]) {
      final controller = await _pump(tester, pose);
      controller.openView();
      await tester.settleMotion();
      expect(_focused(tester), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.settleMotion();
      expect(_focused(tester), isFalse);
      expect(controller.isOpen, stays);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('an active search keeps its text and focus as the phone unfolds '
      'and folds', (tester) async {
    final controller = await _pump(tester, duoCover);
    await tester.tapAt(_captures.first.circle.center);
    await tester.settleMotion();
    await tester.enterText(_field, 'bird');
    for (final capture in _captures.reversed) {
      capture.pose.window.apply(tester);
      _keyboard(tester, capture.keyboard);
      await tester.pumpWidget(duoApp(_app(controller), capture.pose));
      await tester.settleMotion();
      expect(_glassOf(tester, _field), _at(capture.field));
      expect(_focused(tester), isTrue);
      expect(controller.text, 'bird');
    }
  });
}
