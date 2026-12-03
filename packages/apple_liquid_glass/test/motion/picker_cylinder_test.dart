import 'package:apple_liquid_glass/motions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a 216 point picker turns 14 rows of 32 a turn on a radius of 72.19, '
      'its first neighbour 31.3 from the middle; under 216 rows are 24', () {
    final cylinder = GlassPickerCylinder.of(216);
    expect(cylinder.row, 32);
    expect(cylinder.rowsPerTurn, 14);
    expect(cylinder.radius, moreOrLessEquals(72.19, epsilon: 0.01));
    expect(cylinder.offsetOf(32), moreOrLessEquals(31.3, epsilon: 0.05));
    expect(GlassPickerCylinder.of(180).row, 24);
    expect(GlassPickerCylinder.of(180).rowsPerTurn, 15);
  });

  test('a list wheel as tall as the cylinder turns by its row angle', () {
    final cylinder = GlassPickerCylinder.of(216);
    final ratio = cylinder.diameterRatioIn(216);
    expect(ratio, lessThan(1));
    // A list wheel under a diameter ratio of 1 turns a row d along it by
    // d pi / (extent squeeze).
    final angle = 32 * 3.141592653589793 / (216 * cylinder.squeezeIn(216));
    expect(angle, moreOrLessEquals(cylinder.rowAngle, epsilon: 1e-12));
  });
}
