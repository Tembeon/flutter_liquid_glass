import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/src/foundation/sheet_detent.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_layout.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_motion.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// The simulator screen of these captures: an iPhone 17 Pro, 402 x 874
/// points with a 62 point top and a 34 point bottom safe area.
const double _w = 402;
const double _maximum = 874 - 62 - 34;
const double _bottom = 34;
const double _full = _maximum + _bottom;
final double _medium = GlassSheetDetent.medium.resolve(_maximum) + _bottom;

/// The distance the simulator's sheet pan travels before the sheet moves,
/// fitted with the rubber band (6 - 8 points).
const double _slop = 7;

SheetMotion _motion(
  List<double> heights, {
  int? docked,
  int initial = 0,
  double? displayRadius = 62,
}) {
  final motion = SheetMotion(
    heights: heights,
    width: _w,
    initial: initial,
    fullHeight: _full,
    dockedIndex: docked,
    displayRadius: displayRadius,
    clock: ManualMotionClock(frameRate: 120),
  );
  motion.present(0);
  motion.advance(3);
  return motion;
}

/// Drags [motion] from screen y 600 by [travel] points (positive up) in
/// steps, returning the time of the last step.
double _drag(SheetMotion motion, double travel, {double t = 3}) {
  motion.press(t);
  motion.dragStart(t, 600);
  const steps = 40;
  for (var i = 1; i <= steps; i++) {
    motion.dragUpdate(t + i / 120, 600 - travel * i / steps);
  }
  return t + steps / 120;
}

extension on SheetMotion {
  // As the clock steps a root on screen: advance, then settle at rest.
  SheetMotion atTime(double t) {
    advance(t);
    if (isSettled) settle();
    return this;
  }
}

