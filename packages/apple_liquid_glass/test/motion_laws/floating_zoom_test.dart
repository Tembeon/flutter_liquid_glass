import 'dart:math' as math;

import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

// A sheet that rests at half the screen's height, out of a source that is not
// glass and back into it.

const _size = Size(402, 874);
const _rest = Rect.fromLTWH(8, 415, 386, 451);
const _card = Rect.fromLTWH(40, 279, 160, 100);
const _radius = 16.0;
const _period = 1 / 120;

/// How much of its way a spring of [response] and [ratio] has gone [t] after it
/// set off from rest.
double _gone(double t, double response, double ratio) {
  if (t <= 0) return 0;
  final omega = 2 * math.pi / response;
  final damped = omega * math.sqrt(1 - ratio * ratio);
  return 1 -
      math.exp(-ratio * omega * t) *
          (math.cos(damped * t) +
              ratio * omega / damped * math.sin(damped * t));
}

class _Sheet({
  final Rect source = _card,
  final double radius = _radius,
  GlassSheetDetent detent = GlassSheetDetent.medium,
}) {
  this {
    motion
      ..displayRadius = 62
      ..sourceMoved(0, geometry(source))
      ..layout(
        0,
        SheetLayout(
          size: _size,
          detents: [detent],
          selected: detent,
          padding: const EdgeInsets.only(top: 62, bottom: 34),
        ),
      )
      ..open(0);
  }

  final motion = SheetMotion.presented(clock: ManualMotionClock());
  double t = 0;

  SourceGeometry geometry(Rect at) => SourceGeometry(
    rect: at,
    borderRadius: BorderRadius.circular(radius),
    laidOutSize: at.size,
  );

  void step() => motion.advance(t += _period);

  void settle() {
    for (var i = 0; i < 240; i++) {
      step();
    }
    expect(motion.zoom, isNull);
  }

  void dragDown(double by) {
    motion
      ..press(t)
      ..dragStart(t, 0);
    for (var i = 1; i <= 20; i++) {
      step();
      motion.dragUpdate(t, by * i / 20);
    }
  }
}

