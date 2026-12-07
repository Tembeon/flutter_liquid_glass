import 'dart:ui';

import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:flutter_test/flutter_test.dart';

const _spring = Spring.response(0.35, dampingRatio: 0.8);
const _tall = Spring.response(0.6);

final class _Frame(final RectSprings _springs) extends Motion {
  late final rect = own(MotionRect(Rect.zero, springs: _springs));
}

void main() {
  test('one spring for all moves as a MotionValue<Rect>', () {
    final m = _Frame(const RectSprings.all(_spring));
    final twin = MotionValue<Rect>(Rect.zero, spring: _spring);
    const to = Rect.fromLTWH(20, 40, 100, 60);
    m.rect.retarget(0, to);
    twin.retarget(0, to);
    for (final t in [0.05, 0.2, 0.5]) {
      final a = m.rect.valueAt(t);
      final b = twin.valueAt(t);
      expect(a.left, moreOrLessEquals(b.left, epsilon: 1e-9));
      expect(a.top, moreOrLessEquals(b.top, epsilon: 1e-9));
      expect(a.right, moreOrLessEquals(b.right, epsilon: 1e-9));
      expect(a.bottom, moreOrLessEquals(b.bottom, epsilon: 1e-9));
    }
    expect(m.rect.target, to);
  });

  test("under its motion's Reduce Motion every axis moves on its "
      "spring's reduced form", () {
    const reduced = Spring.response(0.15);
    final m = _Frame(
      const RectSprings.all(
        Spring.response(0.35, dampingRatio: 0.8, reduced: reduced),
      ),
    )..traits = const MotionTraits(reduceMotion: true);
    final twin = MotionValue<Rect>(Rect.zero, spring: reduced);
    const to = Rect.fromLTWH(20, 40, 100, 60);
    m.rect.retarget(0, to);
    twin.retarget(0, to);
    final a = m.rect.valueAt(0.05);
    final b = twin.valueAt(0.05);
    expect(a.left, moreOrLessEquals(b.left, epsilon: 1e-9));
    expect(a.width, moreOrLessEquals(b.width, epsilon: 1e-9));
    expect(a.height, moreOrLessEquals(b.height, epsilon: 1e-9));
  });

  test('setVelocity gives the center and the size a velocity where they '
      "stand, keeping the target, and velocityAt reads it, as each axis's "
      'MotionValue does', () {
    final m = _Frame(const RectSprings.all(_spring));
    final center = MotionValue<Offset>(const Offset(10, 20), spring: _spring);
    final width = MotionValue<double>(20, spring: _spring);
    const from = Rect.fromLTWH(0, 10, 20, 20);
    const to = Rect.fromLTWH(100, 40, 60, 40);
    m.rect
      ..snap(0, from)
      ..retarget(0, to)
      ..setVelocity(
        0,
        const RectVelocity(center: Offset(300, -50), size: Size(80, 0)),
      );
    center
      ..retarget(0, to.center)
      ..setVelocity(0, const Offset(300, -50));
    width
      ..retarget(0, to.width)
      ..setVelocity(0, 80);
    for (final t in [0.0, 0.05, 0.2]) {
      final rect = m.rect.valueAt(t);
      expect(rect.center.dx, moreOrLessEquals(center.valueAt(t).dx));
      expect(rect.center.dy, moreOrLessEquals(center.valueAt(t).dy));
      expect(rect.width, moreOrLessEquals(width.valueAt(t)));
      final velocity = m.rect.velocityAt(t);
      expect(
        velocity.center.dx,
        moreOrLessEquals(center.velocityAt(t).dx, epsilon: 1e-9),
      );
      expect(
        velocity.center.dy,
        moreOrLessEquals(center.velocityAt(t).dy, epsilon: 1e-9),
      );
      expect(
        velocity.size.width,
        moreOrLessEquals(width.velocityAt(t), epsilon: 1e-9),
      );
    }
    expect(m.rect.velocityAt(0), isNot(RectVelocity.zero));
    expect(m.rect.target, to);
  });

  test('each axis moves on its own spring', () {
    final m = _Frame(const RectSprings(center: _spring, height: _tall));
    final height = MotionValue<double>(0, spring: _tall);
    final center = MotionValue<Offset>(Offset.zero, spring: _spring);
    m.rect.retarget(0, const Rect.fromLTWH(0, 0, 80, 80));
    height.retarget(0, 80);
    center.retarget(0, const Offset(40, 40));
    final r = m.rect.valueAt(0.15);
    expect(r.height, moreOrLessEquals(height.valueAt(0.15), epsilon: 1e-9));
    expect(
      r.center.dx,
      moreOrLessEquals(center.valueAt(0.15).dx, epsilon: 1e-9),
    );
    expect(m.rect.restTime(), height.restTime(MotionRest.length));
  });

  test('a delayed retarget is due, and the rect rests after it', () {
    final m = _Frame(const RectSprings.all(_spring));
    m.rect.retarget(0, const Rect.fromLTWH(0, 0, 10, 10), delay: 0.3);
    expect(m.rect.dueAfter(0), 0.3);
    expect(m.rect.restTime(), isNull);
    m.advance(3);
    expect(m.isSettled, isTrue);
    m.settle();
    expect(m.rect.valueAt(3), const Rect.fromLTWH(0, 0, 10, 10));
  });
}
