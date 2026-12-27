import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/menu_values.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

const _button = Rect.fromLTWH(24, 80, 44, 44);

MenuMotion _motion() => MenuMotion(
  source: MenuSource(_button),
  bounds: const Size(402, 874),
  itemCount: 3,
);

void main() {
  test("a menu's motion asks for every vsync of a 120 Hz display: the "
      "device's rows step at 120 Hz (menu-button.md)", () {
    expect(_motion().needsFullFrameRate, isTrue);
  });

  test('a frame a hair earlier draws the kicks a hair earlier', () {
    MenuMotion closing() => _motion()
      ..open(0)
      ..advance(1)
      ..close(1);
    const hair = 0.00002;
    final onTime = closing();
    final early = closing();
    var peak = 0.0;
    for (var frame = 1; frame < 60; frame++) {
      final time = 1 + frame / 125;
      onTime.advance(time);
      early.advance(time - hair);
      final reason = '$time';
      // The menu's sets off at some 2000 points a second.
      expect(early.menuKick, closeTo(onTime.menuKick, 0.05), reason: reason);
      expect(
        early.buttonKick,
        closeTo(onTime.buttonKick, 0.05),
        reason: reason,
      );
      peak = math.max(peak, onTime.menuKick.abs());
    }
    expect(peak, greaterThan(10));
  });

  test('a close from code starts at the time it is given, and the menu is '
      'gone once the close has run', () {
    final motion = _motion();
    motion.open(0);
    motion.advance(1);
    motion.close(1.1);
    expect(motion.now, 1.1);
    expect(motion.isClosing, isTrue);
    motion.advance(3);
    expect(motion.isPresented, isFalse);
  });

  test('a menu as large as the screen closes into a small source without '
      'turning inside out', () {
    for (final opened in const [0.05, 0.1, 0.2, 0.3, 2.0]) {
      final motion = MenuMotion(
        source: MenuSource(const Rect.fromLTWH(100, 80, 48, 24)),
        bounds: const Size(874, 402),
        itemCount: 12,
        metrics: GlassMenuMetrics.ios.scaled(
          titleSize: 40,
          availableWidth: 874,
        ),
      );
      motion.open(0);
      for (var t = 0.0; t < opened; t += 1 / 120) {
        motion.advance(t);
      }
      motion.close(opened);
      for (var t = opened; t < opened + 2; t += 1 / 120) {
        motion.advance(t);
        final MenuBlob(:rect, :radius, :scale) = motion.menuBlob;
        final reason = '$t after $opened';
        expect(rect.width, greaterThanOrEqualTo(0), reason: reason);
        expect(rect.height, greaterThanOrEqualTo(0), reason: reason);
        expect(radius, greaterThanOrEqualTo(0), reason: reason);
        expect(scale, greaterThan(0), reason: reason);
      }
    }
  });

  test('the rows of a menu closed on its way in fade no faster than those of '
      'the open menu', () {
    double most(int opened) {
      final motion = _motion()
        ..open(0)
        ..advance(opened / 60)
        ..close(opened / 60);
      var step = 0.0;
      for (var i = 1; i < 60; i++) {
        final last = motion.contentOpacity;
        motion.advance((opened + i) / 60);
        step = math.max(step, last - motion.contentOpacity);
      }
      return step;
    }

    final open = most(60);
    expect(open, moreOrLessEquals(0.2, epsilon: 0.01));
    for (var opened = 1; opened < 60; opened++) {
      expect(most(opened), lessThan(open + 0.001), reason: '$opened frames');
    }
  });

  test('a menu asked to leave while a tap still waits to open it does not '
      'open', () {
    final motion = _motion()
      ..pointerDown(0, _button.center)
      ..pointerUp(0.05)
      ..openAfterTap(0.05);
    expect(motion.isOpenPending, isTrue);
    motion.leave(0.06);
    expect(motion.isOpenPending, isFalse);
    for (var t = 0.06; t < 2; t += 1 / 60) {
      motion.advance(t);
      expect(motion.progress, 0);
    }
    expect(motion.presence, PresenceStatus.hidden);
  });
}
