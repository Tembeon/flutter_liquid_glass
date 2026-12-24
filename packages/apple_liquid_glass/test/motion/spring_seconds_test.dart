import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Flutter's animations take a `Duration`, so the first spring of an app is
/// often `Spring(duration: 300)`: five minutes, which looks like nothing
/// happens.
void main() {
  // A const spring is refused by the analyzer already; these are not const.
  double milliseconds() => 300;

  test('a spring given milliseconds says that it takes seconds', () {
    for (final make in <Spring Function()>[
      () => Spring(duration: milliseconds()),
      () => Spring.response(milliseconds()),
      () => Spring.settling(duration: milliseconds(), dampingRatio: 1),
    ]) {
      expect(
        make,
        throwsA(
          isAssertionError.having(
            (error) => '${error.message}',
            'message',
            allOf(contains('seconds'), contains('0.3')),
          ),
        ),
      );
    }
  });

  test('a slow spring is no mistake', () {
    expect(Spring(duration: milliseconds() / 30).duration, 10);
    expect(const Spring.response(60).response, 60);
  });
}
