import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/item_mask.dart';

/// Eight rows on a card that is [glass], or of the color [card].
class const _Page({
  final ValueListenable<double>? glass,
  final Color? card,
  final GlassListRowAnimation animation = GlassListRowAnimation.automatic,
  final GlassListLayout layout = GlassListLayout.insetGrouped,
  super.key,
}) extends StatefulWidget {
  @override
  State<_Page> createState() => _PageState();
}

class _PageState() extends State<_Page> {
  List<int> ids = [for (var id = 0; id < 8; id++) id];

  void change(List<int> next) =>
      withSpring(Spring.smooth, () => setState(() => ids = next));

  @override
  Widget build(BuildContext context) {
    final list = ListView(
      children: [
        GlassListSection(
          ids: ids,
          rowAnimation: widget.animation,
          layout: widget.layout,
          style: GlassListStyle(
            backgroundColor: switch (widget.card) {
              final card? => WidgetStatePropertyAll(card),
              null => null,
            },
          ),
          children: [
            for (final id in ids)
              GlassListRow(key: ValueKey(id), title: Text('Row $id')),
          ],
        ),
      ],
    );
    return switch (widget.glass) {
      final glass? => GlassMaterialScope(glass: glass, child: list),
      null => list,
    };
  }
}

/// Where a row is drawn, and how much of it is there.
typedef _Row = ({double top, double there});

