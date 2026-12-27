import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/onset.dart';

void main() {
  tearDown(() => MotionTraits.debugPlatformOverride = null);

  test('under Reduce Motion the bar turns into the field on the reduced '
      'morph, critically damped at 0.15 s', () {
    MotionTraits.debugPlatformOverride = const MotionTraits(
      reduceMotion: true,
    );
    final motion = SearchTabMotion(
      open: false,
      clock: ManualMotionClock(frameRate: 60),
    );
    motion.turn(1, open: true);
    motion.advance(1.05);
    expect(
      motion.morph,
      moreOrLessEquals(criticalStep(0.15, 0.05), epsilon: 1e-3),
    );
  });

  for (final (name, traits) in [
    ('the plain morph', const MotionTraits()),
    ('the reduced one', const MotionTraits(reduceMotion: true)),
  ]) {
    for (final rate in [60.0, 120.0]) {
      test('the field shows and the circle takes taps once each, as the morph '
          'has come to rest, not where it flies through its end ($name, '
          '${rate.round()} Hz)', () {
        MotionTraits.debugPlatformOverride = traits;
        final motion = SearchTabMotion(
          open: false,
          clock: ManualMotionClock(frameRate: rate),
        );
        expect((motion.resting, motion.settled), (true, false));

        // What each frame of [seconds] after a turn at [from] answers.
        List<({bool resting, bool settled})> turn(
          double from, {
          required bool open,
          double seconds = 1,
        }) {
          motion.turn(from, open: open);
          return [
            for (var i = 1; i <= (seconds * rate).round(); i++)
              () {
                motion.advance(from + i / rate);
                return (resting: motion.resting, settled: motion.settled);
              }(),
          ];
        }

        void once(Iterable<bool> frames) {
          expect(frames.first, isFalse);
          expect(frames.skipWhile((shown) => !shown), isNotEmpty);
          expect(frames.skipWhile((shown) => !shown), everyElement(isTrue));
        }

        final opened = turn(1, open: true);
        once(opened.map((frame) => frame.settled));
        expect(opened.map((frame) => frame.resting), everyElement(isFalse));
        final closed = turn(3, open: false);
        once(closed.map((frame) => frame.resting));
        expect(closed.map((frame) => frame.settled), everyElement(isFalse));

        // Turned back on its way.
        for (final (i, share) in [0.05, 0.1, 0.15, 0.2, 0.3].indexed) {
          final from = 5.0 + 2 * i;
          turn(from, open: true, seconds: share);
          once(
            turn(from + share, open: false).map((frame) => frame.resting),
          );
        }
      });
    }
  }
}