void main() {
  group('stretch above the largest detent', () {
    test('held device drags confirm the floating rubber-band dimensions', () {
      // iPhone 16 Pro, iOS 27.0.1, rec-plan-stretch-{m,h}, 2026-10-14.
      // Actual touch travel (the h gesture reaches the screen edge),
      // held unscaled detent value, and the device's existing 12 pt slop.
      const captures = [(435.67, 240.0, 491.67), (700.0, 181.333, 742.67)];
      for (final (detent, travel, value) in captures) {
        final motion = _motion([detent + _bottom]);
        final t = _drag(motion, travel - 12);
        motion.advance(t + 0.8);
        expect(motion.atTime(t + 0.8).height - _bottom, closeTo(value, 1.5));
      }
    });

    test('a floating largest detent rubber-bands toward the maximum', () {
      // Medium-only sheet (simulator): finger travel up, value above the
      // detent. UIKit's room is clamp(778 - 435.68, 0, 100) = 100.
      const capture = [(123.7, 38.5), (157.7, 45.4), (197.7, 51.2)];
      for (final (travel, above) in capture) {
        final motion = _motion([_medium]);
        final t = _drag(motion, travel - _slop);
        expect(motion.atTime(t).height - _medium, closeTo(above, 1.5));
      }
    });

    test('the room left to the maximum bounds the stretch', () {
      // A 700 point custom detent: 78 points of room.
      const capture = [(64.3, 21.6), (146.3, 38.2), (246.0, 48.9)];
      for (final (travel, above) in capture) {
        final motion = _motion([700 + _bottom]);
        final t = _drag(motion, travel - _slop);
        expect(motion.atTime(t).height - 700 - _bottom, closeTo(above, 1.5));
      }
    });

    test('a docked sheet does not move up', () {
      final motion = _motion([_medium, _full], docked: 1, initial: 1);
      final t = _drag(motion, 200);
      expect(motion.atTime(t).height, _full);
      expect(motion.atTime(t).fill, 1);
    });

    test('the stretch springs back to the detent on release', () {
      final motion = _motion([_medium]);
      final t = _drag(motion, 200);
      motion.dragEnd(t, 0);
      motion.advance(t + 2);
      expect(motion.atTime(t + 2).height, closeTo(_medium, 0.05));
      expect(motion.isSettled, isTrue);
    });

    test('a drag that catches a returning stretch takes it over in place', () {
      final motion = _motion([_medium]);
      final t = _drag(motion, 200);
      motion.dragEnd(t, 0);
      final caught = t + 0.1;
      motion.advance(caught);
      final before = motion.atTime(caught).height;
      expect(before, greaterThan(_medium));
      motion.dragStart(caught, 500);
      motion.dragUpdate(caught + 0.01, 500);
      expect(motion.atTime(caught + 0.01).height, closeTo(before, 1e-6));
    });

    test(
      'a stretch thrown up goes on at the speed the band gave the sheet',
      () {
        final motion = _motion([_medium]);
        motion.dragStart(3, 600);
        for (var i = 1; i <= 12; i++) {
          motion.dragUpdate(3 + i / 120, 600 - 25.0 * i);
        }
        const t = 3 + 12 / 120;
        final before = motion.atTime(t).height;
        motion
          ..dragUpdate(t + 1 / 120, 600 - 25.0 * 13)
          ..advance(t + 1 / 120);
        final step = motion.height - before;
        motion.dragEnd(t + 1 / 120, -3000);
        final released = motion.height;
        expect(
          motion.atTime(t + 2 / 120).height - released,
          inInclusiveRange(0, step),
          reason: 'the band slows the sheet, and the spring slows it further',
        );
      },
    );
  });

  group('refused dismissal', () {
    test('the pull below the smallest detent rubber-bands with 200', () {
      // A 200 point custom detent presented modally (simulator).
      const capture = [(41.0, 17.1), (83.7, 34.8), (130.0, 50.2)];
      for (final (travel, below) in capture) {
        final motion = SheetMotion(
          heights: [200 + _bottom],
          width: _w,
          initial: 0,
          fullHeight: _full,
          dismissible: false,
          clock: ManualMotionClock(frameRate: 120),
        );
        motion.present(0);
        motion.advance(3);
        motion.dragStart(3, 300);
        for (var i = 1; i <= 40; i++) {
          motion.dragUpdate(3 + i / 120, 300 + (travel - _slop) * i / 40);
        }
        expect(motion.atTime(3 + 40 / 120).offset, closeTo(below, 2.5));
      }
    });

    SheetMotion refused() {
      final motion = SheetMotion(
        heights: [_medium],
        width: _w,
        initial: 0,
        fullHeight: _full,
        dismissible: false,
        clock: ManualMotionClock(frameRate: 120),
      );
      motion.present(0);
      motion.advance(3);
      return motion;
    }

    test('a fast pull let go returns at the speed the band gave the sheet', () {
      // A medium sheet on the simulator started back at 543 points a second,
      // went 3.5 points further down, crossed its rest 0.25 s on and passed it
      // by 1.4. The depth of that pull was not read: 90 points, where the
      // capture's spring goes as far. The finger there moves six times as fast
      // as the sheet.
      const speed = 3264.0;
      const travel = 297.5;
      final motion = refused();
      motion.dragStart(3, 300);
      var t = 3.0;
      for (var y = travel % (speed / 120); y < travel + 1; y += speed / 120) {
        motion.dragUpdate(t += 1 / 120, 300 + y);
      }
      final pulled = motion.atTime(t).offset;
      expect(pulled, closeTo(90, 0.1));
      motion.dragEnd(t, speed);

      var furthest = pulled;
      var highest = 0.0;
      double? crossed;
      for (var s = 0.0; s < 0.6; s += 0.001) {
        final offset = motion.atTime(t + s).offset;
        if (offset > furthest) furthest = offset;
        if (offset < highest) highest = offset;
        if (offset < 0) crossed ??= s;
      }
      expect(furthest - pulled, closeTo(3.5, 0.3));
      expect(crossed, closeTo(0.25, 0.01));
      expect(-highest, closeTo(1.4, 0.4));
    });

    test('a drag that catches a returning pull takes it over in place', () {
      final motion = refused();
      motion.dragStart(3, 300);
      motion.dragUpdate(3.1, 600);
      motion.dragEnd(3.1, 0);
      final before = motion.atTime(3.15).offset;
      expect(before, greaterThan(30));
      motion.dragStart(3.15, 500);
      motion.dragUpdate(3.16, 500);
      expect(motion.atTime(3.16).offset, closeTo(before, 1e-6));
    });
  });

  group('docking during a drag', () {
    test('progress ends 10 points below the large detent', () {
      final motion = _motion([_medium, _full], docked: 1);
      // Value 608.3 above the bottom safe area: progress 0.5196 measured.
      final t = _drag(motion, 608.3 + _bottom - _medium);
      expect(motion.atTime(t).dock, closeTo(0.5196, 1e-3));
    });

    test('the bottom corners turn as one minus the square of the gap', () {
      final motion = _motion([_medium, _full], docked: 1);
      final t = _drag(motion, 546.3 + _bottom - _medium);
      final p = motion.atTime(t).dock;
      // Simulator: 58.44 of 54 -> 62 at progress 0.333.
      expect(p, closeTo(0.333, 2e-3));
      expect(motion.atTime(t).borderRadius.bottomLeft.x, closeTo(58.44, 0.25));
    });

    test('a settle carries the corners on from where the drag left them', () {
      final motion = _motion([_medium, _full], docked: 1);
      final t = _drag(motion, 546.3 + _bottom - _medium);
      final dragged = motion.atTime(t).borderRadius.bottomLeft.x;
      motion.dragEnd(t, -1500);
      expect(
        motion.atTime(t).borderRadius.bottomLeft.x,
        closeTo(dragged, 1e-6),
      );
      // Docked at rest the corners are square: the display's corner hides
      // them, and an undocking starts from 0, as the device's clip does.
      motion.advance(t + 2);
      expect(motion.atTime(t + 2).borderRadius.bottomLeft.x, 0);
    });
  });

  test('a drag that starts on a sheet docked at rest is heard at once', () {
    final motion = SheetMotion(
      heights: [_medium, _full],
      width: _w,
      initial: 0,
      fullHeight: _full,
      dockedIndex: 1,
      displayRadius: 62,
      clock: ManualMotionClock(),
    );
    motion.present(0);
    motion.advance(3);
    motion.animateTo(3, 1);
    motion.atTime(5);
    final radius = motion.select((motion) => motion.borderRadius.bottomLeft.x);
    void listener() {}
    radius.addListener(listener);
    addTearDown(() => radius.removeListener(listener));
    motion.press(5);
    expect(radius.value, 0);
    motion.dragStart(5, 600);
    expect(radius.value, 62);
  });

  group('bottom corners (device clip layer, sheet-ml / sheet-l)', () {
    test('docking runs 54 + 8 p, undocking from the rest 54 (1 - p)', () {
      final motion = _motion([_medium, _full], docked: 1);
      expect(motion.atTime(3).borderRadius.bottomLeft.x, 54);
      motion.animateTo(3, 1);
      for (final dt in [0.03, 0.08, 0.15, 0.25]) {
        final m = motion.atTime(3 + dt);
        expect(
          m.borderRadius.bottomLeft.x,
          closeTo(54 + 8 * m.dock, 1e-9),
          reason: '$dt',
        );
      }
      motion.advance(5);
      expect(motion.atTime(5).borderRadius.bottomLeft.x, 0);
      motion.animateTo(5, 0);
      for (final dt in [0.02, 0.08, 0.15, 0.25]) {
        final m = motion.atTime(5 + dt);
        expect(
          m.borderRadius.bottomLeft.x,
          closeTo(54 * (1 - m.dock), 1e-9),
          reason: '$dt',
        );
      }
      motion.advance(7);
      expect(motion.atTime(7).borderRadius.bottomLeft.x, 54);
    });

    test('an interrupted change runs on from the radius it reached', () {
      final motion = _motion([_medium, _full], docked: 1);
      motion.animateTo(3, 1);
      motion.advance(3.08);
      final reached = motion.atTime(3.08).borderRadius.bottomLeft.x;
      expect(reached, greaterThan(55));
      motion.animateTo(3.08, 0);
      expect(
        motion.atTime(3.08).borderRadius.bottomLeft.x,
        closeTo(reached, 1e-9),
      );
      var last = reached;
      for (var t = 3.09; t < 4; t += 0.01) {
        final now = motion.atTime(t).borderRadius.bottomLeft.x;
        expect((now - last).abs(), lessThan(1.5));
        last = now;
      }
      expect(last, closeTo(54, 0.01));
    });

    test('a large-only sheet keeps the display radius; one presented docked '
        'that can undock rests square and undocks from 0', () {
      // sheet-l (device): a large-only sheet reads 62 through present and
      // dismiss.
      final large = _motion([_full], docked: 0);
      expect(large.atTime(3).borderRadius.bottomLeft.x, 62);
      large.dismiss(3);
      expect(large.atTime(3.1).borderRadius.bottomLeft.x, 62);
      // iOS 27.2 simulator: a sheet presented at its large detent rests
      // square like any docked sheet, and a change to medium runs 0 -> 54.
      final started = SheetMotion(
        heights: [_medium, _full],
        width: _w,
        initial: 1,
        fullHeight: _full,
        dockedIndex: 1,
        displayRadius: 62,
        clock: ManualMotionClock(frameRate: 120),
      );
      started.present(0);
      started.advance(0.05);
      expect(started.atTime(0.05).borderRadius.bottomLeft.x, 62);
      started.advance(3);
      expect(started.atTime(3).borderRadius.bottomLeft.x, 0);
      started.animateTo(3, 0);
      expect(started.atTime(3).borderRadius.bottomLeft.x, 0);
      started.advance(5);
      expect(started.atTime(5).borderRadius.bottomLeft.x, 54);
    });

    test('a keyboard relayout at the docked rest stays square', () {
      SheetLayout over(double keyboard) => SheetLayout(
        size: const Size(_w, 874),
        detents: const [GlassSheetDetent.medium, GlassSheetDetent.large],
        selected: GlassSheetDetent.medium,
        padding: const EdgeInsets.only(top: 62, bottom: _bottom),
        keyboard: keyboard,
      );
      final motion =
          SheetMotion.presented(
              displayRadius: 62,
              clock: ManualMotionClock(frameRate: 120),
            )
            ..layout(0, over(0))
            ..open(0)
            ..advance(3);
      motion.animateTo(3, 1);
      motion.advance(5);
      expect(motion.atTime(5).borderRadius.bottomLeft.x, 0);
      motion.layout(5, over(336));
      motion.advance(6);
      expect(motion.atTime(6).borderRadius.bottomLeft.x, 0);
    });

    test('the display radius sets both ends', () {
      final unknown = _motion([_medium, _full], docked: 1, displayRadius: null);
      expect(unknown.atTime(3).borderRadius.bottomLeft.x, 54);
      unknown.animateTo(3, 1);
      final mid = unknown.atTime(3.1);
      expect(mid.borderRadius.bottomLeft.x, closeTo(54 * (1 - mid.dock), 1e-9));
      final square = _motion([_medium, _full], docked: 1, displayRadius: 0);
      expect(
        square.atTime(3).borderRadius.bottomLeft.x,
        20,
        reason:
            "UIKit's minimum for an edge-attached sheet's bottom corners "
            'holds on a square display',
      );
      final tight = _motion([_medium, _full], docked: 1, displayRadius: 30);
      expect(tight.atTime(3).borderRadius.bottomLeft.x, 22);
      final max = _motion([_medium, _full], docked: 1, displayRadius: 55);
      expect(max.atTime(3).borderRadius.bottomLeft.x, 47);
    });
  });

  group('background', () {
    test('a drag switches the fill where the docking passes one half', () {
      final motion = _motion([_medium, _full], docked: 1);
      // Up to value 600.0: still glass; the simulator kept it.
      var t = _drag(motion, 600.0 + _bottom - _medium);
      motion.advance(t + 0.5);
      expect(motion.atTime(t + 0.5).fill, 0);
      // On to 602.7: the background turned, the fill rides the sheet
      // spring from there while the finger holds still.
      motion.dragUpdate(t + 0.5, 600 - (602.7 + _bottom - _medium));
      final flip = t + 0.5;
      // Simulator alpha 1/60 s apart after the flip, one frame late:
      // 0.146, 0.256, 0.364, 0.468, 0.574.
      const measured = [0.146, 0.256, 0.364, 0.468, 0.574];
      for (var i = 0; i < measured.length; i++) {
        final at = flip + (i + 2) / 60;
        motion.advance(at);
        expect(motion.atTime(at).fill, closeTo(measured[i], 0.035));
      }
      // Back down below the switch: the fill heads out again.
      t = flip + 0.2;
      motion.dragUpdate(t, 600 - (601.0 + _bottom - _medium));
      motion.advance(t + 1);
      expect(motion.atTime(t + 1).fill, closeTo(0, 1e-3));
    });

    test('a programmatic change fills in step with the docking', () {
      final motion = _motion([_medium, _full], docked: 1);
      motion.animateTo(3, 1);
      for (final dt in [0.05, 0.1, 0.2, 0.3]) {
        motion.advance(3 + dt);
        expect(
          motion.atTime(3 + dt).fill,
          closeTo(motion.atTime(3 + dt).dock, 1e-9),
        );
      }
    });

    test('a sheet without a docked detent never fills', () {
      final motion = _motion([_medium]);
      final t = _drag(motion, 300);
      expect(motion.atTime(t).fill, 0);
    });
  });
}
