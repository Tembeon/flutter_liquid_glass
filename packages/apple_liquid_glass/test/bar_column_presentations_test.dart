// What stands over a page with iPhone Duo's column of bars: a page over the
// whole screen has a column of its own, as the window's root has, a sheet has
// one where it stands over the page's, and else its bars in rows, as a popover
// has (fold passport, "Presentations", and the iOS 27.3 simulator).
import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bar_items.dart';
import 'support/duo_column.dart';

GlassTab _tab(String name, WidgetBuilder builder) => GlassTab(
  id: name,
  icon: SizedBox.square(key: Key('$name glyph'), dimension: 20),
  label: Text(name),
  builder: builder,
);

Widget _page(String name, {Widget child = const SizedBox.expand()}) =>
    GlassPageScaffold(
      navigationBar: GlassNavigationBar(
        title: Text(name),
        trailing: [
          barIcon('$name add'),
          GlassBarItem(label: Text('$name edit'), onPressed: () {}),
        ],
      ),
      toolbar: GlassToolbar(items: [barIcon('$name trash')]),
      child: child,
    );

// A page with tabs under it, and the context of what it holds.
Future<BuildContext> _pumpUnder(
  WidgetTester tester,
  DuoPose pose, {
  TextDirection direction = TextDirection.ltr,
}) async {
  pose.window.apply(tester);
  late BuildContext page;
  await tester.pumpWidget(
    duoApp(
      GlassTabScaffold(
        tabs: [
          _tab(
            'One',
            (_) => _page(
              'under',
              child: Builder(
                builder: (context) {
                  page = context;
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
          _tab('Two', (_) => _page('Two')),
        ],
      ),
      pose,
      direction: direction,
    ),
  );
  await tester.settleMotion();
  return page;
}

class const _Counter() extends StatefulWidget {
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState() extends State<_Counter> {
  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

// The one circle of the column in a sheet 70 points tall (iOS 27.3 simulator).
const _only = Rect.fromLTWH(379.7, 600.8, 43.7, 43.7);

void main() {
  Offset middleOf(WidgetTester tester, String key) =>
      tester.getCenter(find.byKey(Key(key)));

  for (final pose in [duoCover, duoInner]) {
    for (final direction in TextDirection.values) {
      testWidgets("${pose.window}, ${direction.name}: a page over the whole "
          'screen has a column of its own from the top to the foot', (
        tester,
      ) async {
        final semantics = tester.ensureSemantics();
        final under = await _pumpUnder(tester, pose, direction: direction);
        showGlassFullScreen<void>(
          context: under,
          builder: (_) => _page('over', child: const Text('content')),
        ).ignore();
        await tester.pump();
        await tester.settleMotion();
        expect(tester.takeException(), isNull);

        final top = pose.tops.first;
        final foot = pose.window.size.height - 24;
        expect(
          drawnGlassOf(tester),
          containsAll([
            Rect.fromLTWH(pose.left, top, 48, 48),
            Rect.fromLTWH(pose.left, foot - 48, 48, 48),
          ]),
        );
        final middle = pose.left + 24;
        expect(middleOf(tester, 'over add'), Offset(middle, top + 24));
        expect(middleOf(tester, 'over trash'), Offset(middle, foot - 24));
        expect(tester.getRect(find.text('over')).left, isNot(pose.left));
        expect(
          [
            for (final node
                in tester.semantics.simulatedAccessibilityTraversal())
              if (node.label.isNotEmpty) node.label,
          ],
          ['over', 'over edit', 'content', 'over add', 'over trash'],
        );
        semantics.dispose();
      });
    }
  }

  testWidgets('a page over the whole screen keeps its state as the window '
      'comes to have the column and loses it', (tester) async {
    final under = await _pumpUnder(tester, duoCover);
    showGlassFullScreen<void>(
      context: under,
      builder: (_) => _page('over', child: const _Counter()),
    ).ignore();
    await tester.pump();
    await tester.settleMotion();
    final state = tester.state(find.byType(_Counter));
    for (final pose in [duoCoverClassic, duoInner]) {
      pose.window.apply(tester);
      await tester.pumpWidget(duoApp(const SizedBox(), pose));
      await tester.settleMotion();
      expect(tester.takeException(), isNull);
      expect(tester.state(find.byType(_Counter)), state);
      expect(
        middleOf(tester, 'over add').dx,
        pose == duoCoverClassic
            ? lessThan(pose.window.size.width - 100)
            : pose.left + 24,
      );
    }
  });

  for (final (pose, tabs) in [(duoCover, 542.0), (duoInner, 533.0)]) {
    testWidgets("${pose.window}: a page of an app's own over the tabs has no "
        'column and keeps clear of its place, and in their stack has the tabs '
        'alone, and the way back with a bar', (tester) async {
      final under = await _pumpUnder(tester, pose);
      late EdgeInsets padding;
      Widget plain(BuildContext _) => Builder(
        builder: (context) {
          padding = MediaQuery.paddingOf(context);
          return const SizedBox.expand();
        },
      );
      Future<List<Rect>> pushed(
        Route<void> route, {
        bool overTabs = false,
      }) async {
        final navigator = Navigator.of(under, rootNavigator: overTabs)
          ..push(route).ignore();
        await tester.pump();
        await tester.settleMotion();
        final glass = drawnGlassOf(tester);
        navigator.pop();
        await tester.settleMotion();
        return glass;
      }

      Route<void> foreign() => PageRouteBuilder(
        pageBuilder: (context, _, _) =>
            ColoredBox(color: const Color(0xFFFFFFFF), child: plain(context)),
      );
      expect(await pushed(foreign(), overTabs: true), isEmpty);
      expect(
        padding.copyWith(top: 0),
        const EdgeInsets.only(right: 84, bottom: 34),
      );

      final alone = [
        Rect.fromLTWH(pose.left, tabs, 48, 112),
        Rect.fromLTWH(pose.left + 2, tabs + 2, 44, 58),
      ];
      expect(await pushed(foreign()), alone);
      expect(await pushed(GlassPageRoute(builder: plain)), alone);
      expect(
        await pushed(
          GlassPageRoute(
            builder: (context) => GlassPageScaffold(
              navigationBar: const GlassNavigationBar(title: Text('Next')),
              child: plain(context),
            ),
          ),
        ),
        [Rect.fromLTWH(pose.left, pose.tops.first, 48, 48), ...alone],
      );
    });
  }

  // [icons] is the glass of the icons from the top, and [label] that of a
  // button with text, where iOS 27.3 has them.
  for (final (detent, icons, label) in [
    (
      GlassSheetDetent.large,
      const [
        Rect.fromLTWH(394, 174, 48, 48),
        Rect.fromLTWH(394, 234, 48, 48),
      ],
      24.0,
    ),
    (
      GlassSheetDetent.medium,
      const [
        Rect.fromLTWH(394, 296, 48, 48),
        Rect.fromLTWH(394, 356, 48, 48),
      ],
      296.0,
    ),
  ]) {
    testWidgets('a $detent sheet on the cover has the icons of its bars down '
        'the column of the page', (tester) async {
      final under = await _pumpUnder(tester, duoCover);
      final before = middleOf(tester, 'under add');
      late BuildContext content;
      showGlassSheet<void>(
        context: under,
        detents: [detent],
        builder: (_) => GlassPageScaffold(
          navigationBar: GlassNavigationBar(
            title: const Text('over'),
            leading: [
              barIcon('close'),
              GlassBarItem(label: const Text('Edit'), onPressed: () {}),
            ],
            trailing: [barIcon('done')],
          ),
          toolbar: GlassToolbar(items: [barIcon('trash')]),
          child: Builder(
            builder: (context) {
              content = context;
              return const SizedBox.expand();
            },
          ),
        ),
      ).ignore();
      await tester.pump();
      await tester.settleMotion();
      expect(tester.takeException(), isNull);
      expect(middleOf(tester, 'under add'), before);
      final [close, done] = icons;
      Matcher near(Rect rect) => rectMoreOrLessEquals(rect, epsilon: 0.5);
      Matcher at(Offset place) => offsetMoreOrLessEquals(place, epsilon: 0.5);
      expect(middleOf(tester, 'close'), at(close.center));
      expect(middleOf(tester, 'done'), at(done.center));
      expect(middleOf(tester, 'trash'), at(const Offset(418, 630)));
      final glass = drawnGlassOf(tester);
      final edit = tester.getCenter(find.text('Edit'));
      expect(glass, containsAll(icons.map(near)));
      expect(
        glass.where((rect) => rect.contains(edit)).last,
        near(Rect.fromLTWH(24, label, 2 * (edit.dx - 24), 48)),
      );
      expect(
        MediaQuery.paddingOf(content),
        const EdgeInsets.fromLTRB(0, 74, 76, 34),
      );
    });
  }

  // [glass] is all the column draws, 0.911 of its size as the sheet's content.
  for (final (name, bar, toolbar, tabs, glass) in [
    ('no buttons', false, false, false, const <Rect>[]),
    ('the buttons of a bar', true, false, false, const [_only]),
    ('a bar and a toolbar', true, true, false, const [_only]),
    ('one button of a toolbar', false, true, false, const [_only]),
    (
      'tabs',
      true,
      false,
      true,
      const [_only, Rect.fromLTWH(379.7, 644.5, 43.7, 147.6)],
    ),
  ]) {
    testWidgets('a sheet low as a capsule has one circle of the column for '
        '$name beside its title', (tester) async {
      final under = await _pumpUnder(tester, duoCover);
      Widget page() => GlassPageScaffold(
        navigationBar: GlassNavigationBar(
          title: const Text('over'),
          leading: [if (bar) barIcon('close')],
          trailing: [if (bar) barIcon('done')],
        ),
        toolbar: toolbar ? GlassToolbar(items: [barIcon('trash')]) : null,
        child: const SizedBox.expand(),
      );
      final before = drawnGlassOf(tester);
      showGlassSheet<void>(
        context: under,
        detents: [const GlassSheetDetent.height(70)],
        builder: (_) => tabs
            ? GlassTabScaffold(
                tabs: [
                  for (final name in ['A', 'B', 'C']) _tab(name, (_) => page()),
                ],
              )
            : page(),
      ).ignore();
      await tester.pump();
      await tester.settleMotion();
      expect(tester.takeException(), isNull);
      expect(
        drawnGlassOf(tester)
            .where((rect) => rect.width < 44 && !before.contains(rect))
            .where((rect) => rect.width > 41),
        [for (final rect in glass) rectMoreOrLessEquals(rect, epsilon: 0.1)],
      );
      expect(
        tester.getRect(find.text('over')).left,
        moreOrLessEquals(28 + 16 * 410 / 450, epsilon: 0.1),
      );
      expect(tester.getRect(find.text('over')).top, greaterThan(586));
      expect(
        find.bySemanticsLabel('More'),
        bar ? findsOneWidget : findsNothing,
      );
    });
  }

  testWidgets("a sheet's icons follow it between its detents, and stay in the "
      'column as it comes and goes', (tester) async {
    final under = await _pumpUnder(tester, duoCover);
    final controller = GlassSheetController();
    addTearDown(controller.dispose);
    showGlassSheet<void>(
      context: under,
      controller: controller,
      detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
      builder: (_) => _page('over'),
    ).ignore();
    await tester.pump();
    var last = double.infinity;
    var frames = 0;
    void follow() {
      frames++;
      final sheet = controller.rect.value!;
      final add = middleOf(tester, 'over add');
      expect(add.dx, moreOrLessEquals(418, epsilon: 0.5));
      final column = add.dy - 24;
      expect(
        column,
        moreOrLessEquals(math.max(174, sheet.top + 16), epsilon: 0.5),
      );
      expect((column - last).abs(), lessThan(60));
      last = column;
    }

    await tester.settleMotion();
    last = middleOf(tester, 'over add').dy - 24;
    controller.animateTo(GlassSheetDetent.large);
    while (tester.binding.hasScheduledFrame) {
      await tester.pump(const Duration(milliseconds: 16));
      follow();
    }
    expect(last, 174);
    expect(frames, greaterThan(10));
  });

  testWidgets('a sheet beside the column and a popover have their bars in '
      'rows, and the column under them stays as it is', (tester) async {
    const pose = duoInner;
    for (final (name, show) in <(String, void Function(BuildContext))>[
      (
        'sheet',
        (context) => showGlassSheet<void>(
          context: context,
          builder: (_) => _page('over'),
        ).ignore(),
      ),
      (
        'popover',
        (context) => showGlassPopover<void>(
          context: context,
          anchor: const GlassAnchor.rect(Rect.fromLTWH(100, 100, 40, 40)),
          builder: (_) =>
              SizedBox(width: 320, height: 300, child: _page('over')),
        ).ignore(),
      ),
    ]) {
      await tester.pumpWidget(const SizedBox());
      final under = await _pumpUnder(tester, pose);
      final before = middleOf(tester, 'under add');
      show(under);
      await tester.pump();
      await tester.settleMotion();
      final reason = '$name on ${pose.window}';
      expect(tester.takeException(), isNull, reason: reason);
      expect(middleOf(tester, 'under add'), before, reason: reason);
      final add = middleOf(tester, 'over add');
      final edit = tester.getCenter(find.text('over edit'));
      expect(add.dy, moreOrLessEquals(edit.dy, epsilon: 0.5), reason: reason);
      expect(add.dx, lessThan(edit.dx), reason: reason);
      expect(add.dx, lessThan(pose.left), reason: reason);
    }
  });
}
