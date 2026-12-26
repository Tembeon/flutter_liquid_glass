import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/src/motion_laws/lost_lift.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _button = Size(48, 48);

// When what [reach] pixels lift is home, let go of at 0.
double _home(double reach) {
  final lost = LostLift(clock: ManualMotionClock())
    ..lose(0, _button, reach: reach);
  for (var frame = 0; frame < 600; frame++) {
    lost.advance(frame / 120);
    if (lost.isSettled) return frame / 120;
  }
  return double.infinity;
}

void main() {
  test('a lift goes home whole, however far it moves what it lifts', () {
    for (final reach in [0.5, 4.0, 40.0]) {
      final lost = LostLift(clock: ManualMotionClock())
        ..lose(0, _button, reach: reach);
      expect(lost.left, 1);
      lost.advance(5);
      expect(lost.left, closeTo(0, 1e-9));
      expect(lost.isSettled, isTrue);
    }
  });

  test(
    'the less it moves the sooner it is home, and a hair of it in no time',
    () {
      expect(_home(0), lessThan(0.05));
      expect(_home(0.05), lessThan(0.05));
      expect(_home(1), lessThan(_home(8)));
      expect(_home(8), lessThan(_home(80)));
    },
  );

  test('a body that has it after all lets nothing go home', () {
    final lost = LostLift(clock: ManualMotionClock())
      ..lose(0, _button, reach: 4);
    lost
      ..advance(1 / 120)
      ..keep(1 / 120);
    expect(lost.left, 0);
    expect(lost.isSettled, isTrue);
  });
}