void main() {
  Map<int, _Row> drawn(WidgetTester tester) => {
    for (final row in find.byType(GlassListRow).evaluate())
      (row.widget.key! as ValueKey<int>).value: (
        top: tester.getTopLeft(find.byWidget(row.widget)).dy,
        there: itemOpacityOf(row.renderObject!),
      ),
  };

  Future<_PageState> open(WidgetTester tester, _Page Function(Key) page) async {
    final key = GlobalKey<_PageState>();
    await tester.pumpWidget(GlassTestApp(home: page(key)));
    return key.currentState!;
  }

  const gone = [0, 1, 2];
  const between = [0, 1, 2, 4, 5, 6, 7];
  const came = [0, 1, 20, 2, 3, 4, 5, 6, 7];
  const cameLast = [0, 1, 2, 3, 4, 5, 6, 7, 20, 21];

  for (final (what, page) in <(String, _Page Function(Key))>[
    (
      'on the glass of a sheet',
      (key) => _Page(key: key, glass: const AlwaysStoppedAnimation(1)),
    ),
    (
      'on a sheet that has begun to dock',
      (key) => _Page(key: key, glass: const AlwaysStoppedAnimation(0.4)),
    ),
    (
      'on a card with a color one sees through',
      (key) => _Page(key: key, card: const Color(0x80FFFFFF)),
    ),
  ]) {
    for (final (how, next) in [
      ('the last rows', gone),
      ('a row in the middle', between),
    ]) {
      testWidgets('$what $how go by a fade in their places', (tester) async {
        final state = await open(tester, page);
        final before = drawn(tester);
        state.change(next);
        var last = before;
        for (var i = 0; i < 12; i++) {
          await tester.pump(glassPumpStep);
          final now = drawn(tester);
          for (final id in before.keys) {
            if (next.contains(id)) {
              expect(now[id]!.there, 1, reason: 'row $id, frame $i');
              continue;
            }
            expect(now[id]!.top, moreOrLessEquals(before[id]!.top));
            expect(
              now[id]!.there,
              i == 0 ? 1 : lessThan(last[id]!.there),
              reason: 'row $id, frame $i',
            );
          }
          last = now;
        }
        for (final id in before.keys.where((id) => !next.contains(id))) {
          expect(last[id]!.there, lessThan(0.15), reason: 'row $id');
        }
        await tester.settleMotion();
        expect(drawn(tester).keys, unorderedEquals(next));
      });
    }

    for (final (how, next) in [
      ('rows at the end', cameLast),
      ('a row in the middle', came),
    ]) {
      testWidgets('$what $how come by a fade in their places, and the rows '
          'below go along', (tester) async {
        final state = await open(tester, page);
        final before = drawn(tester);
        state.change(next);
        final frames = <Map<int, _Row>>[];
        for (var i = 0; i < 12; i++) {
          await tester.pump(glassPumpStep);
          frames.add(drawn(tester));
        }
        await tester.settleMotion();
        final after = drawn(tester);
        var last = -1.0;
        for (final (i, now) in frames.indexed) {
          final there = now[next.firstWhere((id) => id >= 20)]!.there;
          expect(there, i == 0 ? 0 : greaterThan(last), reason: 'frame $i');
          last = there;
          for (final id in next) {
            final to = after[id]!.top;
            final from = before[id]?.top ?? to;
            final reason = 'row $id, frame $i';
            expect(now[id]!.there, id < 20 ? 1 : there, reason: reason);
            expect(
              now[id]!.top,
              moreOrLessEquals(from + (to - from) * there, epsilon: 0.2),
              reason: reason,
            );
          }
        }
        expect(after.values.map((row) => row.there), everyElement(1));
      });
    }
  }

  for (final (what, page) in <(String, _Page Function(Key))>[
    for (final layout in const [
      GlassListLayout.insetGrouped,
      GlassListLayout.grouped,
      GlassListLayout.plain,
    ])
      (
        '${layout.name} on a page',
        (key) => _Page(key: key, layout: layout),
      ),
    (
      'on a docked sheet',
      (key) => _Page(key: key, glass: const AlwaysStoppedAnimation(0)),
    ),
    (
      'on glass, where the app asks for it,',
      (key) => _Page(
        key: key,
        glass: const AlwaysStoppedAnimation(1),
        animation: GlassListRowAnimation.bottom,
      ),
    ),
  ]) {
    testWidgets('$what the last rows go under the ones that stay', (
      tester,
    ) async {
      final state = await open(tester, page);
      final before = drawn(tester);
      state.change(gone);
      await tester.pumpMotionFrames(6);
      final now = drawn(tester);
      for (final id in before.keys.where((id) => !gone.contains(id))) {
        expect(now[id]!.there, 1);
        expect(now[id]!.top, lessThan(before[id]!.top - 20));
      }
      await tester.settleMotion();
    });
  }

  testWidgets('the rows of a sheet that docks go as its cards then are, and '
      'none is built for it', (tester) async {
    final glass = ValueNotifier<double>(1);
    addTearDown(glass.dispose);
    final state = await open(tester, (key) => _Page(key: key, glass: glass));
    for (final (share, next) in [
      (1.0, [0, 1, 2, 3, 4, 5, 6]),
      (0.0, [0, 1, 2, 3, 4, 5]),
      (1.0, [0, 1, 2, 3, 4]),
    ]) {
      glass.value = share;
      await tester.pump();
      final before = drawn(tester);
      state.change(next);
      await tester.pumpMotionFrames(6);
      final row = drawn(tester)[next.length]!;
      final top = before[next.length]!.top;
      expect(row.there, share == 1 ? lessThan(0.8) : 1);
      expect(row.top, share == 1 ? moreOrLessEquals(top) : lessThan(top - 5));
      await tester.settleMotion();
    }
  });

  testWidgets('a row that comes back while it fades goes on from there', (
    tester,
  ) async {
    final state = await open(
      tester,
      (key) => _Page(key: key, glass: const AlwaysStoppedAnimation(1)),
    );
    final before = drawn(tester);
    state.change(gone);
    await tester.pumpMotionFrames(5);
    final faded = drawn(tester);
    state.change([for (var id = 0; id < 8; id++) id]);
    var last = faded;
    for (var i = 0; i < 12; i++) {
      await tester.pump(glassPumpStep);
      final now = drawn(tester);
      for (final id in before.keys) {
        expect(now[id]!.top, moreOrLessEquals(before[id]!.top));
        expect((now[id]!.there - last[id]!.there).abs(), lessThan(0.2));
      }
      last = now;
    }
    await tester.settleMotion();
    expect(drawn(tester), before);
  });
}
