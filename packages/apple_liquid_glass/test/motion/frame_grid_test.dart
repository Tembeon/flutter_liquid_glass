import 'package:apple_liquid_glass/src/motion/animation/frame_grid.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the frame grid snaps within its reach and restarts outside it', () {
    final grid = FrameGrid(displayPeriod: () => 1 / 60);
    var t = 1.0;
    for (var i = 0; i < 4; i++) {
      expect(grid.snap(t), t);
      t += 0.016;
    }
    expect(grid.period, moreOrLessEquals(0.016, epsilon: 1e-12));
    final anchor = t - 0.016;
    expect(
      grid.snap(t + 0.0004),
      moreOrLessEquals(anchor + 0.016, epsilon: 1e-12),
    );
    expect(
      grid.snap(t + 0.032 - 0.0003),
      moreOrLessEquals(anchor + 0.048, epsilon: 1e-12),
    );
    expect(grid.snap(t + 0.032 + 0.016 + 0.004), t + 0.052);
    expect(grid.snap(t + 0.5), t + 0.5);
    final period = grid.period;
    expect(
      grid.snap(t + 0.5 + period + 0.0002),
      moreOrLessEquals(t + 0.5 + period, epsilon: 1e-12),
    );
  });

  group("the display's period spaces the grid before three steady steps:", () {
    test('a stamp that jitters lands on its node, a dropped frame too', () {
      final grid = FrameGrid(displayPeriod: () => 1 / 60);
      expect(grid.period, 1 / 60);
      expect(grid.snap(1), 1);
      expect(grid.snap(1 + 1 / 60 + 0.00004), closeTo(1 + 1 / 60, 1e-12));
      expect(grid.snap(1 + 3 / 60 - 0.00006), closeTo(1 + 3 / 60, 1e-12));
      expect(grid.period, 1 / 60);
    });

    test('frames of half its rate land on every other node', () {
      final grid = FrameGrid(displayPeriod: () => 1 / 120);
      grid.snap(1);
      for (var frame = 1; frame < 4; frame++) {
        final jitter = frame.isOdd ? 0.00003 : -0.00002;
        expect(
          grid.snap(1 + frame / 60 + jitter),
          closeTo(1 + frame / 60, 1e-12),
        );
      }
      expect(grid.period, closeTo(1 / 60, 0.0001));
    });

    test(
      'frames of another rate keep their times and give the grid theirs',
      () {
        final grid = FrameGrid(displayPeriod: () => 1 / 60);
        for (var frame = 0; frame < 4; frame++) {
          expect(grid.snap(1 + frame * 0.016), 1 + frame * 0.016);
        }
        expect(grid.period, closeTo(0.016, 1e-12));
      },
    );
  });
}
