import 'dart:math' as math;

import 'package:apple_liquid_glass/motion_laws.dart' show SwipeActionsMotion;
import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/swipe_rows.dart';

void main() {
  final log = <String>[];
  setUp(log.clear);

  Widget row({
    required int actions,
    double width = swipeHostWidth,
    double actionWidth = swipeActionWidth,
    bool destructive = false,
  }) => swipeHost(
    Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: width,
        child: RawGlassSwipeActions(
          trailing: [
            for (var i = 0; i < actions; i++)
              GlassSwipeAction(
                title: 'Action $i',
                destructive: destructive && i == 0,
                onPressed: () => log.add('action $i'),
              ),
          ],
          actionBuilder: (context, details) => SizedBox(
            width: actionWidth,
            child: Text('action ${details.index}'),
          ),
          child: const SizedBox(
            width: double.infinity,
            height: 44,
            child: Text('row'),
          ),
        ),
      ),
    ),
  );

  double strip(int actions, [double width = swipeActionWidth]) =>
      SwipeActionsMotion.gap * (actions + 1) + width * actions;

  for (final destructive in [true, false]) {
    testWidgets('on a row of any width a swipe opens the '
        '${destructive ? 'destructive ' : ''}actions before it commits', (
      tester,
    ) async {
      for (final width in const [100.0, 130.0, 160.0, 200.0, 240.0, 320.0]) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          row(actions: 1, width: width, destructive: destructive),
        );
        log.clear();
        await tester.drag(
          find.text('row'),
          Offset(-math.min(strip(1) + 10, width - 1), 0),
          touchSlopX: 0,
        );
        await tester.settleMotion();
        expect(log, isEmpty, reason: '$width wide');
        expect(
          leftOf(tester, 'row'),
          closeTo(-strip(1), 0.5),
          reason: '$width wide',
        );
      }
    });
  }
}
