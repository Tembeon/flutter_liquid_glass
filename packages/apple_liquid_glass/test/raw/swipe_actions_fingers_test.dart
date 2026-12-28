import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/swipe_rows.dart';

void main() {
  for (final (place, inList) in [('a list', true), ('no list', false)]) {
    for (final direction in TextDirection.values) {
      final ltr = direction == TextDirection.ltr;
      final sign = ltr ? 1.0 : -1.0;

      // Where [x] from the leading edge lies.
      Offset at(double x) => Offset(ltr ? x : swipeHostWidth - x, 22);

      group(
        'in $place (${direction.name}) a second finger on a swiped row',
        () {
          late GlassSwipeActionsController controller;
          late List<String> log;

          Future<void> show(WidgetTester tester) async {
            controller = GlassSwipeActionsController();
            addTearDown(controller.dispose);
            log = [];
            final rows = [
              for (var i = 0; i < 20; i++)
                RawGlassSwipeActions(
                  controller: i == 0 ? controller : null,
                  trailing: [
                    for (final name in ['A', 'B'])
                      GlassSwipeAction(
                        title: name,
                        onPressed: () => log.add(name),
                      ),
                  ],
                  actionBuilder: (context, details) => SizedBox(
                    width: swipeActionWidth,
                    child: Text('${details.index} of $i'),
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text('row $i'),
                    ),
                  ),
                ),
            ];
            await tester.pumpWidget(
              swipeHost(
                direction: direction,
                inList
                    ? RawGlassSwipeGroup(child: ListView(children: rows))
                    : rows.first,
              ),
            );
          }

          // How far the row stands off its place, in the reading direction.
          double offOf(WidgetTester tester) {
            final row = tester.getRect(find.text('row 0'));
            return ltr ? row.left : swipeHostWidth - row.right;
          }

          // The first finger, which has the row [by] points off its place.
          Future<TestGesture> hold(
            WidgetTester tester, {
            required double from,
            double by = -60,
          }) async {
            final finger = await tester.startGesture(at(from));
            for (var i = 0; i < 5; i++) {
              await finger.moveBy(Offset(sign * (by - 25) / 5, 0));
              await tester.pump(glassPumpStep);
            }
            await tester.pump(swipeCatchUp);
            expect(offOf(tester), closeTo(by, 0.5));
            return finger;
          }

          testWidgets('moves nothing as it lands, and takes the row half its '
              'way', (tester) async {
            await show(tester);
            final first = await hold(tester, from: 340);
            final second = await tester.startGesture(at(120), pointer: 50);
            await tester.pump(swipeCatchUp);
            expect(offOf(tester), closeTo(-60, 0.5));

            for (var i = 0; i < 6; i++) {
              await second.moveBy(Offset(sign * -10, 0));
              await tester.pump(glassPumpStep);
            }
            await tester.pump(swipeCatchUp);
            expect(offOf(tester), closeTo(-90, 0.5));
            await first.moveBy(Offset(sign * -40, 0));
            await tester.pump(swipeCatchUp);
            expect(offOf(tester), closeTo(-110, 0.5));

            await second.up();
            await first.up();
            await tester.settleMotion();
            expect(controller.openSide, GlassSwipeSide.trailing);
            expect(offOf(tester), closeTo(-swipeStrip, 0.5));
            expect(log, isEmpty);
          });

          testWidgets('has it alone once the first lifts, which brings the row '
              'as far as the middle of the fingers goes', (tester) async {
            await show(tester);
            final first = await hold(tester, from: 285);
            final second = await tester.startGesture(at(120), pointer: 50);
            await tester.pump(swipeCatchUp);
            // The fingers stand at 200 and 120.
            await first.up();
            await tester.pump(glassPumpStep);
            expect(offOf(tester), inExclusiveRange(-100, -60));
            await tester.pump(swipeCatchUp);
            expect(offOf(tester), closeTo(-100, 0.5));

            await second.moveBy(Offset(sign * -30, 0));
            await tester.pump(swipeCatchUp);
            expect(offOf(tester), closeTo(-130, 0.5));
            await second.up();
            await tester.settleMotion();
            expect(controller.openSide, GlassSwipeSide.trailing);
            expect(log, isEmpty);
          });

          testWidgets(
            'that goes up the list moves nothing, and the row opens as '
            'the first lifts',
            (tester) async {
              await show(tester);
              final first = await hold(tester, from: 340, by: -120);
              final second = await tester.startGesture(at(120), pointer: 50);
              final top = tester.getTopLeft(find.text('row 0')).dy;
              for (var i = 0; i < 6; i++) {
                await second.moveBy(const Offset(0, -15));
                await tester.pump(glassPumpStep);
              }
              await tester.pump(swipeCatchUp);
              expect(offOf(tester), closeTo(-120, 0.5));
              expect(tester.getTopLeft(find.text('row 0')).dy, top);
              await second.up();
              await tester.pump(swipeCatchUp);
              await first.up();
              await tester.settleMotion();
              expect(controller.openSide, GlassSwipeSide.trailing);
            },
          );

          testWidgets('on an action presses it', (tester) async {
            await show(tester);
            final first = await hold(tester, from: 340, by: -swipeStrip);
            await tester.tapAt(at(swipeHostWidth - 50), pointer: 50);
            expect(log, ['A']);
            await first.up();
            await tester.settleMotion();
            expect(controller.openSide, isNull);
          });
        },
      );
    }
  }
}
