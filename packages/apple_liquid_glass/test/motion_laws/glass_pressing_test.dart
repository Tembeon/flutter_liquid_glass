import 'dart:ui';

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion_laws/glass_press_motion.dart';
import 'package:flutter_test/flutter_test.dart';

const _size = Size(120, 44);
const _center = Offset(60, 22);

/// A press whose finger dragged far right and a little down, at time 1.
GlassPressMotion _leaning() {
  final press = GlassPressMotion(size: _size);
  press.pointerDown(0, _center);
  press.pointerMove(0.1, const Offset(260, 40));
  press.advance(1);
  return press;
}

void main() {
  group('pressing', () {
    test('a press at rest draws the base as it is', () {
      final press = GlassPressMotion(size: _size);
      const base = GlassFrame(
        rect: Rect.fromLTWH(4, 0, 120, 44),
        scaleX: 1.2,
        opacity: 0.5,
      );
      expect(identical(press.pressing(base), base), isTrue);
    });

    test('shifts the body by the lean, multiplies its scales and lights it, '
        'keeping the rest of the base', () {
      final press = _leaning();
      const rect = Rect.fromLTWH(4, 2, 120, 44);
      const base = GlassFrame(
        shape: LiquidOval(),
        rect: rect,
        scaleX: 1.1,
        scaleY: 0.9,
        opacity: 0.5,
        tintAmount: 0.25,
      );
      final drawn = press.pressing(base);
      expect(press.lean.dx, greaterThan(0));
      expect(drawn.rect, rect.shift(press.lean));
      expect(drawn.scaleX, 1.1 * press.scaleX);
      expect(drawn.scaleY, 0.9 * press.scaleY);
      expect(drawn.glow, press.touchGlow);
      expect(drawn.glow, isNotNull);
      expect(drawn.shape, const LiquidOval());
      expect(drawn.opacity, 0.5);
      expect(drawn.tintAmount, 0.25);
    });

    test('a body filling its box is the press box once it leans, and keeps '
        'filling it while it only lifts', () {
      final leaning = _leaning();
      expect(
        leaning.pressing(const GlassFrame()).rect,
        (Offset.zero & _size).shift(leaning.lean),
      );
      final lifting = GlassPressMotion.search(size: _size);
      lifting.pointerDown(0, _center);
      lifting.advance(0.5);
      final drawn = lifting.pressing(const GlassFrame());
      expect(drawn.rect, isNull);
      expect(drawn.scaleX, greaterThan(1));
    });

    test('is known ahead as far as what the finger did takes it', () {
      const base = GlassFrame();
      final moved = _center + const Offset(3, -2);
      for (final law in [
        FlexLaw.button,
        const FlexLaw(activationDelay: 0.04, touchDelay: 0.026),
        const FlexLaw(activationDelay: 0.05),
      ]) {
        for (final up in [0.008, 0.031, 0.06, 0.2, double.infinity]) {
          GlassPressMotion pressed({required double until}) {
            final press = GlassPressMotion(size: _size, law: law)
              ..pointerDown(0, _center);
            if (0.004 <= until) press.pointerMove(0.004, moved);
            if (up <= until) press.pointerUp(up, moved);
            return press..advance(until);
          }

          for (final now in [0.0, 0.004, 0.01, 0.03, 0.05, 0.07, 0.1, 0.2]) {
            final press = pressed(until: now);
            final frames = press.selectPressing(base);
            for (var ahead = 0.004; ahead < 0.2; ahead += 0.004) {
              final then = pressed(until: now)..advance(now + ahead);
              final drawn = then.pressing(base);
              final known = glassFrameAt(frames, now + ahead);
              for (final (value, drawn) in [
                (known.rect?.left ?? 0.0, drawn.rect?.left ?? 0.0),
                (known.scaleX, drawn.scaleX),
                (known.scaleY, drawn.scaleY),
              ]) {
                expect(
                  value,
                  moreOrLessEquals(drawn, epsilon: 1e-6),
                  reason: '$law, up at $up, $ahead ahead of $now',
                );
              }
            }
            expect(press.now, now);
          }
        }
      }
    });

    test('an outline body draws as it is', () {
      final press = _leaning();
      final base = GlassFrame(
        outline: GlassOutline(Path()..addRect(Offset.zero & _size)),
      );
      expect(identical(press.pressing(base), base), isTrue);
    });

    test('the content form follows the same lean and scales', () {
      final press = _leaning();
      final content = press.selectContent();
      expect(content.offset.value, press.lean);
      expect(content.scaleX.value, press.scaleX);
      expect(content.scaleY.value, press.scaleY);
    });
  });

  test("a law's own spring carries the lift and the release", () {
    const spring = Spring.response(
      0.5,
      dampingRatio: 0.9,
      tracking: Spring.response(0.2, dampingRatio: 0.7),
    );
    final press = GlassPressMotion(
      size: _size,
      law: FlexLawInternal.fitted(stretches: false, spring: spring),
    );
    final lift = MotionValue<double>(1);
    press.pointerDown(0, _center);
    lift.retarget(0, press.liftedScale, spring: spring.trackingSpring);
    press.advance(0.1);
    expect(press.scale, moreOrLessEquals(lift.valueAt(0.1), epsilon: 1e-12));
    press.pointerUp(0.3, _center);
    lift.retarget(0.3, 1, spring: spring);
    press.advance(0.4);
    expect(press.scale, moreOrLessEquals(lift.valueAt(0.4), epsilon: 1e-12));
  });
}
