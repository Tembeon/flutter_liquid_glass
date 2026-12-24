import 'dart:math' as math;

import 'package:apple_liquid_glass/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// A list of rows between two boxes, each row as tall as [heightOf] says.
Widget _page(
  ScrollController controller, {
  required int? count,
  required double Function(int index) heightOf,
  int? ends,
  bool reverse = false,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: CustomScrollView(
    controller: controller,
    reverse: reverse,
    slivers: [
      const SliverToBoxAdapter(child: SizedBox(height: 40)),
      SliverJumpList.builder(
        itemCount: count,
        itemBuilder: (context, index) => ends != null && index >= ends
            ? null
            : SizedBox(height: heightOf(index), child: Text('$index')),
      ),
      const SliverToBoxAdapter(child: SizedBox(height: 30)),
    ],
  ),
);

/// The rows laid out, in order, each with where it lies.
List<(int, Rect)> _rows(WidgetTester tester) => [
  for (final element in find.byType(Text, skipOffstage: false).evaluate())
    (
      int.parse((element.widget as Text).data!),
      tester.getRect(
        find.byElementPredicate((e) => e == element, skipOffstage: false),
      ),
    ),
]..sort((a, b) => a.$1.compareTo(b.$1));

void main() {
  testWidgets('a list that does not say how many rows it has jumps too', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _page(controller, count: null, heightOf: (_) => 50),
    );
    controller.jumpTo(100040);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(tester.getTopLeft(find.text('2000')).dy, 0);
    expect(_rows(tester).length, lessThan(40));
  });

  testWidgets('and stops at its last row where that comes first', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _page(controller, count: null, ends: 300, heightOf: (_) => 50),
    );
    controller.jumpTo(100040);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(controller.offset, 300 * 50 + 70 - 600);
    expect(tester.getBottomLeft(find.text('299')).dy, 570);
  });

  for (var seed = 0; seed < 24; seed++) {
    testWidgets('rows of any height lie edge to edge wherever a list that '
        'changes jumps, and the first is back at its top ($seed)', (
      tester,
    ) async {
      final random = math.Random(seed);
      final reverse = seed % 4 == 3;
      final controller = ScrollController();
      addTearDown(controller.dispose);
      var count = 1 + random.nextInt(4000);
      var salt = seed;
      double heightOf(int index) =>
          8 + math.Random(index * 31 + salt).nextDouble() * 200;
      Future<void> show() => tester.pumpWidget(
        _page(controller, count: count, heightOf: heightOf, reverse: reverse),
      );
      final log = <String>['$count rows'];
      await show();
      for (var step = 0; step < 14; step++) {
        final extent = controller.position.maxScrollExtent;
        final to = switch (random.nextInt(5)) {
          0 => extent,
          1 => 0.0,
          2 => controller.offset,
          _ => random.nextDouble() * extent,
        };
        if (random.nextInt(3) == 0) {
          count = random.nextInt(3) == 0
              ? random.nextInt(5)
              : random.nextInt(4000);
        }
        if (random.nextInt(5) == 0) salt++;
        log.add('$count rows, to $to');
        controller.jumpTo(to);
        await show();
        await tester.pumpAndSettle();
        final rows = _rows(tester);
        expect(rows.isEmpty, count == 0, reason: '$log');
        for (var i = 1; i < rows.length; i++) {
          final ((before, above), (index, below)) = (rows[i - 1], rows[i]);
          expect(index, before + 1, reason: '$log');
          expect(
            reverse ? below.bottom - above.top : below.top - above.bottom,
            closeTo(0, 0.01),
            reason: '$log: $index',
          );
        }
      }
      while (controller.offset > 0) {
        controller.jumpTo(
          math.max(0, math.min(controller.offset - 300, 3000)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
      if (count == 0) return;
      final first = tester.getRect(find.text('0'));
      expect(
        reverse ? 600 - first.bottom : first.top,
        closeTo(40, 0.01),
        reason: '$log',
      );
    });
  }
}
