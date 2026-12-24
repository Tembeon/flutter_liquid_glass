import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_event.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_tuning.dart';
import 'package:flutter_test/flutter_test.dart';

SheetMotion _sheet({
  bool dismissible = true,
  void Function(SheetEvent event)? onEvent,
}) {
  final motion = SheetMotion(
    heights: const [400, 800],
    width: 402,
    initial: 0,
    dismissible: dismissible,
    onEvent: onEvent,
    clock: ManualMotionClock(frameRate: 120),
  );
  motion.present(0);
  motion.advance(2);
  return motion;
}

/// Drags the sheet from [from] to [to] (screen y) over 0.2 s from [t],
/// lets go at [velocity] points per second and advances past the release
/// delay, when the settle picks its detent.
void _drag(
  SheetMotion motion,
  double t,
  double from,
  double to,
  double velocity,
) {
  motion.dragStart(t, from);
  for (var i = 1; i <= 12; i++) {
    motion.dragUpdate(t + i / 60, from + (to - from) * i / 12);
  }
  motion.dragEnd(t + 0.2, velocity);
}

void main() {
  test('a drag to another detent raises one change, by the user', () {
    final events = <SheetEvent>[];
    final motion = _sheet(onEvent: events.add);
    _drag(motion, 2, 500, 100, -800);
    expect(events, hasLength(1));
    final event = events.single as SheetDetentChanged;
    expect(event.index, 1);
    expect(event.byUser, isTrue);
    motion.advance(5);
    expect(events, hasLength(1));
  });

  test('a sheet sent to its largest detent from anywhere on its way rests '
      'docked whole', () {
    for (var i = 1; i < 400; i++) {
      final motion = SheetMotion(
        heights: const [390.7, 778.3],
        width: 402,
        initial: 0,
        dockedIndex: 1,
        clock: ManualMotionClock(frameRate: 120),
      )..present(0);
      motion.animateTo(2, 1);
      motion.advance(2 + i / 1900);
      motion.animateTo(2 + i / 1900, 0);
      motion.advance(2 + i / 1600);
      motion.animateTo(2 + i / 1600, 1);
      motion.advance(8);
      expect(motion.dock, 1, reason: '$i');
    }
  });

  test('the dimming goes on from where it is as a sheet on its way in turns '
      'to another detent or into a finger', () {
    SheetMotion opening() => SheetMotion(
      heights: const [72, 330, 800],
      width: 402,
      initial: 2,
      undimmedIndex: 1,
      clock: ManualMotionClock(frameRate: 120),
    )..present(0);
    for (final t in [0.08, 0.12, 0.2]) {
      for (final turn in <void Function(SheetMotion)>[
        (motion) => motion.animateTo(t, 0),
        (motion) => motion
          ..dragStart(t, 700)
          ..dragUpdate(t, 700),
      ]) {
        final motion = opening()..advance(t);
        final (entry, dimming) = (motion.entry, motion.dimming);
        expect(dimming, inExclusiveRange(0.1, 1));
        turn(motion);
        expect(motion.entry, closeTo(entry, 0.01), reason: '$t');
        expect(motion.dimming, closeTo(dimming, 0.01), reason: '$t');
        motion.advance(t + 2);
        expect(motion.entry, closeTo(1, 1e-6));
      }
    }
  });

  test('a detent set from code raises a change not by the user', () {
    final events = <SheetEvent>[];
    final motion = _sheet(onEvent: events.add);
    motion.animateTo(2, 1);
    final event = events.single as SheetDetentChanged;
    expect(event.byUser, isFalse);
    motion.animateTo(3, 1);
    expect(events, hasLength(1));
  });

  for (final index in [0, 1]) {
    test('detent $index set from code takes the sheet from a finger that has '
        'pulled it below the smallest one', () {
      final motion = _sheet();
      motion.dragStart(2, 500);
      motion.dragUpdate(2.1, 650);
      expect(motion.offset, moreOrLessEquals(150));
      motion.animateTo(2.1, index);
      expect(motion.isDragging, isFalse);
      expect(motion.offset, moreOrLessEquals(150));
      motion.dragUpdate(2.2, 700);
      motion.dragEnd(2.2, 0);
      motion.advance(5);
      expect(motion.height, moreOrLessEquals(motion.heights[index]));
      expect(motion.offset, moreOrLessEquals(0));
    });
  }

  test('a drag handle tap raises its change on the frame that applies it', () {
    final events = <SheetEvent>[];
    final motion = _sheet(onEvent: events.add);
    motion.tapDragHandle(2);
    expect(events, isEmpty);
    motion.advance(2 + SheetTuning.dragHandleTapDelay);
    final event = events.single as SheetDetentChanged;
    expect(event.index, 1);
    expect(event.byUser, isTrue);
  });

  test('a flick down dismisses, or is refused when not dismissible', () {
    final events = <SheetEvent>[];
    final dismissible = _sheet(onEvent: events.add);
    _drag(dismissible, 2, 500, 700, 2000);
    expect(events, [isA<SheetDismissed>()]);
    events.clear();
    final kept = _sheet(dismissible: false, onEvent: events.add);
    _drag(kept, 2, 500, 900, 2000);
    expect(events, [isA<SheetDismissRefused>()]);
  });

  for (final liftedFirst in [true, false]) {
    test('a touch swell goes when the drag is cancelled, the pointer '
        '${liftedFirst ? 'lifted before' : 'lifting after'}', () {
      final motion = _sheet();
      final rest = (_sheet()..advance(5)).scale;
      motion.press(2);
      motion.advance(2.5);
      expect(motion.scale, isNot(moreOrLessEquals(rest, epsilon: 1e-3)));
      motion.dragStart(2.5, 0);
      motion.dragUpdate(2.55, -5);
      motion.dragCancel(2.6);
      if (!liftedFirst) motion.unpress(2.6);
      motion.advance(5);
      expect(motion.scale, moreOrLessEquals(rest, epsilon: 1e-3));
    });
  }
}
