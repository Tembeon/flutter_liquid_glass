import 'package:apple_liquid_glass/motion/input.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a release reads a fifth of the last move and four fifths of the one '
      'before', () {
    final pan = PanVelocityTracker()
      ..addPosition(0, Offset.zero)
      ..addPosition(0.010, const Offset(0, 10))
      ..addPosition(0.018, const Offset(0, 14));
    // The last move 4 / 0.008 = 500, the one before 10 / 0.010 = 1000.
    expect(pan.velocity.dy, closeTo(0.2 * 500 + 0.8 * 1000, 1e-9));
  });

  test('a single move reads its own velocity', () {
    final pan = PanVelocityTracker()
      ..addPosition(0, Offset.zero)
      ..addPosition(0.010, const Offset(6, 0));
    expect(pan.velocity.dx, closeTo(600, 1e-9));
  });

  test('a hold keeps the speed of the moves before it, and the lift adds '
      'none', () {
    final pan = PanVelocityTracker();
    for (var ms = 0; ms <= 40; ms += 8) {
      pan.addPosition(ms / 1000, Offset(2.0 * ms, 0));
    }
    expect(pan.velocity.dx, closeTo(2000, 1e-9));
    expect(pan.heldStillAt(0.4), isTrue);
    expect(pan.heldStillAt(0.072), isFalse);
  });

  test('positions closer than a millisecond are of one move, and one alone '
      'reads nothing', () {
    final pan = PanVelocityTracker()
      ..addPosition(0, Offset.zero)
      ..addPosition(0.0005, const Offset(0, 5));
    expect(pan.velocity, Offset.zero);
    pan
      ..addPosition(0.0005, const Offset(0, 50))
      ..addPosition(0.010, const Offset(0, 15));
    expect(pan.velocity.dy, closeTo(1500, 1e-9));
  });

  for (final rate in [500, 1000, 2000, 8000]) {
    test('a mouse of $rate Hz releases at its speed', () {
      final pan = PanVelocityTracker();
      // The spacing of its positions wanders by a fifth.
      var micros = 100000000;
      for (var i = 0; i < 40; i++) {
        final time = micros / 1e6;
        pan.addPosition(time, Offset(1000 * (time - 100), 0));
        expect(pan.velocity.dx, i / rate < 0.003 ? anything : closeTo(1000, 1));
        micros += (1e6 / rate * (i.isEven ? 0.8 : 1.2)).round();
      }
    });
  }
}
