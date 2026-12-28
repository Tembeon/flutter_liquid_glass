import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/motion_laws/swipe_actions_motion.dart'
    show SwipeActionsMotionInternal;
import 'package:flutter_test/flutter_test.dart';

const _trailing = GlassSwipeSide.trailing;
const _leading = GlassSwipeSide.leading;

/// A frame of UIKit's row: when it was drawn, where the finger had the row and
/// where the row stood, and of each button its middle, its width, its scale and
/// its opacity.
typedef _Frame = (
  double t,
  double finger,
  double row,
  List<(double center, double width, double scale, double opacity)>,
);

/// Pulls the row of [motion] as UIKit's was pulled in [frames], the finger at a
/// steady speed between two of them, and holds what each shows against them.
///
/// UIKit has the row where the finger was a frame before, so the motion hears
/// of the finger a frame late here.
void _replay(SwipeActionsMotion motion, List<_Frame> frames) {
  var (t, finger, _, _) = frames.first;
  motion
    ..grab(t - 0.5)
    ..drag(t - 0.5, -finger);
  // The first frame is one of a steady pull: the row is already behind.
  final (next, ahead, _, _) = frames[1];
  final speed = (ahead - finger) / (next - t);
  for (var i = 30; i >= 0; i--) {
    final pull = finger - speed * i / 60;
    motion.drag(t - i / 60, pull > 0 ? -pull : 0);
  }
  for (final (at, to, row, buttons) in frames.skip(1)) {
    final (from, start) = (finger, t);
    while (t < at - 1e-6) {
      t = math.min(at, t + 1 / 60);
      motion.drag(t, -finger);
      finger = from + (to - from) * (t - start) / (at - start);
    }
    finger = to;
    expect(-motion.offset, closeTo(row, 1), reason: 'the row at $at');
    for (final (i, button) in motion.buttons.indexed) {
      final (center, width, scale, opacity) = buttons[i];
      final reason = 'button $i at $at';
      expect(button.center, closeTo(center, 2), reason: reason);
      expect(button.width, closeTo(width, 3), reason: reason);
      expect(button.scale, closeTo(scale, 0.05), reason: reason);
      expect(button.opacity, closeTo(opacity, 0.08), reason: reason);
    }
  }
}

