import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/src/motion_laws/small_lens_motion.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/switch_lift.dart';

void main() {
  test('a re-lift carries the progress and the size on at their landing '
      'velocity', () {
    final lens = thumbLens(frameRate: 120);
    lens.lift(0);
    lens.unlift(0.3);
    lens.advance(0.4);
    const dt = 1e-6;
    final value = lens.progress(0.4);
    final velocity = (value - lens.progress(0.4 - dt)) / dt;
    final at = 0.4 + lens.sizeLag;
    final width = lens.size(at).width;
    final sizeVelocity = (width - lens.size(at - dt).width) / dt;
    lens.lift(0.4);
    expect(lens.progress(0.4), value);
    expect((lens.progress(0.4 + dt) - value) / dt, closeTo(velocity, 0.01));
    expect(lens.size(at).width, width);
    expect((lens.size(at + dt).width - width) / dt, closeTo(sizeVelocity, 0.1));
  });

  test('a frame draws the lens at its center, lifted, stretched and lagging, '
      'and a mirrored one the other way', () {
    var x = 0.0;
    final lens = SmallLensMotion(
      restSize: const Size(28, 28),
      liftedSize: const Size(44, 40),
      position: (t) => x = 3000 * t * t,
      clock: ManualMotionClock(frameRate: 120),
    );
    const center = Offset(100, 14);
    final rest = lens.frameAt(0, center);
    expect(rest.rect, Rect.fromCenter(center: center, width: 28, height: 28));
    expect(rest.lift, 0);

    lens
      ..lift(0)
      ..follow(0);
    for (var i = 1; i <= 24; i++) {
      lens.advance(i / 120);
    }
    const t = 0.2;
    expect(x, isNonZero);
    final lag = lens.shift(t);
    expect(lag, isNonZero);
    final frame = lens.frameAt(t, center);
    final size = lens.size(t);
    expect(
      frame.rect,
      rectMoreOrLessEquals(
        Rect.fromCenter(
          center: center.translate(lag, 0),
          width: size.width * lens.scaleX(t),
          height: size.height * lens.scaleY(t),
        ),
      ),
    );
    expect(frame.lift, lens.progress(t).clamp(0, 1));
    expect(
      lens.frameAt(t, center, mirrored: true).rect,
      rectMoreOrLessEquals(frame.rect!.translate(-2 * lag, 0)),
    );
  });

  test('extreme position samples never invert the small lens', () {
    final lens = SmallLensMotion(
      restSize: GlassSwitchMetrics.ios.thumbSize,
      liftedSize: GlassSwitchMetrics.ios.liftedThumbSize,
      position: (t) => t < 0.1 ? 0 : 1000000,
      clock: ManualMotionClock(frameRate: 120),
    );
    lens.follow(0);
    for (var i = 1; i <= 60; i++) {
      lens.advance(i / 120);
      expect(lens.scaleY(i / 120), greaterThan(0));
    }
  });
}
