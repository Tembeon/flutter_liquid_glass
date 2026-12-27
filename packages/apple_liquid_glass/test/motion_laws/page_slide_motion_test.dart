import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/src/motion_laws/navigation_motion.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

// A push's start speed over a whole width, in widths a second.
const _pushSpeed = 8.77;

PageSlideMotion _pushed({bool crossFades = false}) {
  final motion = PageSlideMotion(clock: ManualMotionClock(frameRate: 60))
    ..traits = MotionTraits(reduceMotion: crossFades);
  motion.open(0);
  motion.start(0);
  return motion;
}

double _speed(PageSlideMotion motion, double t) {
  const h = 1e-4;
  motion.advance(t);
  final at = motion.progress;
  motion.advance(t + h);
  return (motion.progress - at) / h;
}

void main() {
  test('a pop asked mid-push turns the page around where it is, from 8.77 '
      'times the share of the width it has left', () {
    final motion = _pushed();
    motion.advance(0.1);
    final at = motion.progress;
    expect(at, inInclusiveRange(0.6, 0.9));
    motion.leave(0.1);
    expect(
      _speed(motion, 0.1),
      moreOrLessEquals(-_pushSpeed * at, epsilon: 0.1),
    );
  });

  test('a pop asked before the push starts waits for it: the push runs in '
      'full, then the pop from rest, as iOS queues them', () {
    final motion = PageSlideMotion(clock: ManualMotionClock(frameRate: 60));
    double? deferred;
    motion
      ..onDeferredLeave = ((t) => deferred = t)
      ..open(0);
    expect(motion.awaitsStart, isTrue);
    expect(motion.leave(0), isTrue);
    expect(motion.presence, PresenceStatus.leaving);
    motion.advance(0.01);
    expect(motion.presence, PresenceStatus.leaving);
    expect(motion.awaitsStart, isTrue);
    motion.start(0.02);
    expect(motion.awaitsStart, isFalse);
    expect(_speed(motion, 0.02), moreOrLessEquals(_pushSpeed, epsilon: 0.1));
    var t = 0.02;
    var atPop = 0.0;
    while (deferred == null && t < 3) {
      t += 1e-3;
      motion.advance(t);
      atPop = motion.progress;
      expect(motion.presence, PresenceStatus.leaving);
    }
    final end = deferred!;
    expect(end, greaterThan(0.3));
    expect(atPop, moreOrLessEquals(1, epsilon: 1e-2));
    expect(_speed(motion, t), moreOrLessEquals(-_pushSpeed, epsilon: 0.5));
    motion.advance(end + 3);
    expect(motion.progress, moreOrLessEquals(0, epsilon: 1e-3));
    expect(motion.presence, PresenceStatus.hidden);
  });

  test('a page that is out stays while something in its place has yet to go, '
      'and one that comes back is there at once', () {
    final stays = ValueNotifier(true);
    addTearDown(stays.dispose);
    final motion = _pushed()
      ..advance(1)
      ..leave(1)
      ..staysFor = stays
      ..advance(3);
    final presence = motion.select((m) => m.presence);
    final heard = <PresenceStatus>[];
    void hear() => heard.add(presence.value);
    presence.addListener(hear);
    addTearDown(() => presence.removeListener(hear));
    expect(motion.progress, moreOrLessEquals(0, epsilon: 1e-3));
    expect(motion.presence, PresenceStatus.leaving);
    stays.value = false;
    (motion.clock as ManualMotionClock).advanceTo(3.1);
    expect(heard, [PresenceStatus.hidden]);
    motion.staysFor = null;
    stays.value = true;
    expect(motion.presence, PresenceStatus.hidden);

    final back = _pushed()..staysFor = stays;
    back.advance(3);
    expect(back.presence, PresenceStatus.shown);
    back.staysFor = null;
  });

  test('a page shown in place serves a leave that waited for it at once', () {
    final motion = PageSlideMotion(clock: ManualMotionClock(frameRate: 60));
    double? deferred;
    motion
      ..onDeferredLeave = ((t) => deferred = t)
      ..open(0)
      ..leave(0)
      ..showInPlace(0.02);
    expect(deferred, 0.02);
    expect(motion.presence, PresenceStatus.leaving);
    motion.advance(3);
    expect(motion.presence, PresenceStatus.hidden);
  });

  test('a finger catches a page returning from a let-go pop where it is', () {
    final motion = _pushed();
    motion.advance(1);
    expect(motion.hold(1), moreOrLessEquals(0, epsilon: 1e-3));
    motion.drag(1, 0.3);
    motion.release(1, pops: false, velocity: 0);
    motion.advance(1.05);
    final at = motion.progress;
    expect(at, inExclusiveRange(0.7, 1));
    expect(motion.takesSwipe, isTrue);
    final out = motion.hold(1.05);
    expect(out, moreOrLessEquals(1 - at));
    motion.drag(1.05, out);
    motion.advance(1.05);
    expect(motion.progress, moreOrLessEquals(at));
    motion.drag(1.06, out + 0.1);
    motion.advance(1.06);
    expect(motion.progress, moreOrLessEquals(at - 0.1));
  });

  test('a pop during a cross-fade waits for its end, and no finger takes '
      'the page meanwhile', () {
    final motion = _pushed(crossFades: true);
    motion.advance(0.2);
    final at = motion.progress;
    expect(motion.takesSwipe, isFalse);
    motion.leave(0.2);
    motion.advance(0.3);
    expect(motion.progress, greaterThan(at));
    expect(motion.presence, PresenceStatus.leaving);
    motion.advance(0.51);
    expect(motion.progress, 1);
    motion.advance(0.7);
    expect(motion.progress, lessThan(1));
    motion.advance(1.2);
    expect(motion.progress, 0);
    expect(motion.presence, PresenceStatus.hidden);
  });

  test('a pop during a cross-fade waits for its end and cross-fades too though '
      'Reduce Motion went off meanwhile', () {
    final motion = _pushed(crossFades: true)
      ..advance(0.12)
      ..traits = const MotionTraits()
      ..leave(0.12);
    final same = _pushed(crossFades: true)
      ..advance(0.12)
      ..leave(0.12);
    expect(motion.crossFades, isTrue);
    for (var t = 0.12; t < 1.2; t += 1 / 60) {
      motion.advance(t);
      same.advance(t);
      expect(motion.crossFade, same.crossFade, reason: '$t');
    }
    expect(motion.presence, PresenceStatus.hidden);
    expect(motion.crossFades, isFalse);
  });

  test(
    'what waited for a cross-fade goes once, by a cross-fade too where Reduce '
    'Motion went off meanwhile, and the page can be popped after it',
    () {
      final motion = _pushed(crossFades: true)
        ..advance(1)
        ..leave(1)
        ..advance(1.1)
        ..open(1.1)
        ..start(1.1)
        ..traits = const MotionTraits();
      for (var t = 1.1; t < 4; t += 1 / 60) {
        motion.advance(t);
      }
      expect(motion.progress, moreOrLessEquals(1, epsilon: 1e-3));
      motion.leave(4);
      for (var t = 4.0; t < 6; t += 1 / 60) {
        motion.advance(t);
      }
      expect(motion.progress, moreOrLessEquals(0, epsilon: 1e-3));
      expect(motion.presence, PresenceStatus.hidden);
    },
  );

  test('a page put back in its fade-out and popped again in it fades out at '
      'its pace, once', () {
    final leaving = _pushed(crossFades: true)
      ..advance(1)
      ..leave(1);
    final same = _pushed(crossFades: true)
      ..advance(1)
      ..leave(1);
    final motion = PageSlideMotion(clock: ManualMotionClock(frameRate: 60))
      ..traits = const MotionTraits(reduceMotion: true)
      ..open(1.1);
    expect(motion.goOnFrom(leaving, 1.1), isTrue);
    motion.advance(1.15);
    motion.leave(1.15);
    for (var t = 1.15; t < 2.2; t += 1 / 60) {
      motion.advance(t);
      same.advance(t);
      expect(motion.crossFade, same.crossFade, reason: '$t');
    }
    expect(motion.presence, PresenceStatus.hidden);
  });

  test('a page put back by another route during its cross-fade waits for the '
      'end too, from the opacity it has', () {
    final leaving = _pushed(crossFades: true)
      ..advance(1)
      ..leave(1);
    final same = _pushed(crossFades: true)
      ..advance(1)
      ..leave(1);
    final motion = PageSlideMotion(clock: ManualMotionClock(frameRate: 60))
      ..traits = const MotionTraits(reduceMotion: true)
      ..open(1.2);
    expect(motion.goOnFrom(leaving, 1.2), isTrue);
    same.open(1.2);
    for (var t = 1.2; t < 2.2; t += 1 / 60) {
      motion.advance(t);
      same.advance(t);
      if (t < 1.49) expect(motion.crossFade, same.crossFade, reason: '$t');
    }
    expect(motion.crossFade!.page, 1);
    leaving.advance(1.21);
    expect(leaving.presence, PresenceStatus.hidden);
  });

  test('the page coming in fades in on top: on a pop that is the page '
      'below', () {
    final motion = _pushed(crossFades: true);
    motion.advance(0.25);
    final push = motion.crossFade!;
    expect(push.page, motion.progress);
    expect(push.below, 1 - motion.progress);

    motion.advance(1);
    motion.leave(1);
    motion.advance(1.25);
    final p = motion.progress;
    final pop = motion.crossFade!;
    expect(pop.page, moreOrLessEquals(p * p));
    expect(pop.below, moreOrLessEquals(1 / (1 + p)));
    // As if the page below were drawn over the page at 1 - p: 1 - p of it
    // shows, and p of the page's p.
    expect((1 - pop.page) * pop.below, moreOrLessEquals(1 - p));
  });

  test('a page put back while its cross-fade still runs goes on in it: in to '
      'its end where it came in, and out and in again where it went', () {
    // Popped 0.2 s into its push, or once in; back 0.1 s later.
    for (final popped in [0.2, 0.6]) {
      final clock = ManualMotionClock(frameRate: 60);
      PageSlideMotion page() =>
          PageSlideMotion(clock: clock)
            ..traits = const MotionTraits(
              reduceMotion: true,
              prefersCrossFade: true,
            );
      final leaving = page()
        ..open(0)
        ..start(0)
        ..leave(popped);
      final back = popped + 0.1;
      leaving.advance(back);
      final p = leaving.progress;
      expect(p, inExclusiveRange(0.05, 0.95));
      final motion = page()..open(back);
      expect(motion.goOnFrom(leaving, back), isTrue);
      expect(motion.progress, moreOrLessEquals(p));
      expect(leaving.progress, 0);
      var last = p;
      for (var t = back; t < back + 1.2; t += 1 / 60) {
        motion.advance(t);
        expect(motion.progress, moreOrLessEquals(last, epsilon: 0.06));
        last = motion.progress;
      }
      expect(motion.progress, 1);
      expect(motion.presence, PresenceStatus.shown);
    }
  });
}
