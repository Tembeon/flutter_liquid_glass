import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'menu/menu_stage.dart';
import 'support/bar_items.dart';
import 'support/duo_column.dart';

const _trailing = ['add', 'share', 'flag', 'print', 'info'];
const _toolbar = ['trash', 'reply'];

Offset _at(WidgetTester tester, String icon) =>
    tester.getCenter(find.byKey(Key(icon)));

// The top of its button in the column, which has its size from its second frame
// on, as every button of a bar.
double _moreTop(WidgetTester tester) =>
    tester.getTopLeft(find.bySemanticsLabel('More')).dy - 2;

Matcher _near(double value) => moreOrLessEquals(value, epsilon: 0.01);

Future<void> _openMore(WidgetTester tester) async {
  await tester.tapAt(tester.getCenter(find.bySemanticsLabel('More')));
  await tester.settleMotion();
}

// Those of [names] that the open menu has a row of, from its top.
List<String> _menuRows(WidgetTester tester, List<String> names) {
  double top(String name) => tester.getRect(find.text(name)).top;
  return [
    for (final name in names)
      if (find.text(name).evaluate().isNotEmpty) name,
  ]..sort((a, b) => top(a).compareTo(top(b)));
}

// A page with [trailing] and [toolbar] in each of [tabs] tabs, three to five.
Widget _app(
  DuoPose pose, {
  List<GlassBarEntry>? trailing,
  List<GlassBarEntry>? toolbar,
  bool leading = true,
  int tabs = 3,
  bool hidesTabBar = false,
  TextDirection direction = TextDirection.ltr,
}) => duoApp(
  GlassTabScaffold(
    tabs: [
      for (final name in ['One', 'Two', 'Three', 'Four', 'Five'].take(tabs))
        GlassTab(
          id: name,
          icon: const SizedBox.square(dimension: 24),
          label: Text(name),
          builder: (_) => GlassPageScaffold(
            hidesTabBar: hidesTabBar,
            navigationBar: GlassNavigationBar(
              title: Text('Page $name'),
              leading: [if (leading) barIcon('back')],
              trailing:
                  trailing ?? [for (final name in _trailing) barIcon(name)],
            ),
            toolbar: GlassToolbar(
              items: toolbar ?? [for (final name in _toolbar) barIcon(name)],
            ),
            child: const SizedBox.expand(),
          ),
        ),
    ],
  ),
  pose,
  direction: direction,
);

