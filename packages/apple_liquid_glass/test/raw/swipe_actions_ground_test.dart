import 'package:apple_liquid_glass/raw.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/swipe_rows.dart';

const _swiped = Color(0xFF808080);

void main() {
  Widget host({required double height}) {
    GlassSwipeAction action(String title) =>
        GlassSwipeAction(title: title, onPressed: () {});
    return swipeHost(
      Column(
        children: [
          RawGlassSwipeActions(
            swipedColor: _swiped,
            trailing: [action('A'), action('B')],
            actionBuilder: (context, details) =>
                const SizedBox(width: swipeActionWidth),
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
}
