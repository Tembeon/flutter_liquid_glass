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

  test('a full swipe commits where UIKit sets it: a destructive first '
      'action short of the row by its insets and 64, 29 leading; another '
      'at 0.525 of the row, at least 20 past its open strip', () {
    final motion = SwipeActionsMotion(clock: ManualMotionClock(frameRate: 60))
      ..rowWidth = 370
      ..trailingButtons = const [60]
      ..trailingCount = 1
      ..leadingButtons = const [72.98, 72.98]
      ..leadingCount = 2
      ..trailingDestructive = true;
    // The two commits measured on a 370 point row.
    expect(motion.commitDistance(leading: false), closeTo(284.33, 1e-9));
    expect(motion.commitDistance(leading: true), closeTo(195.96, 1e-9));
    motion
      ..trailingDestructive = false
      ..leadingDestructive = true;
    expect(motion.commitDistance(leading: false), closeTo(0.525 * 370, 1e-9));
    expect(
      motion.commitDistance(leading: true),
      closeTo(370 - 21.67 - 29, 1e-9),
    );
  });

  test('a row released to open starts at the release speed toward its '
      'strip, at most 200 widths of the distance left a second, and none '
      'from a finger moving back', () {
    final clock = ManualMotionClock(frameRate: 60);
    SwipeActionsMotion row() => SwipeActionsMotion(clock: clock)
      ..rowWidth = 402
      ..trailingButtons = const [50]
      ..trailingCount = 1
      ..fullSwipe = false;
    final back = row()
      ..grab(0)
      ..drag(0.05, -40);
    expect(
      back.release(0.05, 300, canPerform: true).release,
      SwipeRelease.opens,
    );
    expect(back.offset.velocityAt(0.05), 0);
    final fast = row()
      ..grab(0)
      ..drag(0.05, -40);
    fast.release(0.05, -100000, canPerform: true);
    // 30 points left to the 70 point strip.
    expect(fast.offset.velocityAt(0.05), closeTo(-200 * 30, 1e-6));
  });
}