void main() {
  test('it comes out on springs of its center and its size', () {
    final sheet = _Sheet();
    var widest = 0.0;
    for (var i = 0; i < 48; i++) {
      final rect = sheet.motion.zoom!.rect;
      final size = _gone(sheet.t, 0.4, 0.78);
      final center = _gone(sheet.t, 0.34, 0.79);
      expect(
        rect,
        rectMoreOrLessEquals(
          Rect.fromCenter(
            center: Offset.lerp(_card.center, _rest.center, center)!,
            width: _card.width + (_rest.width - _card.width) * size,
            height: _card.height + (_rest.height - _card.height) * size,
          ),
          epsilon: 0.5,
        ),
        reason: '${sheet.t}',
      );
      widest = math.max(widest, rect.width);
      sheet.step();
    }
    expect(widest, greaterThan(_rest.width + 3));
    sheet.settle();
  });

  test('it goes back by itself on springs of its size and its center', () {
    final sheet = _Sheet()..settle();
    final start = sheet.t;
    sheet.motion.dismiss(start);
    for (var i = 0; i < 36; i++) {
      final t = sheet.t - start;
      final size = _gone(t, 0.305, 0.78);
      final center = _gone(t - 0.03, 0.397, 0.79);
      expect(
        sheet.motion.zoom!.rect,
        rectMoreOrLessEquals(
          Rect.fromCenter(
            center: Offset.lerp(_rest.center, _card.center, center)!,
            width: _rest.width + (_card.width - _rest.width) * size,
            height: _rest.height + (_card.height - _rest.height) * size,
          ),
          epsilon: 0.5,
        ),
        reason: '$t',
      );
      sheet.step();
    }
  });

  for (final (name, source, radius) in [
    ('a card', _card, _radius),
    ('a circle', const Rect.fromLTWH(40, 279, 44, 44), 22.0),
    ('a square card', const Rect.fromLTWH(200, 500, 180, 120), 0.0),
  ]) {
    test('out of $name it is a capsule while it is small', () {
      final sheet = _Sheet(source: source, radius: radius);
      final first = sheet.motion.zoom!;
      expect(first.rect, source);
      expect(first.borderRadius.topLeft.x, radius);

      void expectRound({required double from, required double to}) {
        final SheetZoom(:rect, :borderRadius, :reach) = sheet.motion.zoom!;
        if (reach < from || reach > to) return;
        for (final corner in [borderRadius.topLeft, borderRadius.bottomLeft]) {
          expect(
            corner.x,
            moreOrLessEquals(rect.shortestSide / 2, epsilon: 0.01),
            reason: '$reach',
          );
        }
      }

      while (sheet.motion.zoom != null && sheet.t < 2) {
        expectRound(from: 0.2, to: 0.6);
        sheet.step();
      }
      final BorderRadius(:topLeft, :bottomLeft) = sheet.motion.borderRadius;
      expect(bottomLeft.x, 54);
      expect(topLeft.x, lessThan(54));

      sheet.motion.dismiss(sheet.t);
      while (!sheet.motion.isDismissed) {
        expectRound(from: 0.2, to: 0.5);
        sheet.step();
        expect(sheet.t, lessThan(5));
      }
      final last = sheet.motion.zoom!;
      expect(last.rect, rectMoreOrLessEquals(source, epsilon: 1));
      expect(
        last.borderRadius.topLeft.x,
        moreOrLessEquals(radius, epsilon: 1),
      );
    });
  }

  test('sent back on its way out, it goes on from where it is', () {
    for (final at in [3, 8, 15, 30]) {
      final sheet = _Sheet();
      for (var i = 0; i < at; i++) {
        sheet.step();
      }
      final before = sheet.motion.zoom!;
      sheet.motion.dismiss(sheet.t);
      final after = sheet.motion.zoom!;
      expect(after.rect, rectMoreOrLessEquals(before.rect, epsilon: 0.01));
      expect(
        after.borderRadius.topLeft.x,
        moreOrLessEquals(before.borderRadius.topLeft.x, epsilon: 0.01),
      );
      while (!sheet.motion.isDismissed) {
        final last = sheet.motion.zoom!;
        sheet.step();
        final next = sheet.motion.zoom!;
        expect(
          (next.borderRadius.topLeft.x - last.borderRadius.topLeft.x).abs(),
          lessThan(40),
        );
        expect(sheet.t, lessThan(5));
      }
    }
  });

  test('a source that grows as the sheet goes back leaves its center its '
      'delay', () {
    final sheet = _Sheet()..settle();
    final start = sheet.t;
    sheet.motion.dismiss(start);
    sheet.step();
    final center = sheet.motion.zoom!.rect.center;
    expect(center, offsetMoreOrLessEquals(_rest.center, epsilon: 0.1));
    final wide = Rect.fromCenter(center: _card.center, width: 240, height: 90);
    sheet.motion.sourceMoved(sheet.t, sheet.geometry(wide));
    sheet.step();
    expect(sheet.t - start, lessThan(0.03));
    expect(
      sheet.motion.zoom!.rect.center,
      offsetMoreOrLessEquals(_rest.center, epsilon: 0.1),
    );
    while (!sheet.motion.isDismissed) {
      sheet.step();
      expect(sheet.t, lessThan(5));
    }
    expect(
      sheet.motion.zoom!.rect,
      rectMoreOrLessEquals(wide, epsilon: 1),
    );
  });

  test('a finger keeps its corners and sends it back on its own springs', () {
    final sheet = _Sheet()..settle();
    sheet.dragDown(200);
    final held = sheet.motion.zoom!;
    expect(
      held.borderRadius.bottomLeft.x / held.rect.width,
      moreOrLessEquals(54 / _size.width, epsilon: 0.001),
    );
    sheet.motion.dragEnd(sheet.t, 0);
    final start = sheet.t;
    final from = sheet.motion.zoom!.rect.width;
    var narrowest = double.infinity;
    while (!sheet.motion.isDismissed) {
      sheet.step();
      narrowest = math.min(narrowest, sheet.motion.zoom!.rect.width);
      expect(sheet.t, lessThan(5));
    }
    expect(from, greaterThan(_card.width));
    expect(sheet.t - start, greaterThan(0.3));
    expect(narrowest, lessThan(_card.width));
  });

  test('a sheet that docks does not pass where it rests', () {
    final sheet = _Sheet(detent: GlassSheetDetent.large);
    for (;;) {
      final zoom = sheet.motion.zoom;
      if (zoom == null) break;
      expect(zoom.rect.width, lessThanOrEqualTo(_size.width + 0.01));
      sheet.step();
      expect(sheet.t, lessThan(5));
    }
  });
}
