import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const band = RubberBand(0, 100, dimension: 12);

  test('shows a position inside the range as it is', () {
    expect(band.apply(0), 0);
    expect(band.apply(40), 40);
    expect(band.apply(100), 100);
    expect(band.overshoot(40), 0);
  });

  test('past an end it starts with the coefficient as its slope and '
      'approaches the dimension', () {
    const steep = RubberBand(0, 100, dimension: 12, coefficient: 0.54);
    expect(
      (steep.apply(100 + 1e-6) - 100) / 1e-6,
      moreOrLessEquals(0.54, epsilon: 1e-6),
    );
    expect(band.apply(1000000000), moreOrLessEquals(112, epsilon: 1e-6));
    expect(band.apply(-1000000000), moreOrLessEquals(-12, epsilon: 1e-6));
    expect(
      band.overshoot(-30),
      moreOrLessEquals(-(band.apply(130) - 100), epsilon: 1e-12),
    );
  });

  test('UIKit formula past the edge', () {
    const x = 7.0;
    expect(band.apply(100 + x), 100 + x * 12 * 0.55 / (12 + 0.55 * x));
  });

  test('invert undoes apply and holds short of the asymptote', () {
    for (final raw in <double>[-50, -3, 0, 50, 103, 160]) {
      expect(
        band.invert(band.apply(raw)),
        moreOrLessEquals(raw, epsilon: 1e-9),
      );
    }
    expect(band.invert(112).isFinite, isTrue);
    expect(band.invert(200), band.invert(112));
  });

  test('the slope is how far apply moves for a point of the raw position', () {
    for (final raw in <double>[-50, -3, 0.5, 50, 103, 160]) {
      expect(
        band.slopeAt(raw),
        moreOrLessEquals(
          (band.apply(raw + 1e-5) - band.apply(raw - 1e-5)) / 2e-5,
          epsilon: 1e-6,
        ),
      );
    }
    expect(band.slopeAt(100), 1);
    expect(band.slopeAt(100 + 1e-9), moreOrLessEquals(0.55, epsilon: 1e-6));
    const wall = RubberBand(0, 100, dimension: 0);
    expect(wall.slopeAt(100), 1);
    expect(wall.slopeAt(101), 0);
  });

  test('an infinite end never resists', () {
    const open = RubberBand(double.negativeInfinity, 10, dimension: 5);
    expect(open.apply(-1000000), -1000000);
    expect(open.slopeAt(-1000000), 1);
    expect(open.apply(12), lessThan(12));
  });
}
