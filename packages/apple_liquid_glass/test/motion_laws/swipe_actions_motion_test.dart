import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/motion_laws/swipe_actions_motion.dart'
    show SwipeActionsMotionInternal, SwipeButton;
import 'package:flutter_test/flutter_test.dart';

void main() {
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
        -motion.offsetValue.valueAt(t) - strip,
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

  test('a full swipe commits where UIKit sets it: a destructive first '
      'action short of the row by its insets and 64, 29 leading; another '
      'at 0.525 of the row, at least 20 past its open strip', () {
    final motion = SwipeActionsMotion(clock: ManualMotionClock(frameRate: 60))
      ..rowWidth = 370
      ..trailingButtons = const [60]
      ..trailingCount = 1
      ..leadingButtons = const [72.98, 72.98]
      ..leadingCount = 2
      ..trailingDestructive = true;
    // The two commits measured on a 370 point row.
    expect(
      motion.commitDistance(side: GlassSwipeSide.trailing),
      closeTo(284.33, 1e-9),
    );
    expect(
      motion.commitDistance(side: GlassSwipeSide.leading),
      closeTo(195.96, 1e-9),
    );
    motion
      ..trailingDestructive = false
      ..leadingDestructive = true;
    expect(
      motion.commitDistance(side: GlassSwipeSide.trailing),
      closeTo(0.525 * 370, 1e-9),
    );
    expect(
      motion.commitDistance(side: GlassSwipeSide.leading),
      closeTo(370 - 21.67 - 29, 1e-9),
    );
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
    expect(
      back.release(0.05, 30, canPerform: true).release,
      SwipeRelease.opens,
    );
    expect(back.offsetValue.velocityAt(0.05), 0);
    final fast = row()
      ..grab(0)
      ..drag(0.05, -40);
    fast.release(0.05, -100000, canPerform: true);
    // 30 points left to the 70 point strip.
    expect(fast.offsetValue.velocityAt(0.05), closeTo(-200 * 30, 1e-6));
  });

  group('a release goes as UIKit 27.2 swipe handler decides it '
      '(swipe actions passport, release velocity and the far-edge commit)', () {
    final clock = ManualMotionClock(frameRate: 60);
    // The probe's row: 370 wide, a destructive Delete and Archive at 69.67,
    // open at 169.33, committing at 284.33.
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

    test('a full swipe commits only on a move that reaches 284.33: a 3000 '
        'point a second release whose last move stood at 261.67 opens, one '
        'whose move reached 295.67 performs', () {
      expect(released([-200, -261.67], -2536), SwipeRelease.opens);
      expect(released([-200, -295.67], -3572), SwipeRelease.performs);
      expect(released([-200, -284.33], 0), SwipeRelease.performs);
    });

    test('a full swipe brought back under its commit goes by the same '
        'rule, its 50.33 point step kept: moving back it closes, held where '
        'the row would open it opens', () {
      expect(released([-320, -160], 400), SwipeRelease.closes);
      expect(released([-320, -160], 0), SwipeRelease.opens);
      expect(released([-320, -40], 0), SwipeRelease.opens);
      expect(released([-320, -30], 0), SwipeRelease.closes);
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

    test('the row goes to where a whole swipe commits, on a spring, the '
        'finger moving it along; it stays there under a release that '
        'performs, and lets go of the commit only where a whole swipe '
        'would', () {
      final motion = row(402);
      final commit = motion.commitDistance(side: GlassSwipeSide.trailing);
      final pull = 0.7 * commit;
      double shown() => -motion.offset;
      commits(motion, 402, share: 0.7, short: 40);
      expect(shown(), pull);
      final whole = commit + SwipeActionsMotion.commitStep;
      motion.drag(0.1, -pull - 10, touchX: 30, listWidth: 402);
      expect(shown(), inExclusiveRange(pull + 10, whole + 10));
      motion.drag(1, -pull - 10, touchX: 30, listWidth: 402);
      expect(shown(), closeTo(whole + 10, 0.01));
      motion.drag(1.1, -pull + SwipeActionsMotion.commitStep - 1);
      expect(motion.isCommitted, isTrue);
      motion.drag(1.2, -pull + SwipeActionsMotion.commitStep + 1);
      expect(motion.isCommitted, isFalse);
      motion.drag(1.3, -pull, touchX: 40, listWidth: 402);
      expect(motion.isCommitted, isTrue);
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
        final from = clock.now;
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
        motion.release(clock.now, 0, canPerform: true).release,
        SwipeRelease.performs,
      );
      final strip = motion.stripWidth(side: GlassSwipeSide.trailing);
      final from = clock.now + 0.5;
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
        motion.release(clock.now, 0, canPerform: true).release,
        SwipeRelease.performs,
      );
      final from = clock.now + 0.1;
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
          motion.release(clock.now, 0, canPerform: true);
          final strip = motion.stripWidth(side: side);
          var t = clock.now;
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
            ..drag(t, open - strip - 60);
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

    test('a leading one steps as far, so a finger that trembles on the commit '
        'does not leave it', () {
      final motion = row(402);
      final commit = motion.commitDistance(side: GlassSwipeSide.leading);
      final pull = 0.7 * commit;
      commits(
        motion,
        402,
        share: 0.7,
        short: 40,
        side: GlassSwipeSide.leading,
      );
      void back(double by) =>
          motion.drag(clock.now, pull - by, touchX: 362 - by, listWidth: 402);
      for (final by in const [0.7, 0.0, 0.7, 1.0, 0.0, 49.0]) {
        back(by);
        expect(motion.isCommitted, isTrue, reason: '$by back');
      }
      back(SwipeActionsMotion.commitStep + 1);
      expect(motion.isCommitted, isFalse);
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

  group('a row that a full swipe sends home', () {
    const from = -260.0;

    // Released past the commit at 0.
    SwipeActionsMotion released() {
      final motion = SwipeActionsMotion(clock: ManualMotionClock())
        ..rowWidth = 370
        ..trailingButtons = const [60]
        ..trailingCount = 1
        ..grab(-1)
        ..drag(-0.5, from);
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
        expect(motion.appear, 1);
      }
      expect(at(motion, 0.05), greaterThan(shown + 0.5));
      expect(at(motion, 2), closeTo(0, 0.5));
      expect(motion.isSettled, isTrue);
    });

    test('is caught while it stands, and follows the finger from there', () {
      final motion = released();
      final shown = at(motion, 0.016);
      motion.grab(0.016);
      expect(at(motion, 0.1), shown);
      motion.drag(0.12, 150);
      expect(at(motion, 0.12), greaterThan(shown + 60));
      expect(
        motion.release(0.13, 0, canPerform: true).release,
        SwipeRelease.opens,
      );
      expect(at(motion, 2), closeTo(-80, 0.5));
    });

    test('opens while it stands', () {
      final motion = released();
      at(motion, 0.016);
      motion.open(0.016);
      expect(at(motion, 2), closeTo(-80, 0.5));
      expect(motion.appear, 1);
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

    test('bring the actions in one after another, the outermost first', () {
      final motion = row()..open(0);
      List<double> at(double t) => (motion..advance(t)).appears;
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
      motion.drag(t, -20);
      expect(motion.offset, closeTo(past - 20, 1e-9));
      motion
        ..advance(t + 2)
        ..drag(t + 2, -30);
      expect(motion.offset, closeTo(-30, 1e-9));
      motion.drag(t + 2, 30);
      expect(motion.offset, 0);
    });

    test('leave a row that closes at once, whatever has not come yet', () {
      final motion = row()
        ..open(0)
        ..moveTo(0.05, 0);
      for (var t = 0.05; t < 2; t += 0.01) {
        motion.advance(t);
        expect(motion.appears.skip(1), everyElement(0));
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
        expect(reduced.appears, plain.appears);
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
      ({
        double offset,
        List<SwipeButton> buttons,
        List<double> appears,
        double fade,
      })
      look() => (
        offset: motion.offsetValue.valueAt(t),
        buttons: motion.strip.buttons,
        appears: motion.appears,
        fade: motion.fade,
      );
      void holds(String name, void Function() take) {
        motion.advance(t);
        final before = look();
        take();
        final after = look();
        log.add('$name at ${t.toStringAsFixed(3)}: $before -> $after');
        final reason = 'seed $seed\n${log.join('\n')}';
        expect(after.offset, closeTo(before.offset, 1e-6), reason: reason);
        expect(after.buttons.length, before.buttons.length, reason: reason);
        for (final (i, button) in before.buttons.indexed) {
          final now = after.buttons[i];
          // One that shows nothing may start anew, and shows nothing still.
          final (from, to) = (before.appears[i], after.appears[i]);
          // A bouncy spring takes both under 0, where nothing is drawn.
          double drawn(double width, double scale, double fade) =>
              width * math.max(0, scale) * math.max(0, fade);
          if (drawn(button.width, from, before.fade) < 1e-3) {
            expect(
              drawn(now.width, to, after.fade),
              lessThan(1e-3),
              reason: reason,
            );
            continue;
          }
          expect(now.width, closeTo(button.width, 0.01), reason: reason);
          expect(now.center, closeTo(button.center, 0.01), reason: reason);
          expect(to, closeTo(from, 1e-6), reason: reason);
          expect(after.fade, closeTo(before.fade, 1e-6), reason: reason);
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
