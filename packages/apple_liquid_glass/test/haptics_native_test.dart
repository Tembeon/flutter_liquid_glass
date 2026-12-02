import 'package:apple_liquid_glass/kinesis.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test("the native players number the haptics in MotionHaptic's order", () {
    // src/ios/glass_haptics.m and src/macos/glass_haptics.m take a kind as
    // its index: reordering MotionHaptic plays the wrong generator.
    expect(MotionHaptic.values.map((haptic) => haptic.name), [
      'selection',
      'lightImpact',
      'mediumImpact',
      'heavyImpact',
      'softImpact',
      'rigidImpact',
      'success',
      'warning',
      'error',
    ]);
  });
}
