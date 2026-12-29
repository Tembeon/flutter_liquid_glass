import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion_laws/bar_transition.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('under Reduce Motion a bar change keeps the spring of the toolbar '
      'container, 0.416 s and damping 0.75, its items appearing at full size, '
      'unblurred and unswollen', () {
    for (final spec in [
      BarTransition.standard,
      BarTransition.navigation,
    ]) {
      expect(
        spec.frameAnimation.resolve(reduceMotion: true),
        const Spring.response(0.416, dampingRatio: 0.75),
      );
      expect(
        spec.contentAnimation.resolve(reduceMotion: true),
        const Spring.response(0.416, dampingRatio: 0.75),
      );
      final reduced = spec.reduced;
      expect(reduced.appearScale, 1);
      expect(reduced.appearBlur, 0);
      expect(reduced.pulseScaleFor(44), 1);
      expect(reduced.pulseScaleFor(400), 1);
      expect(reduced.frameDelay, spec.frameDelay);
      expect(reduced.segmentDelay, spec.segmentDelay);
      expect(reduced.oversizedInPlace, spec.oversizedInPlace);
    }
  });
}
