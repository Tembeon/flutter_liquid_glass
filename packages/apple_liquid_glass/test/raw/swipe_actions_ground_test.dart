import 'package:apple_liquid_glass/raw.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/painted_fills.dart';
import '../support/swipe_rows.dart';

const _swiped = Color(0xFF808080);
const _page = Color(0xFF00FF00);
const _action = Color(0xFFFF0000);

void main() {
  Widget host({
    GlassSwipeActionsController? controller,
    TextDirection direction = TextDirection.ltr,
    double height = 60,
  }) {
    GlassSwipeAction action(String title) =>
        GlassSwipeAction(title: title, onPressed: () {});
    return swipeHost(
      direction: direction,
      Column(
        children: [
          RawGlassSwipeActions(
            controller: controller,
            swipedColor: _swiped,
            revealColor: _page,
            trailing: [action('A'), action('B')],
            leading: [action('C'), action('D')],
            actionBuilder: (context, details) => const SizedBox(
              width: swipeActionWidth,
              child: ColoredBox(color: _action),
            ),
            child: SizedBox(
              width: swipeHostWidth,
              height: height,
              child: const Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text('row'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  testWidgets('a swiped row ends in corners of 26 points toward its actions, '
      'or in a half circle where it is less than 52 tall', (tester) async {
    for (final (height, corner) in [
      (40.0, 20.0),
      (53.0, 26.0),
      (79.0, 26.0),
      (100.0, 26.0),
    ]) {
      await tester.pumpWidget(host(height: height));
      await swipeRow(tester, 'row', -swipeOpen);
      final grounds = <RRect>[];
      expect(
        find.byType(RawGlassSwipeActions),
        paints..everything((method, arguments) {
          if (method == #drawRRect &&
              isSameColorAs(_swiped)
                  .matches((arguments[1] as Paint).color, {})) {
            grounds.add(arguments[0] as RRect);
          }
          return true;
        }),
      );
      final ground = grounds.single;
      expect(ground.height, height);
      expect(
        [ground.trRadius, ground.brRadius, ground.tlRadius, ground.blRadius],
        [
          Radius.circular(corner),
          Radius.circular(corner),
          Radius.zero,
          Radius.zero,
        ],
        reason: 'a row $height tall',
      );
      await tester.pumpWidget(const SizedBox());
    }
  });

  for (final direction in TextDirection.values) {
    for (final side in GlassSwipeSide.values) {
      testWidgets('a row that closes on its ${side.name} actions stands on its '
          'own ground from its first frame home, ${direction.name}', (
        tester,
      ) async {
        final controller = GlassSwipeActionsController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          host(controller: controller, direction: direction),
        );
        final row = tester.renderObject<RenderBox>(
          find.byType(RawGlassSwipeActions),
        );
        final whole = Offset.zero & row.size;
        final rest = leftOf(tester, 'row');
        final towardRight =
            (side == GlassSwipeSide.leading) ==
            (direction == TextDirection.ltr);

        // What the row leaves uncovered at its edge.
        Rect strip() {
          final moved = leftOf(tester, 'row') - rest;
          expect(moved.sign, towardRight ? 1 : -1);
          return towardRight
              ? Rect.fromLTRB(0, 0, moved, whole.bottom)
              : Rect.fromLTRB(
                  whole.right + moved,
                  0,
                  whole.right,
                  whole.bottom,
                );
        }

        void swiped() {
          strip();
          expect(paintedFills(row, _swiped), hasLength(1));
          expect(paintedFills(row, _page).single.shown, whole);
        }

        // The ground under the row is not drawn over, and no action shows
        // through the row.
        void home() {
          final open = strip().inflate(0.001);
          expect(paintedFills(row, _swiped), isEmpty);
          final page = paintedFills(row, _page).single.shown;
          expect(page.width, moreOrLessEquals(strip().width, epsilon: 0.001));
          for (final fill in [
            page,
            ...paintedFills(row, _action).map(
              (fill) => fill.shown,
            ),
          ]) {
            if (fill.width <= 0) continue;
            expect(open.expandToInclude(fill), open);
          }
        }

        controller.open(side);
        await tester.pump();
        await tester.pump(glassPumpStep);
        swiped();
        await tester.settleMotion();
        swiped();

        controller.close();
        await tester.pump();
        home();
        var frames = 0;
        for (; frames < 10; frames++) {
          await tester.pump(glassPumpStep);
          home();
        }

        // Turned round on its way, it is swiped again.
        controller.open(side);
        await tester.pump();
        swiped();
        await tester.settleMotion();

        // Under a finger too, however near its place, until it lets go.
        final back = strip().width - 20;
        final finger = await tester.startGesture(
          Offset(towardRight ? 300 : 100, whole.center.dy),
        );
        await finger.moveBy(Offset(towardRight ? -back : back, 0));
        await tester.pump(glassPumpStep);
        swiped();
        await finger.moveBy(Offset(towardRight ? -1 : 1, 0));
        await tester.pump(const Duration(milliseconds: 100));
        swiped();
        await finger.up();
        await tester.pump();
        home();
        await tester.settleMotion();
        expect(leftOf(tester, 'row'), rest);
        expect(paintedFills(row, _page), isEmpty);
      });
    }
  }
}
