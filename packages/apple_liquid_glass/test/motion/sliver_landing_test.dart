// Where a scroll goes that is given a place in a list whose rows are yet to be
// laid out, and are not as tall as those that were.

import 'dart:math' as math;

import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _HeightOf = double Function(int section, int row, int count);

const _heading = 30.0;
const _footer = 50.0;

/// Sections of [counts] rows, each after a heading, and a footer.
Widget _page(
  ScrollController controller, {
  required List<int> counts,
  required _HeightOf heightOf,
  required bool moves,
  bool reverse = false,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: CustomScrollView(
    controller: controller,
    reverse: reverse,
    slivers: [
      for (final (section, count) in counts.indexed) ...[
        SliverToBoxAdapter(
          child: SizedBox(height: _heading, child: Text('$section')),
        ),
        if (moves)
          SliverMotionList<int>(
            ids: [for (var row = 0; row < count; row++) row],
            itemBuilder: (context, row) => SizedBox(
              height: heightOf(section, row, count),
              child: Text('$section.$row'),
            ),
          )
        else
          SliverJumpList.builder(
            itemCount: count,
            itemBuilder: (context, row) => SizedBox(
              height: heightOf(section, row, count),
              child: Text('$section.$row'),
            ),
          ),
      ],
      const SliverToBoxAdapter(
        child: SizedBox(height: _footer, child: Text('footer')),
      ),
    ],
  ),
);

double _anyHeight(int section, int row, int count) =>
    20 + math.Random(section * 991 + row).nextDouble() * 120;

/// Where each text of the page starts and ends, all of it laid out.
Map<String, (double, double)> _placesOf(List<int> counts, _HeightOf heightOf) {
  final places = <String, (double, double)>{};
  var at = 0.0;
  void add(String text, double height) => places[text] = (at, at += height);
  for (final (section, count) in counts.indexed) {
    add('$section', _heading);
    for (var row = 0; row < count; row++) {
      add('$section.$row', heightOf(section, row, count));
    }
  }
  add('footer', _footer);
  return places;
}

/// How far the page is scrolled in truth, by all that shows of it: each row
/// that has to be there is, and as far from the others as it should be.
double _scrolled(
  WidgetTester tester,
  Map<String, (double, double)> places, {
  required bool reverse,
  required String reason,
}) {
  double? scrolled;
  final shown = <String>{};
  for (final element in find.byType(Text).evaluate()) {
    final text = (element.widget as Text).data!;
    final rect = tester.getRect(find.byWidget(element.widget));
    final top = reverse ? 600 - rect.bottom : rect.top;
    if (top > 599.9 || top + rect.height < 0.1) continue;
    final by = places[text]!.$1 - top;
    expect(by, closeTo(scrolled ??= by, 0.01), reason: '$reason: $text');
    shown.add(text);
  }
  expect(scrolled, isNotNull, reason: '$reason: nothing shows');
  for (final MapEntry(key: text, value: (start, end)) in places.entries) {
    if (start < scrolled! + 599.9 && end > scrolled + 0.1) {
      expect(shown, contains(text), reason: reason);
    }
  }
  return scrolled!;
}

void main() {
  for (final moves in [false, true]) {
    final list = moves ? 'a SliverMotionList' : 'a SliverJumpList';

    for (final (what, heightOf) in <(String, _HeightOf)>[
      ('taller', (_, row, count) => row < count / 2 ? 90 : 40),
      ('shorter', (_, row, count) => row < count / 2 ? 40 : 90),
    ]) {
      for (final counts in [
        [40],
        [80],
        [3000],
        [5, 200, 3],
        [for (var i = 0; i < 60; i++) 1 + i % 9],
      ]) {
        testWidgets('$list goes to its end at once by a jump there, the first '
            'of its rows $what (${counts.length} of ${counts.first})', (
          tester,
        ) async {
          final controller = ScrollController();
          addTearDown(controller.dispose);
          await tester.pumpWidget(
            _page(
              controller,
              counts: counts,
              heightOf: heightOf,
              moves: moves,
            ),
          );
          final places = _placesOf(counts, heightOf);
          final end = places['footer']!.$2 - 600;
          for (final from in [0.0, 0.4, 0.9, 0.0]) {
            controller.jumpTo(controller.position.maxScrollExtent * from);
            await tester.pumpAndSettle();
            controller.jumpTo(controller.position.maxScrollExtent);
            for (var frame = 0; frame < 5; frame++) {
              await tester.pump(const Duration(milliseconds: 16));
              final reason = 'from $from, frame $frame';
              expect(
                _scrolled(tester, places, reverse: false, reason: reason),
                closeTo(end, 0.01),
                reason: reason,
              );
              expect(
                controller.offset,
                closeTo(controller.position.maxScrollExtent, 0.01),
                reason: reason,
              );
            }
          }
        });
      }
    }

    testWidgets('$list goes no further than its end by a jump past it', (
      tester,
    ) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      double heightOf(int section, int row, int count) => row < 40 ? 90 : 40;
      await tester.pumpWidget(
        _page(controller, counts: [80], heightOf: heightOf, moves: moves),
      );
      controller.jumpTo(controller.position.maxScrollExtent - 100);
      await tester.pump();
      expect(tester.getBottomLeft(find.text('footer')).dy, closeTo(600, 0.01));
    });

    testWidgets('$list at its end stays where it is as a row comes after its '
        'last, and as the last grows', (tester) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      var last = 60.0;
      double heightOf(int section, int row, int count) => row == 79 ? last : 60;
      Future<void> show(int count) => tester.pumpWidget(
        _page(controller, counts: [count], heightOf: heightOf, moves: moves),
      );
      await show(80);
      controller.jumpTo(controller.position.maxScrollExtent);
      await tester.pump();
      final at = tester.getTopLeft(find.text('0.75'));

      await show(81);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('0.75')), at);
      last = 100;
      await show(81);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('0.75')), at);
      expect(controller.position.extentAfter, 100);
    });

    for (var seed = 0; seed < 20; seed++) {
      testWidgets('$list moves by what a scroll says, wherever a jump has '
          'taken it ($seed)', (tester) async {
        final random = math.Random(seed);
        final reverse = seed % 4 == 3;
        final most = [4, 20, 300][random.nextInt(3)];
        final counts = [
          for (var i = [1, 5, 30][random.nextInt(3)]; i > 0; i--)
            1 + random.nextInt(most),
        ];
        final controller = ScrollController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          _page(
            controller,
            counts: counts,
            heightOf: _anyHeight,
            moves: moves,
            reverse: reverse,
          ),
        );
        final places = _placesOf(counts, _anyHeight);
        final end = math.max(0, places['footer']!.$2 - 600);
        final log = <String>['$counts'];
        double scrolled() =>
            _scrolled(tester, places, reverse: reverse, reason: '$log');
        final position = controller.position;
        for (var step = 0; step < 12; step++) {
          final to = switch (random.nextInt(4)) {
            0 => 0.0,
            1 => position.maxScrollExtent,
            _ => random.nextDouble() * position.maxScrollExtent,
          };
          log.add('to $to of ${position.maxScrollExtent}');
          controller.jumpTo(to);
          await tester.pump();
          var at = scrolled();
          final by = (random.nextDouble() - 0.5) * 400;
          log.add('by $by');
          for (var i = 0; i < 12; i++) {
            final to = controller.offset + by;
            if (to <= 0 || to >= position.maxScrollExtent) break;
            controller.jumpTo(to);
            await tester.pump();
            if (controller.offset <= 0 || position.extentAfter <= 0) break;
            final now = scrolled();
            expect(now - at, closeTo(by, 0.01), reason: '$log: $i');
            at = now;
          }
          if (controller.offset <= 0) expect(scrolled(), closeTo(0, 0.01));
          if (position.extentAfter <= 0) {
            expect(scrolled(), closeTo(end, 0.01), reason: '$log');
          }
        }
      });
    }
  }
}
