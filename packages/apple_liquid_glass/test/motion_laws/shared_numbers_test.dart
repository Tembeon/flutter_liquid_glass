import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/src/motion_laws/bar_transition.dart';
import 'package:apple_liquid_glass/src/motion_laws/date_picker_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/island_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/segment_highlight_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/slider_motion.dart';
import 'package:flutter_test/flutter_test.dart';

// One thing UIKit does, measured for two laws that each keep its numbers: a
// new measurement of one is one of the other too.
void main() {
  test("a toolbar's capsules swell as the partners of its islands do", () {
    const bar = BarTransition.standard;
    const partner = GlassPartnerMotionStyle.toolbar;
    expect(
      (
        bar.pulseUpSpring,
        bar.pulseHeightDownSpring,
        bar.pulseHeightDownDelay,
        bar.pulseWidthDownSpring,
        bar.pulseWidthDownDelay,
        bar.pulseMaxScale,
        bar.pulseMaxPoints,
      ),
      (
        partner.pulseUp,
        partner.pulseHeightDown,
        partner.pulseHeightDownDelay,
        partner.pulseWidthDown,
        partner.pulseWidthDownDelay,
        partner.pulseMaxScale,
        partner.pulseMaxPoints,
      ),
    );
    for (final length in [20.0, 44.0, 120.0, 300.0]) {
      final root = partner.pulseRoot(length);
      expect(
        bar.pulseScaleFor(length),
        moreOrLessEquals(root * root, epsilon: 1e-12),
      );
    }
  });

  test('a compact date label dims as a pressed segment does', () {
    expect(
      (DatePickerTuning.highlightDuration, DatePickerTuning.highlightCurve),
      (SegmentHighlightMotion.dimDuration, SegmentHighlightMotion.curve),
    );
  });

  test("a slider's drag begins past UIKit's pan hysteresis", () {
    expect(SliderMotion.panSlop, InteractionSession.panHysteresis);
  });
}
