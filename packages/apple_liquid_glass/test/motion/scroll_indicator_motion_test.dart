import 'dart:ui';

import 'package:apple_liquid_glass/kinesis/testing.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('scroll indicator geometry, flash schedule and expand/collapse', () {
    final clock = ManualMotionClock();
    final motion = ScrollIndicatorMotion(clock: clock);
    expect(motion.opacity, 0);
    expect(motion.thickness, 3);
    expect(motion.cornerRadius, 1.5);

    motion.flash(0);
    clock.advanceTo(0.25);
    motion.advance(0.25);
    expect(motion.opacity, greaterThan(0.1));
    clock.advanceTo(0.5);
    motion.advance(0.5);
    expect(motion.opacity, closeTo(1.0, 0.01));

    // Still visible at t = 1.0 (flashHold), fades out by t = 1.5.
    clock.advanceTo(1.5);
    motion.advance(1.5);
    expect(motion.opacity, closeTo(0.0, 0.01));

    motion.setExpanded(2.0, expanded: true);
    clock.advanceTo(2.4);
    motion.advance(2.4);
    expect(motion.thickness, closeTo(8.0, 0.1));
    expect(motion.cornerRadius, closeTo(4.0, 0.05));

    motion.setExpanded(2.5, expanded: false);
    clock.advanceTo(3.2);
    motion.advance(3.2);
    expect(motion.thickness, closeTo(3.0, 0.1));
  });

  test('scroll indicator style colors and Wolf luma color law', () {
    expect(
      ScrollIndicatorMotion.colorForStyle(
        GlassScrollIndicatorStyle.automatic,
        Brightness.light,
      ),
      const Color.fromRGBO(0, 0, 0, 0.35),
    );
    expect(
      ScrollIndicatorMotion.colorForStyle(
        GlassScrollIndicatorStyle.automatic,
        Brightness.dark,
      ),
      const Color.fromRGBO(255, 255, 255, 0.5),
    );

    final onBlack = ScrollIndicatorMotion.lumaColor(0.0);
    expect(onBlack.r, closeTo(0.8, 1e-4));
    expect(onBlack.a, closeTo(0.4, 1e-4));

    final onWhite = ScrollIndicatorMotion.lumaColor(1.0);
    expect(onWhite.r, closeTo(0.0764, 1e-3));
    expect(onWhite.a, closeTo(0.4, 1e-4));

    final onQuarter = ScrollIndicatorMotion.lumaColor(0.25);
    expect(onQuarter.a, closeTo(0.3, 1e-4));

    final onThreeQuarters = ScrollIndicatorMotion.lumaColor(0.75);
    expect(onThreeQuarters.a, closeTo(0.5, 1e-4));
  });
}
