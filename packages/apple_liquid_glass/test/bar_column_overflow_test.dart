import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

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

Future<void> _openMore(WidgetTester tester) async {
  await tester.tapAt(tester.getCenter(find.bySemanticsLabel('More')));
  await tester.settleMotion();
}

// Three tabs, the first of a page with [trailing] and [toolbar].
Widget _app(
  DuoPose pose, {
  List<GlassBarEntry>? trailing,
  List<GlassBarEntry>? toolbar,
  bool hidesTabBar = false,
  TextDirection direction = TextDirection.ltr,
}) => duoApp(
  GlassTabScaffold(
    tabs: [
      for (final name in ['One', 'Two', 'Three'])
        GlassTab(
          id: name,
          icon: const SizedBox.square(dimension: 24),
          label: Text(name),
          builder: (_) => GlassPageScaffold(
            hidesTabBar: hidesTabBar,
            navigationBar: GlassNavigationBar(
              title: Text('Page $name'),
              leading: [barIcon('back')],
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
        expect(
          [
            for (final name in [..._trailing, ..._toolbar])
              if (find.text(name).evaluate().isNotEmpty) name,
          ],
          [..._trailing.skip(stay), ..._toolbar],
        );
      }
    });
  }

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
    expect(
      [
        for (final name in [..._trailing, ..._toolbar])
          if (find.text(name).evaluate().isNotEmpty) name,
      ],
      [..._trailing.skip(3), ..._toolbar],
    );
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