void main() {
  group('under a finger the row and its buttons go as iOS 27.3 moved them on a '
      'row 370 wide:', () {
    SwipeActionsMotion row(List<double> buttons) =>
        SwipeActionsMotion(clock: ManualMotionClock(frameRate: 60))
          ..trailingCount = buttons.length
          ..trailingDestructive = true
          ..layOut(0, width: 370, trailing: buttons, leading: const []);

    test('each button grows whole in its own place', () {
      _replay(row(const [63.33, 63.33]), const [
        (0.366, 26.3, 22.0, [(41.7, 63.3, 0, 0), (115, 63.3, 0, 0)]),
        (0.500, 35.3, 30.8, [(41.7, 63.3, 0, 0), (115, 63.3, 0, 0)]),
        (0.633, 44.3, 39.9, [(41.7, 63.3, 0, 0), (115, 63.3, 0, 0)]),
        (0.766, 53.3, 48.7, [(41.7, 63.3, 0.09, 0), (115, 63.3, 0, 0)]),
        (0.900, 62.3, 58.0, [(41.7, 63.3, 0.29, 0.41), (115, 63.3, 0, 0)]),
        (1.033, 71.7, 67.0, [(41.7, 63.3, 0.51, 0.62), (115, 63.3, 0, 0)]),
        (1.166, 80.7, 76.3, [(41.7, 63.3, 0.73, 0.84), (115, 63.3, 0, 0)]),
        (1.300, 90.0, 85.3, [(41.7, 63.3, 0.92, 1), (115, 63.3, 0, 0)]),
        (1.433, 99.0, 94.4, [(41.7, 63.3, 1.01, 1), (115, 63.3, 0, 0)]),
        (1.700, 116.7, 112.3, [(41.7, 63.3, 1, 1), (115, 63.3, 0, 0)]),
        (1.833, 125.3, 121.0, [(41.7, 63.3, 1, 1), (115, 63.3, 0.07, 0)]),
        (1.966, 133.7, 129.5, [(41.7, 63.3, 1, 1), (115, 63.3, 0.26, 0.35)]),
        (2.100, 141.7, 137.6, [(41.7, 63.3, 1, 1), (115, 63.3, 0.46, 0.56)]),
        (2.233, 149.7, 145.6, [(41.7, 63.3, 1, 1), (115, 63.3, 0.65, 0.75)]),
        (2.366, 156.7, 153.2, [(41.7, 63.3, 1, 1), (115, 63.3, 0.83, 0.92)]),
        (2.500, 163.3, 160.2, [(43.4, 66.8, 1, 1), (118.5, 63.3, 0.97, 0.68)]),
        (2.633, 169.3, 166.6, [(46.6, 73.3, 1, 1), (124.9, 63.3, 1.01, 0.65)]),
        (2.766, 174.0, 171.8, [(49.2, 78.4, 1, 1), (130.1, 63.3, 1, 0.64)]),
        (2.900, 175.0, 175.0, [(50.8, 81.7, 1, 1), (133.3, 63.3, 1, 0.64)]),
      ]);
    });

    test('past the buttons the first stretches and the others fade', () {
      _replay(row(const [63.33, 63.33]), const [
        (1.390, 173.0, 164.5, [(45.6, 71.1, 1, 1), (122.8, 63.3, 0.92, 0.67)]),
        (1.590, 198.0, 189.5, [(58.1, 96.2, 1, 1), (147.9, 63.3, 1.02, 0.61)]),
        (1.790, 222.7, 214.3, [(70.5, 121, 1, 1), (172.7, 63.3, 1, 0.56)]),
        (1.990, 246.7, 238.6, [(82.7, 145.3, 1, 1), (197, 63.3, 1, 0.51)]),
        (2.190, 269.7, 262.4, [(94.5, 169, 1, 1), (220.7, 63.3, 1, 0.46)]),
        (2.390, 291.7, 284.5, [(105.6, 191.2, 1, 1), (242.9, 63.3, 1, 0.42)]),
        (2.590, 312.0, 305.3, [(116, 211.9, 1, 1), (263.6, 63.3, 1, 0.37)]),
      ]);
    });
  });

  // What a finger that has the row [pull] points off its place asks of the
  // buttons, once they are there: the center, width, scale and opacity of each.
  List<List<num>> asked(SwipeActionsMotion motion, double pull) {
    motion
      ..grab(0)
      ..drag(0, pull)
      ..advance(5);
    return [
      for (final button in motion.buttons)
        [
          for (final value in [
            button.center,
            button.width,
            button.scale,
            button.opacity,
          ])
            (value * 100).round() / 100,
        ],
    ];
  }

  SwipeActionsMotion probe({
    bool destructive = true,
    bool fullSwipe = true,
    List<double> buttons = const [63.33, 63.33],
  }) => SwipeActionsMotion(clock: ManualMotionClock())
    ..trailingCount = buttons.length
    ..leadingCount = buttons.length
    ..trailingFullSwipe = fullSwipe
    ..leadingFullSwipe = fullSwipe
    ..trailingDestructive = destructive
    ..leadingDestructive = destructive
    ..layOut(0, width: 370, trailing: buttons, leading: buttons);

  test(
    'a button stands whole in its place, scaled in from 40 points into it to '
    '20 past it, and shows from a scale of 0.3 on, on either side',
    () {
      for (final side in [-1.0, 1.0]) {
        List<List<num>> at(double pull) => asked(probe(), side * pull);
        const second = [115.0, 63.33, 0, 0];
        expect(at(40), [
          [41.67, 63.33, 0, 0],
          second,
        ]);
        expect(at(50), [
          [41.67, 63.33, 0.23, 0],
          second,
        ]);
        expect(at(61.67), [
          [41.67, 63.33, 0.5, 0.5],
          second,
        ]);
        expect(at(83.33), [
          [41.67, 63.33, 1, 1],
          second,
        ]);
        expect(at(135), [
          [41.67, 63.33, 1, 1],
          [115.0, 63.33, 0.5, 0.5],
        ]);
      }
    },
  );

  test('a button no wider than its margins comes in at once, as its place and '
      'the margin after it are open', () {
    List<num> scale(double pull) => [
      for (final button in asked(probe(buttons: const [18]), -pull)) button[2],
    ];
    expect(scale(37), [0]);
    expect(scale(38), [1]);
  });

  test('a commit of an action that does not destroy has the first button cover '
      'the row but its margins, and the others go; one that destroys keeps '
      'them faint', () {
    // 0.525 of the row.
    expect(asked(probe(destructive: false), -194), [
      [60.34, 100.67, 1, 1],
      [152.34, 63.33, 1, 0.3],
    ]);
    for (final side in [-1.0, 1.0]) {
      final [first, second] = asked(probe(destructive: false), side * 220);
      expect(first, [101.98, 183.97, 1, 1]);
      expect(second.skip(2), [0, 0]);
    }
    expect(asked(probe(), -341).last.skip(2), [1, 0.3]);
  });

  test(
    'past the strip of a row without a full swipe every button stands whole, '
    'spread over the room and up to a tenth larger',
    () {
      // UIKit's stood at 49.4 and 137.1 there, the row 189.8 off its place.
      expect(asked(probe(fullSwipe: false), -305.04), [
        [49.36, 63.33, 1.1, 1],
        [137.07, 63.33, 1.1, 1],
      ]);
    },
  );

  test('past the strip of a row without a full swipe the content saturates '
      'as iOS 27 pulls it (swipe actions passport, elastic stretch)', () {
    final motion = SwipeActionsMotion(clock: ManualMotionClock())
      ..rowWidth = 370
      ..trailingButtons = const [63.33, 63.33]
      ..trailingCount = 2
      ..trailingFullSwipe = false;
    final strip = motion.stripWidth(side: GlassSwipeSide.trailing);
    expect(strip, closeTo(156.67, 0.01));
    motion.grab(0);
    const measured = [
      (31.3, 11.7),
      (70.3, 20.0),
      (105.3, 26.3),
      (133.3, 31.0),
      (138.3, 31.5),
    ];
    var t = 0.0;
    for (final (excess, pull) in measured) {
      t += 0.1;
      motion.drag(t, -(strip + excess));
      expect(
        -motion.offsetValue.target - strip,
        closeTo(pull, 0.65),
        reason: 'excess $excess',
      );
    }
  });

  test('a row that comes back into its list as it leaves closes under the '
      'button it stretched, with a full swipe or without', () {
    for (final fullSwipe in [true, false]) {
      final motion = SwipeActionsMotion(clock: ManualMotionClock(frameRate: 60))
        ..trailingCount = 2
        ..trailingFullSwipe = fullSwipe
        ..layOut(0, width: 370, trailing: const [80, 80], leading: const [])
        ..open(0)
        ..advance(2)
        ..leave(2)
        ..advance(2.2);
      final stretched = motion.strip.buttons.first.width;
      expect(stretched, greaterThan(150));
      motion.moveTo(2.2, 0);
      expect(motion.strip.buttons.first.width, closeTo(stretched, 1));
    }
  });

  test('a row swept off its place stands off it at every width it is laid '
      'out at', () {
    final motion = SwipeActionsMotion(clock: ManualMotionClock(frameRate: 60))
      ..trailingCount = 1
      ..layOut(0, width: 370, trailing: const [80], leading: const [])
      ..open(0)
      ..advance(2)
      ..leave(2)
      ..advance(5);
    expect(motion.offset, closeTo(-370, 0.5));
    for (final width in [800.0, 320.0]) {
      motion.layOut(5, width: width, trailing: const [80], leading: const []);
      expect(motion.offset, closeTo(-width, 0.5), reason: '$width');
    }
  });

  test('a full swipe commits where UIKit sets it: a destructive first action '
      '29 points short of the row, 64 leading; another at 0.525 of the row; '
      'either at least 20 past its open strip', () {
    final motion = SwipeActionsMotion(clock: ManualMotionClock(frameRate: 60))
      ..rowWidth = 370
      ..trailingButtons = const [60]
      ..trailingCount = 1
      ..leadingButtons = const [72.98, 72.98]
      ..leadingCount = 2
      ..trailingDestructive = true;
    double commit(GlassSwipeSide side) => motion.commitDistance(side: side);
    // The three commits measured on a 370 point row, and one that its strip
    // pushes out.
    expect(commit(_trailing), 341);
    expect(commit(_leading), closeTo(195.96, 1e-9));
    motion
      ..trailingDestructive = false
      ..leadingDestructive = true;
    expect(commit(_trailing), closeTo(0.525 * 370, 1e-9));
    expect(commit(_leading), 306);
  });

  test('a row released to open starts at the release speed toward its '
      'strip, at most 200 widths of the distance left a second, and none '
      'from a finger moving back', () {
    final clock = ManualMotionClock(frameRate: 60);
    SwipeActionsMotion row() => SwipeActionsMotion(clock: clock)
      ..rowWidth = 402
      ..trailingButtons = const [50]
      ..trailingCount = 1
      ..trailingFullSwipe = false;
    final back = row()
      ..grab(0)
      ..drag(0.05, -40);
    expect(back.release(2, 30, canPerform: true).release, SwipeRelease.opens);
    expect(back.offsetValue.velocityAt(2), closeTo(0, 1e-6));
    final fast = row()
      ..grab(0)
      ..drag(0.05, -40);
    fast.release(2, -100000, canPerform: true);
    // 30 points left to the 70 point strip.
    expect(fast.offsetValue.velocityAt(2), closeTo(-200 * 30, 1e-3));
  });

  group('a release goes as UIKit 27.2 swipe handler decides it '
      '(swipe actions passport, release velocity and the far-edge commit)', () {
    final clock = ManualMotionClock(frameRate: 60);
    // The probe's row: 370 wide, a destructive Delete and Archive at 69.67,
    // open at 169.33, committing at 341.
    SwipeActionsMotion row() => SwipeActionsMotion(clock: clock)
      ..rowWidth = 370
      ..trailingButtons = const [69.665, 69.665]
      ..trailingCount = 2
      ..trailingDestructive = true;

    SwipeRelease released(
      List<double> moves,
      double velocity, {
      SwipeActionsMotion? motion,
    }) {
      final m = motion ?? row();
      m.grab(clock.now);
      for (final move in moves) {
        m.drag(clock.now, move);
      }
      return m.release(clock.now, velocity, canPerform: true).release;
    }

    test('faster than 50 points a second the direction decides, whatever '
        'the offset: the probe opens 35 points out, held, at -285.5', () {
      expect(
        row().stripWidth(side: GlassSwipeSide.trailing),
        closeTo(169.33, 0.01),
      );
      expect(released([-35], -285.5), SwipeRelease.opens);
      expect(released([-95], -200), SwipeRelease.opens);
      expect(released([-150], 300), SwipeRelease.closes);
      expect(released([-30], -51), SwipeRelease.opens);
      expect(released([-150], 51), SwipeRelease.closes);
    });

    test('at 50 points a second or slower the offset decides: open past '
        'half the strip, closed short of it, whatever the last move', () {
      expect(released([-120, -90], 0), SwipeRelease.opens);
      expect(released([-120, -90], 50), SwipeRelease.opens);
      expect(released([-80], -50), SwipeRelease.closes);
      expect(released([-60, -80], 0), SwipeRelease.closes);
      SwipeActionsMotion leading() => row()
        ..leadingButtons = const [54.67, 54.67]
        ..leadingCount = 2;
      expect(released([90], 0, motion: leading()), SwipeRelease.opens);
      expect(released([60], 0, motion: leading()), SwipeRelease.closes);
      expect(released([60], 400, motion: leading()), SwipeRelease.opens);
    });

    test('a full swipe commits only on a move that reaches its distance, '
        'whatever the speed', () {
      expect(released([-200, -340.9], -2536), SwipeRelease.opens);
      expect(released([-200, -341], 0), SwipeRelease.performs);
      expect(released([-200, -341], 3000), SwipeRelease.performs);
    });

    test('a full swipe brought back under its commit goes by the same rule: '
        'moving back it closes, held where the row would open it opens', () {
      expect(released([-350, -160], 400), SwipeRelease.closes);
      expect(released([-350, -160], 0), SwipeRelease.opens);
      expect(released([-350, -80], 0), SwipeRelease.closes);
    });
  });

  group('a destructive swipe commits sooner near the far edge of its list '
      '(swipe actions passport, far-edge fast commit)', () {
    final clock = ManualMotionClock(frameRate: 60);
    // The far edge's zone, and the least and the most share of the commit
    // distance it asks for, by the width of the list.
    const zones = [
      (402.0, 50.0, 0.66, 0.8),
      (375.0, 75.0, 0.66, 0.8),
      (440.0, 90.0, 0.5, 0.75),
    ];
    SwipeActionsMotion row(double list, {bool destructive = true}) =>
        SwipeActionsMotion(clock: clock)
          ..rowWidth = list - 32
          ..trailingButtons = const [63.33]
          ..trailingCount = 1
          ..leadingButtons = const [63.33]
          ..leadingCount = 1
          ..trailingDestructive = destructive
          ..leadingDestructive = destructive;

    // Whether a pull of [share] of the commit distance commits with the
    // finger [short] of the far edge.
    bool commits(
      SwipeActionsMotion motion,
      double list, {
      required double share,
      required double short,
      double velocity = 0,
      GlassSwipeSide side = GlassSwipeSide.trailing,
    }) {
      final pull = share * motion.commitDistance(side: side);
      final trailing = side == GlassSwipeSide.trailing;
      motion
        ..grab(clock.now)
        ..drag(
          clock.now,
          trailing ? -pull : pull,
          touchX: trailing ? short : list - short,
          listWidth: list,
          velocity: trailing ? -velocity : velocity,
        );
      return motion.isCommitted;
    }

    for (final (list, zone, least, most) in zones) {
      for (final side in GlassSwipeSide.values) {
        test('in a list $list wide, ${side.name}', () {
          bool at(double share, double short, [double velocity = 0]) => commits(
            row(list),
            list,
            share: share,
            short: short,
            velocity: velocity,
            side: side,
          );
          expect(at(least + 0.01, zone - 1), isTrue);
          expect(at(least - 0.01, zone - 1), isFalse);
          expect(at(least + 0.01, zone + 1), isFalse);
          expect(at(0.99, zone + 1), isFalse);
          // A faster finger has to take the row further.
          expect(at(least + 0.01, zone - 1, 5000), isFalse);
          expect(at(most + 0.01, zone - 1, 5000), isTrue);
          expect(at(0.71, zone - 1, 0.7 * 2500), isTrue);
          expect(at(0.69, zone - 1, 0.7 * 2500), isFalse);
        });
      }
    }

    test('and only a destructive one', () {
      expect(
        commits(row(402, destructive: false), 402, share: 0.9, short: 10),
        isFalse,
      );
    });

    test('the row goes to where a whole swipe commits, once a touch, and keeps '
        'what that added, as iOS 27.3 moved it', () {
      final motion = row(402)
        ..trailingButtons = const [63.33, 63.33]
        ..trailingCount = 2
        ..grab(0);
      // How far the finger stood from the edge of the list, from 330 on, and
      // where it had the row, which sets out 25 points later.
      for (final (touch, pull) in const [
        (60.0, 245.0),
        (45.0, 341.0),
        (47.33, 338.67),
        (60.0, 326.0),
        (100.0, 286.0),
        (60.0, 326.0),
        (45.0, 341.0),
        (30.0, 347.66),
        (48.67, 337.33),
        (120.0, 266.0),
      ]) {
        motion.drag(0, touch - 305, touchX: touch, listWidth: 402);
        expect(
          motion.offsetValue.target,
          closeTo(-pull, 0.01),
          reason: 'at $touch',
        );
        expect(
          motion.isCommitted,
          touch < 50 || pull >= 341,
          reason: 'at $touch',
        );
      }
    });

    // Two buttons, a list 402 points wide: where the finger landed, and where
    // it stood as the commit came and went, both ways at one pace.
    for (final (landed, on, off) in const [
      (375, 50, 50),
      (300, 50, 50),
      (270, 20, 50),
    ]) {
      for (final side in GlassSwipeSide.values) {
        test('a swipe from $landed commits at $on and takes it back at $off, '
            'as on iOS 27.3 (${side.name})', () {
          final motion = row(402)
            ..trailingButtons = const [63.33, 63.33]
            ..trailingCount = 2
            ..leadingButtons = const [63.33, 63.33]
            ..leadingCount = 2
            // Its commit distance is the trailing one's.
            ..rowWidth = side == GlassSwipeSide.leading ? 405 : 370
            ..grab(0);
          final (sign, from) = switch (side) {
            GlassSwipeSide.trailing => (-1.0, 0.0),
            GlassSwipeSide.leading => (1.0, 402.0),
          };
          bool commitsAt(int touch) {
            motion.drag(
              0,
              sign * (landed - 25 - touch),
              touchX: from - sign * touch,
              listWidth: 402,
              velocity: 15,
            );
            return motion.isCommitted;
          }

          final way = [for (var touch = landed; touch >= 5; touch--) touch];
          expect(way.firstWhere(commitsAt), closeTo(on, 1));
          final back = [for (var touch = 5; touch <= landed; touch++) touch];
          expect(back.firstWhere((x) => !commitsAt(x)), closeTo(off, 1));
        });
      }
    }

    for (final side in GlassSwipeSide.values) {
      test('a swipe that does not destroy commits and is taken back at one '
          'place, as on iOS 27.3 (${side.name})', () {
        final motion = row(402, destructive: false)..grab(0);
        final sign = side == GlassSwipeSide.leading ? 1 : -1;
        bool commitsAt(int travel) {
          motion.drag(0, sign * (travel - 25), touchX: 150, listWidth: 402);
          return motion.isCommitted;
        }

        final way = [for (var i = 25; i < 300; i++) i];
        expect(way.firstWhere(commitsAt), closeTo(219, 1));
        expect(way.reversed.firstWhere((i) => !commitsAt(i)), closeTo(219, 1));
      });
    }

    test('and under a release past it the row performs', () {
      final motion = row(402);
      commits(motion, 402, share: 0.7, short: 40);
      expect(
        motion.release(1.3, 0, canPerform: true).release,
        SwipeRelease.performs,
      );
    });

    for (final side in GlassSwipeSide.values) {
      test('a row that settles as its finger is taken away has no commit, and '
          'its first action stays stretched to the strip (${side.name})', () {
        final motion = row(402);
        commits(motion, 402, share: 1.01, short: 100, side: side);
        expect(motion.isCommitted, isTrue);
        final from = clock.now + 1;
        motion.advance(from);
        motion.moveTo(from, 0);
        expect(motion.isCommitted, isFalse);
        expect(motion.fullSwipeStretches, isTrue);
        for (
          var t = from;
          motion.offsetValue.valueAt(t).abs() > 1;
          t += 1 / 60
        ) {
          motion.advance(t);
          expect(motion.isCommitted, isFalse);
        }
      });
    }

    test('a row swept off that goes home keeps its first action stretched '
        'to the strip, and opens anew with none', () {
      final motion = row(402);
      commits(motion, 402, share: 1.01, short: 100);
      expect(
        motion.release(clock.now + 1, 0, canPerform: true).release,
        SwipeRelease.performs,
      );
      final strip = motion.stripWidth(side: GlassSwipeSide.trailing);
      final from = clock.now + 1.5;
      motion.moveTo(from, 0);
      for (var t = from; t < from + 3; t += 1 / 60) {
        motion.advance(t);
        expect(motion.fullSwipeStretches, motion.offset.abs() > strip);
      }
      motion.moveTo(from + 3, -strip - 50);
      motion.advance(from + 6);
      expect(motion.fullSwipeStretches, isFalse);
    });

    test('a row opened on its way home from a full swipe keeps its first '
        'action stretched until it stands on its strip', () {
      final motion = row(402);
      const side = GlassSwipeSide.leading;
      commits(motion, 402, share: 1.01, short: 100, side: side);
      expect(
        motion.release(clock.now + 1, 0, canPerform: true).release,
        SwipeRelease.performs,
      );
      final from = clock.now + 1.1;
      motion.advance(from);
      final strip = motion.stripWidth(side: side);
      expect(motion.offset, greaterThan(strip + 50));
      expect(motion.fullSwipeStretches, isTrue);
      motion.open(from, side: side);
      for (var t = from; t < from + 3; t += 1 / 60) {
        motion.advance(t);
        expect(motion.fullSwipeStretches, motion.offset > strip);
      }
    });

    test(
      'a row that a finger takes on its way home from a full swipe keeps its '
      'first action stretched to its strip, under it and let go of',
      () {
        const side = GlassSwipeSide.trailing;
        for (final pull in [0.0, 30.0]) {
          final motion = row(402);
          commits(motion, 402, share: 1.01, short: 100);
          var t = clock.now + 1;
          motion.release(t, 0, canPerform: true);
          final strip = motion.stripWidth(side: side);
          motion.moveTo(t, 0);
          while (motion.offset.abs() > strip + 60) {
            motion.advance(t += 1 / 60);
          }
          expect(motion.fullSwipeStretches, isTrue);
          motion
            ..grab(t)
            ..drag(t, pull);
          expect(motion.isCommitted, isFalse);
          expect(motion.fullSwipeStretches, isTrue);
          motion.release(t, 0, canPerform: true);
          for (final from = t; t < from + 0.2; t += 1 / 60) {
            motion.advance(t);
            expect(motion.fullSwipeStretches, motion.offset.abs() > strip);
          }
          // Once the finger had it at the strip only a commit stretches it.
          final open = motion.offset.abs();
          motion
            ..grab(t)
            ..drag(t, open - strip + 1)
            ..drag(t, open - strip - 60)
            ..advance(t += 1);
          expect(motion.isCommitted, isFalse);
          expect(motion.offset, lessThan(-strip - 40));
          expect(motion.fullSwipeStretches, isFalse);
        }
      },
    );

    test('a list no wider than the row needs no width', () {
      final motion = row(402);
      final pull = 0.7 * motion.commitDistance(side: GlassSwipeSide.leading);
      motion
        ..grab(clock.now)
        ..drag(clock.now, pull, touchX: motion.rowWidth - 49);
      expect(motion.isCommitted, isTrue);
    });

    test("the row's whole way counts, the strip it was taken open on with "
        'it, and a commit takes it past that strip', () {
      for (final (buttons, share) in const [
        ([63.33], 0.66),
        // Actions wider than that share: the least pull past them commits.
        ([102.0, 102.0], null),
      ]) {
        SwipeActionsMotion wide() => row(402)
          ..trailingButtons = buttons
          ..trailingCount = buttons.length;
        final strip = wide().stripWidth(side: GlassSwipeSide.trailing);
        final commit = wide().commitDistance(side: GlassSwipeSide.trailing);
        final needs = share == null ? 0 : share * commit - strip;
        bool at(double pull) =>
            (wide()
                  ..open(0)
                  ..grab(5)
                  ..drag(5, -pull, touchX: 40, listWidth: 402))
                .isCommitted;

        expect(at(needs - 1), isFalse, reason: '$buttons');
        expect(at(needs + 1), isTrue, reason: '$buttons');
      }
    });

    test('and a release performs before the row is there', () {
      final motion = row(402);
      commits(motion, 402, share: 0.7, short: 40);
      expect(
        motion.release(clock.now, 0, canPerform: true).release,
        SwipeRelease.performs,
      );
      expect(motion.offsetValue.target, -motion.rowWidth);
    });
  });

  group('a row that its destructive action sweeps off goes as iOS 27.3 moved '
      'one 370 wide in a list,', () {
    // Open on its two actions, 156.7 points off its place.
    SwipeActionsMotion open() =>
        SwipeActionsMotion(clock: ManualMotionClock(frameRate: 60))
          ..trailingCount = 2
          ..trailingDestructive = true
          ..layOut(
            0,
            width: 370,
            trailing: const [63.33, 63.33],
            leading: const [],
          )
          ..open(-3)
          ..advance(0);

    // Held by a finger past the commit, 347.8 points off its place.
    SwipeActionsMotion held() => open()
      ..grab(-2)
      ..drag(-2, -(356.5 - 156.67))
      ..advance(0);

    // Milliseconds since the action was called, and how far off it stood.
    void goes(SwipeActionsMotion motion, Map<int, double> frames) {
      for (final MapEntry(key: ms, value: off) in frames.entries) {
        motion.advance(ms / 1000);
        expect(-motion.offset, closeTo(off, 14), reason: 'at $ms ms');
      }
    }

    test('pressed and refused at once', () {
      final motion = open();
      expect(-motion.offset, closeTo(156.7, 0.1));
      goes(
        motion
          ..sweep(0)
          ..refused(0.002),
        const {
          15: 164, 32: 188, 49: 218, 65: 241, 82: 250, 99: 248, 115: 233, //
          132: 218, 150: 201, 166: 182, 184: 169, 200: 150, 217: 132, //
          234: 113, 250: 98, 284: 74, 317: 56, 350: 41, 400: 25, 450: 16, //
          500: 9, 600: 3.5, 700: 1.2,
        },
      );
    });

    test('pressed and refused 840 ms later', () {
      final motion = open();
      goes(motion..sweep(0), const {
        15: 164, 32: 188, 49: 218, 65: 247, 82: 273, 99: 295, 115: 313, //
        132: 327, 149: 338, 166: 346, 200: 357, 251: 365, 300: 368, //
        350: 369.4, 416: 370, 840: 370,
      });
      goes(motion..refused(0.84), const {
        900: 364, 917: 347, 934: 323, 950: 295, 966: 267, 984: 238, //
        1000: 206, 1033: 163, 1068: 123, 1100: 92, 1150: 58, 1201: 36, //
        1251: 21, 1300: 13, 1400: 5, 1500: 1.7,
      });
    });

    test('released past the commit and refused at once', () {
      final motion = held();
      expect(-motion.offset, closeTo(347.8, 0.1));
      goes(
        motion
          ..release(0, 0, canPerform: true)
          ..refused(0.002),
        const {
          32: 354, 49: 357, 65: 351, 82: 335, 98: 312, 117: 285, 133: 258, //
          150: 231, 167: 204, 200: 157, 250: 103, 300: 65, 351: 41, //
          401: 25, 500: 9, 600: 3.3,
        },
      );
    });

    test('released past the commit and refused 518 ms later', () {
      final motion = held();
      goes(motion..release(0, 0, canPerform: true), const {
        15: 350, 32: 354, 65: 360, 99: 364, 150: 368, 201: 369, 300: 370, //
      });
      goes(motion..refused(0.518), const {
        582: 364, 599: 347, 615: 323, 632: 295, 649: 267, 682: 206, //
        733: 142, 783: 92, 833: 58, 900: 30, 1000: 11,
      });
    });

    test('pressed, its first button stretches over the row and the others '
        'fade, with a full swipe or without', () {
      for (final fullSwipe in [true, false]) {
        final motion = open()..trailingFullSwipe = fullSwipe;
        var width = motion.strip.buttons.first.width;
        motion.sweep(0);
        for (var t = 0.0; t < 0.6; t += 1 / 60) {
          motion.advance(t);
          final next = motion.strip.buttons.first.width;
          expect(next, inInclusiveRange(width - 0.01, width + 40));
          width = next;
        }
        expect(motion.fullSwipeStretches, isTrue);
        expect(width, closeTo(63.33 + 370 - 156.67, 0.5));
        expect(motion.buttons.first.opacity, closeTo(1, 0.01));
        expect(motion.buttons.last.opacity, closeTo(0.3, 0.01));
      }
    });
  });

  group('a row that a full swipe sends home', () {
    const from = -260.0;

    // Released past the commit at 0.
    SwipeActionsMotion released() {
      final motion = SwipeActionsMotion(clock: ManualMotionClock())
        ..rowWidth = 370
        ..trailingButtons = const [60]
        ..trailingCount = 1
        ..grab(-4)
        ..drag(-3, from);
      expect(motion.isCommitted, isTrue);
      expect(
        motion.release(0, 0, canPerform: true).release,
        SwipeRelease.performs,
      );
      return motion;
    }

    double at(SwipeActionsMotion motion, double t) {
      motion.advance(t);
      return motion.offsetValue.valueAt(t);
    }

    test('stands about two frames on its own ground, then slides', () {
      final motion = released();
      final shown = at(motion, 0);
      final width = motion.strip.buttons.single.width;
      expect(motion.swiped, isFalse);
      for (final t in [0.01, 0.02, 0.03]) {
        expect(at(motion, t), shown);
        expect(motion.swiped, isFalse);
        expect(motion.strip.buttons.single.width, width);
        expect(motion.buttons.single.scale, closeTo(1, 1e-6));
      }
      expect(at(motion, 0.05), greaterThan(shown + 0.5));
      expect(at(motion, 2), closeTo(0, 0.5));
      expect(motion.isSettled, isTrue);
    });

    test('is caught while it stands, and follows the finger from there', () {
      final motion = released();
      final shown = at(motion, 0.016);
      motion.grab(0.016);
      expect(at(motion, 0.1), closeTo(shown, 1e-6));
      motion.drag(0.12, 150);
      expect(at(motion, 0.4), greaterThan(shown + 60));
      expect(
        motion.release(0.4, 0, canPerform: true).release,
        SwipeRelease.opens,
      );
      expect(at(motion, 2), closeTo(-80, 0.5));
    });

    test('opens while it stands', () {
      final motion = released();
      at(motion, 0.016);
      motion.open(0.016);
      expect(at(motion, 2), closeTo(-80, 0.5));
      expect(motion.buttons.single.scale, closeTo(1, 1e-6));
    });

    test('goes on off its place as it leaves its list while it stands', () {
      final motion = released();
      var last = at(motion, 0.016);
      motion.leave(0.016);
      for (var t = 0.032; t < 1; t += 0.016) {
        expect(at(motion, t), lessThanOrEqualTo(last));
        last = motion.offsetValue.valueAt(t);
      }
      expect(last, closeTo(-370, 0.5));
    });
  });

  group("the app's own springs", () {
    SwipeActionsMotion row({bool reduceMotion = false}) =>
        SwipeActionsMotion(clock: ManualMotionClock(frameRate: 60))
          ..traits = MotionTraits(reduceMotion: reduceMotion)
          ..trailingCount = 3
          ..spring = const Spring(duration: 0.6, bounce: 0.4)
          ..actionSpring = const Spring(duration: 0.3, bounce: 0.3)
          ..stagger = 0.1
          ..layOut(
            0,
            width: 370,
            trailing: const [50, 50, 50],
            leading: const [],
          );

    List<double> scales(SwipeActionsMotion motion) => [
      for (final look in motion.looks) look.scale,
    ];

    test('bring the actions in one after another, the outermost first', () {
      final motion = row()..open(0);
      List<double> at(double t) => scales(motion..advance(t));
      expect(at(0.09)[0], greaterThan(0.3));
      expect(at(0.09).skip(1), everyElement(0));
      final later = at(0.19);
      expect(later[1], greaterThan(0.3));
      expect(later[2], 0);
      // Each is the one before it, a stagger later.
      final first = at(0.25)[0];
      expect(at(0.35)[1], closeTo(first, 1e-9));
      expect(at(0.45)[2], closeTo(first, 1e-9));
      expect(at(3), everyElement(closeTo(1, 0.001)));
      expect(motion.offset, closeTo(-190, 0.001));
    });

    test('take the row past its strip and back', () {
      final motion = row()..open(0);
      var furthest = 0.0;
      for (var t = 0.0; t < 2; t += 0.01) {
        motion.advance(t);
        furthest = math.min(furthest, motion.offset);
      }
      expect(furthest, lessThan(-195));
      expect(motion.offset, closeTo(-190, 0.01));
    });

    test('take the row past its place, where a finger takes it as it stands, '
        'and pulls it back from its place at once', () {
      final motion = row()..open(0);
      var t = 3.0;
      motion
        ..advance(t)
        ..moveTo(t, 0);
      while (motion.offset < 10) {
        motion.advance(t += 1 / 120);
      }
      final past = motion.offset;
      motion
        ..grab(t)
        ..drag(t, 0);
      expect(motion.offset, past);
      // The row goes home under a finger that holds still.
      motion.advance(t += 3);
      expect(motion.offset, closeTo(0, 0.01));
      motion
        ..drag(t, -30)
        ..advance(t += 1);
      expect(motion.offset, closeTo(-30, 0.01));
      motion
        ..drag(t, 30)
        ..advance(t += 1);
      expect(motion.offset, closeTo(0, 0.01));
    });

    test('leave a row that closes at once, whatever has not come yet', () {
      final motion = row()
        ..open(0)
        ..moveTo(0.05, 0);
      for (var t = 0.05; t < 2; t += 0.01) {
        motion.advance(t);
        expect(scales(motion).skip(1), everyElement(0));
      }
      expect(motion.offset, closeTo(0, 0.001));
    });

    test('give way to the measured motion under Reduce Motion', () {
      final reduced = row(reduceMotion: true)..open(0);
      final plain = row(reduceMotion: true)
        ..spring = null
        ..actionSpring = null
        ..stagger = 0
        ..open(0);
      for (var t = 0.0; t < 1; t += 0.05) {
        reduced.advance(t);
        plain.advance(t);
        expect(reduced.offset, plain.offset);
        expect(reduced.buttons, plain.buttons);
      }
    });
  });

  test('whatever takes a row on its way takes its buttons as they stand', () {
    for (var seed = 0; seed < 400; seed++) {
      final random = math.Random(seed);
      final motion = SwipeActionsMotion(clock: ManualMotionClock(frameRate: 60))
        ..trailingCount = 2
        ..leadingCount = 1
        ..trailingFullSwipe = random.nextBool()
        ..leadingFullSwipe = random.nextBool()
        ..trailingDestructive = random.nextBool()
        ..leadingDestructive = random.nextBool()
        // Every other row moves on the app's own springs, one action after
        // another.
        ..spring = seed.isOdd ? Spring.bouncy : null
        ..actionSpring = seed.isOdd ? const Spring(bounce: 0.5) : null
        ..stagger = seed.isOdd ? 0.08 : 0
        ..layOut(0, width: 370, trailing: const [80, 60], leading: const [70]);
      var t = 0.0;
      var at = 0.0;
      final log = <String>[];
      void holds(String name, void Function() take) {
        motion.advance(t);
        final (offset, buttons) = (motion.offset, motion.buttons);
        take();
        final (nowOffset, nowButtons) = (motion.offset, motion.buttons);
        log.add(
          '$name at ${t.toStringAsFixed(3)}: $offset $buttons -> '
          '$nowOffset $nowButtons',
        );
        final reason = 'seed $seed\n${log.join('\n')}';
        expect(nowOffset, closeTo(offset, 1e-6), reason: reason);
        expect(nowButtons.length, buttons.length, reason: reason);
        for (final (i, button) in buttons.indexed) {
          final now = nowButtons[i];
          // One that shows nothing may start anew, and shows nothing still.
          if (!button.shows) {
            expect(now.shows, isFalse, reason: reason);
            continue;
          }
          expect(now.width, closeTo(button.width, 0.01), reason: reason);
          expect(now.center, closeTo(button.center, 0.01), reason: reason);
          expect(now.scale, closeTo(button.scale, 1e-6), reason: reason);
          expect(now.opacity, closeTo(button.opacity, 1e-6), reason: reason);
        }
      }

      for (var step = 0; step < 12; step++) {
        if (motion.held) {
          if (random.nextInt(3) > 0) {
            for (var i = random.nextInt(6); i >= 0; i--) {
              at += (random.nextDouble() - 0.5) * 120;
              motion.drag(t, at);
              t += 1 / 60;
            }
          } else {
            holds(
              'release',
              () => motion.release(
                t,
                (random.nextDouble() - 0.5) * 2000,
                canPerform: random.nextBool(),
              ),
            );
          }
        } else {
          switch (random.nextInt(5)) {
            case 0:
              final side = GlassSwipeSide.values[random.nextInt(2)];
              holds('open', () => motion.open(t, side: side));
            case 1:
              holds('close', () => motion.moveTo(t, 0));
            default:
              at = 0;
              holds('grab', () => motion.grab(t));
              holds('drag by nothing', () => motion.drag(t, 0));
          }
        }
        t += random.nextInt(20) / 60;
        motion.advance(t);
      }
    }
  });
}
