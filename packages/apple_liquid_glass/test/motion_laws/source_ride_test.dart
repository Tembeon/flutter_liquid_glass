import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion_laws/source_ride.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

const _frame = 1 / 60;

SourceGeometry _at(double top, {double scrolled = 0, double height = 40}) =>
    SourceGeometry(
      rect: Rect.fromLTWH(20, top, 100, height),
      scrolled: Offset(0, scrolled),
    );

void main() {
  test('a zoom goes along with a scroll in the frame of it, however far', () {
    final ride = SourceRide();
    expect(ride.leftBy(0, _at(500, scrolled: 10)), Offset.zero);
    var t = 1.0;
    for (final scrolled in [40.0, 300.0, 290.0, -80.0]) {
      expect(
        ride.leftBy(t, _at(510 - scrolled, scrolled: scrolled)),
        Offset.zero,
        reason: '$scrolled',
      );
      t += _frame;
    }
  });

  test('a source its scroll view pins stays as that scrolls', () {
    final ride = SourceRide()..leftBy(0, _at(60));
    expect(ride.leftBy(1, _at(60, scrolled: 90)), Offset.zero);
  });

  test('a source placed elsewhere or made larger at once leaves the zoom by '
      'all of the step, beside a scroll too', () {
    final ride = SourceRide()..leftBy(0, _at(500));
    expect(ride.leftBy(1, _at(300)), const Offset(0, -200));
    expect(ride.leftBy(2, _at(300, height: 100)), const Offset(0, 30));
    expect(
      ride.leftBy(3, _at(220, height: 100, scrolled: 50)),
      const Offset(0, -30),
    );
  });

  test('a source that a layout animates is left by the first step alone', () {
    final ride = SourceRide()..leftBy(0, _at(500));
    expect(ride.leftBy(1, _at(496)), const Offset(0, -4));
    for (var frame = 1; frame < 20; frame++) {
      expect(
        ride.leftBy(1 + frame * _frame, _at(496 - 5.0 * frame)),
        within(distance: 1e-9, from: Offset.zero),
        reason: 'frame $frame',
      );
    }
  });

  test('a source that shows again leaves the zoom by all it went meanwhile, '
      'scrolled or not', () {
    final ride = SourceRide()..leftBy(0, _at(500));
    expect(ride.leftBy(1, null), Offset.zero);
    expect(
      ride.leftBy(1 + _frame, _at(200, scrolled: 300)),
      const Offset(0, -300),
    );
    expect(ride.leftBy(1 + 2 * _frame, _at(180, scrolled: 320)), Offset.zero);
  });
}
