import 'package:apple_liquid_glass/kinesis/testing.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('past the strip of a row without a full swipe the content saturates '
      'as iOS 27 pulls it (swipe actions passport, elastic stretch)', () {
    final motion = SwipeActionsMotion(clock: ManualMotionClock())
      ..rowWidth = 370
      ..trailingButtons = const [63.33, 63.33]
      ..trailingCount = 2
      ..fullSwipe = false;
    final strip = motion.stripWidth(leading: false);
    expect(strip, closeTo(156.67, 0.01));
    motion.grab(0);
    const measured = [
      (31.3, 11.7),
      (70.3, 20.0),
      (105.3, 26.3),
      (133.3, 31.0),
      (138.3, 31.5),
    ];
    var t = 0.0;
    for (final (excess, pull) in measured) {
      t += 0.1;
      motion.drag(t, -(strip + excess));
      expect(
        -motion.offset.valueAt(t) - strip,
        closeTo(pull, 0.65),
        reason: 'excess $excess',
      );
    }
  });
}
