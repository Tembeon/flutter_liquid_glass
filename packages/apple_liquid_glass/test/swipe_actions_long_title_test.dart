import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/list_host.dart';

void main() {
  for (final direction in TextDirection.values) {
    // 13 points a letter, more than the row holds.
    const long = 'Remind me about this one again next week';

    Future<List<String>> show(
      WidgetTester tester, {
      required List<String> titles,
    }) async {
      GlassTestWindows.iPhone.apply(tester);
      final log = <String>[];
      await tester.pumpWidget(
        listHost(
          Directionality(
            textDirection: direction,
            child: GlassListSection(
              children: [
                GlassSwipeActions(
                  trailing: [
                    for (final title in titles)
                      GlassSwipeAction(
                        title: title,
                        destructive: title == long,
                        onPressed: () => log.add(title),
                      ),
                  ],
                  child: const GlassListRow(title: Text('Message')),
                ),
              ],
            ),
          ),
        ),
      );
      return log;
    }

    final sign = direction == TextDirection.ltr ? 1.0 : -1.0;

    // Pulls the row past half of any strip here.
    Future<void> swipe(WidgetTester tester) async {
      final row = tester.getRect(find.byType(GlassListRow));
      await tester.dragFrom(
        row.center + Offset(sign * (row.width / 2 - 10), 0),
        Offset(sign * -340, 0),
        touchSlopX: 0,
      );
      await tester.settleMotion();
    }

    testWidgets('a swipe button is as wide as its title on one line, past the '
        "row's own width, and the list cuts it (${direction.name})", (
      tester,
    ) async {
      final log = await show(tester, titles: [long]);
      final row = tester.getRect(find.byType(GlassListRow));
      await swipe(tester);
      expect(log, isEmpty);

      final title = tester.getRect(find.text(long));
      final button = tester.getRect(find.byType(GlassSwipeActionButton));
      expect(title.width, long.length * 13);
      expect(button.width, title.width + 24);
      expect(title.center.dx, closeTo(button.center.dx, 0.01));
      expect(
        direction == TextDirection.ltr
            ? row.right - button.right
            : button.left - row.left,
        closeTo(10, 0.01),
      );
      expect(
        tester.getRect(find.byType(GlassListRow)).left,
        closeTo(row.left - sign * (button.width + 20), 0.5),
      );

      // A pull shorter than the way to the commit runs nothing, and one back
      // closes the row.
      for (final way in [-40.0, 60.0]) {
        final finger = await tester.startGesture(button.intersect(row).center);
        for (var i = 0; i < 10; i++) {
          await finger.moveBy(Offset(sign * way / 10, 0));
          await tester.pump(glassPumpStep);
        }
        await finger.up();
        await tester.settleMotion();
        expect(log, isEmpty);
      }
      expect(tester.getRect(find.byType(GlassListRow)).left, row.left);
    });

    testWidgets('buttons the row does not hold side by side keep their titles '
        'whole (${direction.name})', (tester) async {
      const titles = ['Remind me tomorrow', 'Move to another list'];
      await show(tester, titles: titles);
      await swipe(tester);
      for (final title in titles) {
        final button = tester.getRect(
          find.ancestor(
            of: find.text(title),
            matching: find.byType(GlassSwipeActionButton),
          ),
        );
        final text = tester.getRect(find.text(title));
        expect(text.width, title.length * 13);
        expect(button.width, text.width + 24);
      }
    });
  }
}
