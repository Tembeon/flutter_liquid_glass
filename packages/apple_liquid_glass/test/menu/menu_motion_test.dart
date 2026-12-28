import 'dart:math' as math;

import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motion/animation.dart';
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

  test('a menu closes into its capsule as that is by then, one closed on its '
      'way in goes there on the way back, and one that fades in place is there '
      'at once', () {
    MenuCapsuleSource capsule(double left) => MenuCapsuleSource(
      capsule: Rect.fromLTRB(left, 62, 386, 106),
      item: const Rect.fromLTWH(342, 62, 44, 44),
      height: 44,
      alone: false,
    );
    const step = 1 / 120;
    for (final (reduced, opened) in [
      for (final reduced in [false, true])
        for (final opened in [0.02, 0.1, 0.2, 2.0]) (reduced, opened),
    ]) {
      final reason = '${reduced ? 'reduced, ' : ''}$opened';
      final motion = MenuMotion(
        source: capsule(238),
        bounds: const Size(402, 874),
        itemCount: 3,
      )..traits = MotionTraits(reduceMotion: reduced);
      motion.open(0);
      for (var t = 0.0; t < opened; t += step) {
        motion.advance(t);
      }
      final open = motion.isOpenInFull;
      motion
        ..advance(opened)
        ..close(opened);
      var left = motion.source.shape.left;
      expect(left, 238, reason: reason);
      var most = 0.0;
      for (var t = opened; motion.isPresented; t += step) {
        motion
          ..advance(t)
          ..sourceChanged(t, capsule(290));
        final now = motion.source.shape.left;
        most = math.max(most, (now - left).abs());
        left = now;
      }
      expect(left, moreOrLessEquals(290, epsilon: 0.5), reason: reason);
      expect(most, open || reduced ? 52 : lessThan(6), reason: reason);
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

  group('as its page goes', () {
    MenuMotion open(double until) {
      final motion = _motion()..open(0);
      for (var t = 0.0; t < until; t += 1 / 120) {
        motion.advance(t);
      }
      return motion..advance(until);
    }

    test('an open menu fades where it stands, and its source comes back in its '
        'place by as much', () {
      final motion = open(3);
      expect(motion.hidesSource, isTrue);
      final MenuBlob(:rect, :radius, :scale) = motion.menuBlob;
      motion.leaveWithPage(3);
      expect(motion.hidesSource, isTrue);
      expect(motion.drawsSource, isFalse);
      var before = motion.contentOpacity;
      expect(before, moreOrLessEquals(1, epsilon: 1e-6));
      var back = motion.sourceShown;
      expect(back, moreOrLessEquals(0, epsilon: 1e-3));
      for (var t = 3 + 1 / 120; motion.isPresented; t += 1 / 120) {
        motion.advance(t);
        expect(motion.fadesInPlace, isTrue);
        final stands = motion.menuBlob;
        expect(stands.rect, rectMoreOrLessEquals(rect, epsilon: 0.01));
        expect(stands.radius, moreOrLessEquals(radius, epsilon: 0.01));
        expect(stands.scale, moreOrLessEquals(scale, epsilon: 0.01));
        expect(motion.contentOpacity, lessThanOrEqualTo(before));
        expect(before - motion.contentOpacity, lessThan(0.1), reason: '$t');
        before = motion.contentOpacity;
        expect(motion.sourceShown, greaterThanOrEqualTo(back));
        expect(motion.sourceShown - back, lessThan(0.1), reason: '$t');
        back = motion.sourceShown;
      }
      expect(back, moreOrLessEquals(1, epsilon: 0.01));
      expect(motion.presence, PresenceStatus.hidden);
    });

    test('the open menu of a capsule is gone at once, its source whole again, '
        'and the next one opens out of it', () {
      const button = Rect.fromLTWH(342, 62, 44, 44);
      for (final reduceMotion in [false, true]) {
        final motion = MenuMotion(
          source: MenuCapsuleSource(
            capsule: button,
            item: button,
            height: 44,
            alone: true,
          ),
          bounds: const Size(402, 874),
          itemCount: 3,
        )..traits = MotionTraits(reduceMotion: reduceMotion);
        var t = 0.0;
        motion
          ..pointerDown(t, button.center)
          ..pointerUp(t += 0.05)
          ..open(t);
        while (!motion.isOpenInFull) {
          motion.advance(t += 1 / 120);
          expect(t, lessThan(1));
        }
        expect(motion.isSettled, isFalse, reason: 'its springs still move');
        expect(motion.leaveWithPage(t), isFalse);
        expect(motion.presence, PresenceStatus.hidden);
        expect(motion.isPresented, isFalse);
        motion
          ..open(t)
          ..advance(t += 0.05);
        expect(motion.presence, PresenceStatus.opening);
        expect(motion.contentOpacity, lessThan(0.9));
        motion
          ..leaveWithPage(t)
          ..advance(t += 0.05);
        expect(motion.isPresented, isTrue, reason: 'it had yet to open');
        motion.advance(t + 3);
        expect(motion.presence, PresenceStatus.hidden);
      }
    });

    test('a menu still on its way in closes back into its source', () {
      final motion = open(0.1);
      final wide = motion.menuBlob.rect.width;
      motion
        ..leaveWithPage(0.1)
        ..advance(0.2);
      expect(motion.fadesInPlace, isFalse);
      expect(motion.hidesSource, isTrue);
      expect(motion.sourceShown, 0);
      expect(motion.menuBlob.rect.width, lessThan(wide));
    });

    test('a menu brought back on its way out fades in again, and the next '
        'one opens out of its source', () {
      final motion = open(1)
        ..leaveWithPage(1)
        ..advance(1.1);
      final opacity = motion.contentOpacity;
      final back = motion.sourceShown;
      expect(back, inExclusiveRange(0, 1));
      motion.open(1.1);
      expect(motion.contentOpacity, moreOrLessEquals(opacity, epsilon: 1e-6));
      expect(motion.sourceShown, moreOrLessEquals(back, epsilon: 1e-6));
      motion.advance(3);
      expect(motion.contentOpacity, moreOrLessEquals(1, epsilon: 1e-6));
      expect(motion.sourceShown, moreOrLessEquals(0, epsilon: 1e-3));
      motion
        ..close(3)
        ..advance(6);
      expect(motion.presence, PresenceStatus.hidden);
      motion
        ..open(6)
        ..advance(6.05);
      expect(motion.fadesInPlace, isFalse);
      expect(motion.hidesSource, isTrue);
      expect(motion.drawsSource, isTrue);
      expect(motion.sourceShown, 0);
    });

    test('a menu whose host answers that it is not to open does not', () {
      final motion = _motion()
        ..opens = (() => false)
        ..pointerDown(0, _button.center)
        ..pointerUp(0.05)
        ..openAfterTap(0.05);
      for (var t = 0.05; t < 2; t += 1 / 60) {
        motion.advance(t);
        expect(motion.progress, 0);
      }
      expect(motion.isOpenPending, isFalse);
      expect(motion.presence, PresenceStatus.hidden);
    });
  });
}
