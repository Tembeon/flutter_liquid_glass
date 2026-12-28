// What stands over a page with iPhone Duo's column of bars: a page over the
// whole screen has a column of its own, as the window's root has, and a sheet
// and a popover have their bars in rows (fold passport, "Presentations").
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
    for (final (window, column) in [
      (GlassTestWindows.duoCoverClassic, GlassBarColumn.none),
      (duoInner.window, duoInner.column),
    ]) {
      window.apply(tester);
      await tester.pumpWidget(
        duoApp(
          const SizedBox(),
          (
            window: window,
            column: column,
            left: duoInner.left,
            tops: duoInner.tops,
          ),
        ),
      );
      await tester.settleMotion();
      expect(tester.takeException(), isNull);
      expect(tester.state(find.byType(_Counter)), state);
      expect(
        middleOf(tester, 'over add').dx,
        column == GlassBarColumn.none
            ? lessThan(window.size.width - 100)
            : duoInner.left + 24,
      );
    }
  });

  testWidgets('a sheet and a popover have their bars in rows, and the column '
      'under them stays as it is', (tester) async {
    for (final pose in [duoCover, duoInner]) {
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
    }
  });
}