void main() {
  for (final (pose, stay) in [(duoCover, 3), (duoInner, 4)]) {
    final window = pose.window.name;
    final [first, second] = pose.tops;
    final middle = pose.left + 24;

    testWidgets('$window: an ellipsis ends the trailing group and has what the '
        'column has no room for, in its first frame too', (tester) async {
      for (final direction in TextDirection.values) {
        pose.window.apply(tester);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(_app(pose, direction: direction));
        for (final frame in ['first', 'settled']) {
          final reason = '$direction, $frame frame';
          expect(_at(tester, 'back'), Offset(middle, first + 24));
          for (final (i, name) in _trailing.take(stay).indexed) {
            expect(
              _at(tester, name),
              Offset(middle, second + 24 + 52 * i),
              reason: reason,
            );
          }
          expect(_moreTop(tester), second + 52 * stay, reason: reason);
          expect(
            drawnGlassOf(tester).take(2),
            [
              Rect.fromLTWH(pose.left, first, 48, 48),
              Rect.fromLTWH(pose.left, second, 48, 52.0 * stay + 48),
            ],
            reason: reason,
          );
          await tester.settleMotion();
        }
        await _openMore(tester);
        expect(_menuRows(tester, [..._trailing, ..._toolbar]), [
          ..._trailing.skip(stay),
          ..._toolbar,
        ]);
      }
    });
  }

  // What iOS 27.3 shows of a page with some buttons in the navigation bar and
  // some in the toolbar: the glass of the bars' groups from the top, and the
  // buttons that stay in the toolbar.
  for (final (name, pose, tabs, leading, trailing, toolbar, groups, stay)
      in const [
        (
          'the toolbar keeps the buttons it has room for',
          duoCover,
          3,
          true,
          1,
          4,
          [(174.0, 48.0), (234.0, 100.0), (380.0, 100.0)],
          2,
        ),
        (
          'one of three where the navigation bar has as many',
          duoInner,
          3,
          true,
          3,
          3,
          [(124.0, 48.0), (184.0, 204.0), (423.0, 48.0)],
          1,
        ),
        (
          'all of them where they fit under it',
          duoInner,
          3,
          true,
          1,
          4,
          [(124.0, 48.0), (184.0, 48.0), (267.0, 204.0)],
          4,
        ),
        (
          'the ellipsis under them with no trailing button over it',
          duoCover,
          3,
          true,
          0,
          6,
          [(174.0, 48.0), (268.0, 152.0), (432.0, 48.0)],
          3,
        ),
        (
          'and on a page of a toolbar alone',
          duoCover,
          5,
          false,
          0,
          6,
          [(220.0, 100.0), (332.0, 48.0)],
          2,
        ),
        (
          'over five tabs inside',
          duoInner,
          5,
          true,
          0,
          6,
          [(124.0, 48.0), (211.0, 100.0), (323.0, 48.0)],
          2,
        ),
      ]) {
    testWidgets('${pose.window.name}: $name', (tester) async {
      final names = [for (var i = 0; i < toolbar; i++) 'tool $i'];
      pose.window.apply(tester);
      await tester.pumpWidget(
        _app(
          pose,
          tabs: tabs,
          leading: leading,
          trailing: [for (var i = 0; i < trailing; i++) barIcon('item $i')],
          toolbar: [for (final name in names) barIcon(name)],
        ),
      );
      for (final frame in ['first', 'settled']) {
        expect(
          drawnGlassOf(tester).take(groups.length),
          [
            for (final (top, height) in groups)
              Rect.fromLTWH(pose.left, top, 48, height),
          ],
          reason: '$frame frame',
        );
        await tester.settleMotion();
      }
      expect(
        _at(tester, names[stay - 1]) - _at(tester, names.first),
        Offset(0, 52.0 * (stay - 1)),
      );
      if (stay == toolbar) {
        expect(find.bySemanticsLabel('More'), findsNothing);
        return;
      }
      await _openMore(tester);
      expect(_menuRows(tester, names), names.skip(stay));
    });
  }

  for (final direction in TextDirection.values) {
    testWidgets("a button's menu opens over the column, up to the side of its "
        'glass, in $direction', (tester) async {
      GlassBarItem menu(String name) => GlassBarItem(
        icon: SizedBox.square(key: Key(name), dimension: 22),
        semanticLabel: name,
        menuChildren: [
          for (final row in ['First', 'Second'])
            GlassMenuItem(title: row, onPressed: () {}),
        ],
      );
      Future<Rect> opened(Offset at) async {
        await tester.tapAt(at);
        await tester.settleMotion();
        final rect = menuPanels(tester).single.rect!;
        await tester.tapAt(const Offset(200, 440));
        await tester.settleMotion();
        return rect;
      }

      for (final pose in [duoCover, duoInner, duoCoverCameraLeft]) {
        final onRight = pose != duoCoverCameraLeft;
        final [_, second] = pose.tops;
        pose.window.apply(tester);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          _app(
            pose,
            direction: direction,
            trailing: [menu('top')],
            toolbar: [menu('foot')],
          ),
        );
        await tester.settleMotion();
        final top = await opened(_at(tester, 'top'));
        expect(onRight ? top.right : top.left, pose.left + (onRight ? 48 : 0));
        expect(top.top, _near(second));
        final foot = await opened(_at(tester, 'foot'));
        expect(foot.right, top.right);
        final overTabs = pose.window.size.height - 24 - 162 - 12;
        expect(foot.bottom, _near(overTabs + 1.7));
      }
    });
  }

  testWidgets("the ellipsis's menu ends at the foot of its group", (
    tester,
  ) async {
    duoCover.window.apply(tester);
    await tester.pumpWidget(
      _app(
        duoCover,
        trailing: [for (final name in _trailing) barIcon(name)],
        toolbar: const [],
      ),
    );
    await tester.settleMotion();
    await _openMore(tester);
    final menu = menuPanels(tester).single.rect!;
    expect(menu.right, 442);
    expect(menu.bottom, _near(438 + 1.3));
  });

  testWidgets('a row of the menu does what its button would', (tester) async {
    final heard = <String>[];
    duoCover.window.apply(tester);
    await tester.pumpWidget(
      _app(
        duoCover,
        toolbar: [
          for (final name in _toolbar)
            barIcon(name, onPressed: () => heard.add(name)),
        ],
      ),
    );
    await tester.settleMotion();
    await _openMore(tester);
    await tester.tap(find.text('reply'));
    await tester.settleMotion();
    expect(heard, ['reply']);
    expect(find.text('reply'), findsNothing);
  });

  testWidgets('the items come back where the window gives them room, and the '
      'ellipsis goes', (tester) async {
    duoCover.window.apply(tester);
    final few = [for (final name in _trailing.take(3)) barIcon(name)];
    await tester.pumpWidget(_app(duoCover, trailing: few));
    await tester.settleMotion();
    expect(_moreTop(tester), 234 + 3 * 52);

    await tester.pumpWidget(_app(duoCover, trailing: few, hidesTabBar: true));
    await tester.settleMotion();
    expect(find.bySemanticsLabel('More'), findsNothing);
    expect(_at(tester, 'trash').dy, 554 + 24);
    expect(_at(tester, 'reply').dy, 606 + 24);

    await tester.pumpWidget(_app(duoCover, trailing: few));
    await tester.settleMotion();
    expect(_moreTop(tester), 234 + 3 * 52);
  });

  testWidgets("a view stands in the title's row, and asks for the ellipsis "
      'where that has no room for it', (tester) async {
    Widget view(String name, double width) =>
        SizedBox(key: Key(name), width: width, height: 20);
    duoCover.window.apply(tester);
    final few = [for (final name in _trailing.take(3)) barIcon(name)];
    for (final width in [80.0, 500.0]) {
      final views = <GlassBarEntry>[
        GlassBarItem.custom(child: view('status', width)),
      ];
      await tester.pumpWidget(
        _app(
          duoCover,
          trailing: [...few, ...views],
          toolbar: views,
          hidesTabBar: true,
        ),
      );
      await tester.settleMotion();
      expect(
        find.bySemanticsLabel('More'),
        width == 80 ? findsNothing : findsOneWidget,
        reason: 'views $width wide',
      );
      expect(_at(tester, 'flag').dy, 234 + 24 + 2 * 52);
    }

    // With no room for the buttons the menu has their rows alone.
    await tester.pumpWidget(
      _app(
        duoCover,
        trailing: [
          GlassBarItem.custom(child: view('status', 80)),
          for (final name in _trailing) barIcon(name),
        ],
      ),
    );
    await tester.settleMotion();
    expect(_at(tester, 'status').dx, lessThan(duoCover.left));
    await _openMore(tester);
    expect(_menuRows(tester, [..._trailing, ..._toolbar]), [
      ..._trailing.skip(3),
      ..._toolbar,
    ]);
  });

  testWidgets('an item of more priority keeps its place, and the others come '
      'before it', (tester) async {
    duoCover.window.apply(tester);
    await tester.pumpWidget(
      _app(
        duoCover,
        trailing: [
          for (final name in _trailing.take(4)) barIcon(name),
          GlassBarItem(
            icon: const SizedBox.square(key: Key('info'), dimension: 22),
            semanticLabel: 'info',
            visibilityPriority: GlassBarItemPriority.high,
            onPressed: () {},
          ),
        ],
      ),
    );
    await tester.settleMotion();
    expect(_at(tester, 'add').dy, 234 + 24);
    expect(_at(tester, 'share').dy, 234 + 24 + 52);
    expect(_at(tester, 'info').dy, 234 + 24 + 2 * 52);
    expect(_moreTop(tester), 234 + 3 * 52);
  });
}
