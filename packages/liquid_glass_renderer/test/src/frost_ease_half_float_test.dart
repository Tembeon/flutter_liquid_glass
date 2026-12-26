import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/painting/frost_dissolve.dart';
import 'package:liquid_glass_renderer/src/painting/shader_constants.dart';

import 'half_float.dart';

void main() {
  test('a number rounds to the 16-bit float nearest to it', () {
    expect(toHalf(1 / 3), 0.333251953125);
    expect(toHalf(-2049), -2048);
    expect(toHalf(2051), 2052);
    expect(toHalf(65504), 65504);
    expect(toHalf(1000000), double.infinity);
    expect(toHalf(6e-8), pow(2, -24));
  });

  // The final shader fades a scroll edge in mediump, 16 bits on a phone: a
  // fade that falls back on its way up shows as lines across it.
  test("a scroll edge's fade rises in 16-bit floats, within half a level of "
      'its ease', () {
    final (x, y, z) = frostEase;
    final ease = HalfFloatFunction.of(
      'lib/assets/shaders/frost.glsl',
      'frostEase',
      constants: {'kFrostEase.x': x, 'kFrostEase.y': y, 'kFrostEase.z': z},
    );
    const exact = FrostDissolve(1, 0);
    expect(ease([0]), 0);
    expect(ease([1]), 1);
    var highest = 0.0;
    for (var i = 0; i <= 4096; i++) {
      final t = toHalf(i / 4096);
      final eased = ease([t]);
      expect((eased - exact.at(t)).abs() * 255, lessThan(0.5), reason: 't $t');
      expect((highest - eased) * 255, lessThan(0.5), reason: 't $t');
      highest = max(highest, eased);
    }
  });

  test('the ease has no slope at either end and is half way in the middle', () {
    const exact = FrostDissolve(1, 0);
    expect(exact.at(0.5), closeTo(0.5, 1e-12));
    expect(exact.at(0.25), closeTo(0.103515625, 1e-12));
    expect(exact.at(1e-4), closeTo(0, 1e-10));
    expect(exact.at(1 - 1e-4), closeTo(1, 1e-10));
  });
}
