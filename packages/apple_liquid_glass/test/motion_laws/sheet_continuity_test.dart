import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_event.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_layout.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_motion.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

const _screen = Size(402, 874);
const _medium = GlassSheetDetent.medium;
const _large = GlassSheetDetent.large;
const _low = GlassSheetDetent.height(72);
const _fixed = GlassSheetDetent.height(300);
const _frame = 1 / 120;

/// A sheet of [detents] that opens at [selected] at 0, out of a card where
/// [zooms].
SheetMotion _opening(
  List<GlassSheetDetent> detents, {
  GlassSheetDetent? selected,
  bool zooms = false,
  void Function(SheetEvent event)? onEvent,
}) {
  final motion = SheetMotion.presented(
    onEvent: onEvent,
    clock: ManualMotionClock(frameRate: 120),
  )..displayRadius = 62;
  if (zooms) {
    motion.sourceMoved(
      0,
      const SourceGeometry(rect: Rect.fromLTWH(20, 600, 100, 50)),
    );
  }
  return motion
    ..layout(
      0,
      SheetLayout(
        size: _screen,
        detents: detents,
        selected: selected ?? detents.first,
        padding: const EdgeInsets.only(top: 62, bottom: 34),
      ),
    )
    ..open(0);
}

void _keyboard(
  SheetMotion motion,
  double t,
  double height, {
  bool springs = false,
}) => motion.layout(
  t,
  motion.lastLayout!.copyWith(keyboard: height),
  keyboardSprings: springs,
);

/// The sheet's frame as far as the screen shows it.
Rect _shown(SheetMotion motion) => motion
    .visibleRect(_screen.height)
    .intersect(const Rect.fromLTRB(-100, -100, 502, 874));

/// Expects [change] at [t] to leave the sheet and what it dims where they were.
void _staysThrough(
  SheetMotion motion,
  double t,
  void Function() change, {
  double within = 0.5,
}) {
  motion.advance(t);
  final (rect, entry, dimming) = (_shown(motion), motion.entry, motion.dimming);
  final (depth, recede) = (motion.entry * motion.dock, motion.recede);
  change();
  final now = _shown(motion);
  final reason = '$t';
  expect(now.top, closeTo(rect.top, within), reason: reason);
  // One caught on its way in has what the screen cut off taken off its height.
  if (rect.bottom < _screen.height) {
    expect(
      now.bottom,
      closeTo(rect.bottom, within),
      reason: reason,
    );
  }
  expect(now.width, closeTo(rect.width, within), reason: reason);
  expect(motion.entry, closeTo(entry, 0.01), reason: reason);
  expect(motion.dimming, closeTo(dimming, 0.01), reason: reason);
  expect(motion.entry * motion.dock, closeTo(depth, 0.02), reason: reason);
  expect(motion.recede, closeTo(recede, 0.01), reason: reason);
}

void main() {
  test('a keyboard announced while a sheet of one height comes in leaves the '
      'dim where it is', () {
    final motion = _opening([_fixed]);
    _staysThrough(
      motion,
      0.1,
      () => _keyboard(motion, 0.1, 336, springs: true),
      within: 2,
    );
    motion.advance(2);
    expect(motion.dimming, closeTo(1, 1e-6));
  });

  test('a sheet still on its way as the keyboard goes down frame by frame '
      'stays on the screen', () {
    for (var wait = 0; wait < 20; wait++) {
      final motion = _opening([_low, _medium, _large])..advance(2);
      _keyboard(motion, 2, 336);
      motion
        ..advance(3)
        ..dragStart(3, 100)
        ..dragUpdate(3.05, 150)
        ..dragEnd(3.05, 0);
      expect(motion.index, 1);
      var t = 3.05 + wait * _frame;
      motion.advance(t);
      for (var i = 1; i <= 30; i++) {
        motion.advance(t += _frame);
        _keyboard(motion, t, 336 * (1 - i / 30));
        final rect = motion.visibleRect(_screen.height);
        expect(rect.bottom, inInclusiveRange(845, 895), reason: '$wait, $i');
        expect(rect.top, inInclusiveRange(60, 500), reason: '$wait, $i');
      }
    }
  });

  test('a sheet growing to its largest detent goes on from where it is as a '
      'keyboard begins to come up', () {
    final motion = _opening([_medium, _large])..advance(2);
    motion.animateTo(2, 1);
    motion.advance(2.05);
    final top = _shown(motion).top;
    motion.layout(
      2.05,
      motion.lastLayout!.copyWith(selected: _large, keyboard: 11),
    );
    expect(_shown(motion).top, closeTo(top, 12));
  });

  test('a sheet leaves room above it on its spring where the keyboard moves in '
      'that frame', () {
    for (final (from, to) in [(62.0, 72.0), (72.0, 62.0)]) {
      final motion = _opening([_medium, _large], selected: _large)..advance(2);
      final still = motion.lastLayout!;
      motion
        ..layout(
          2,
          still.copyWith(
            padding: still.padding.copyWith(top: from),
            keyboard: 300,
          ),
        )
        ..advance(4);
      expect(_shown(motion).top, moreOrLessEquals(from, epsilon: 0.01));

      motion.layout(
        4,
        still.copyWith(
          padding: still.padding.copyWith(top: to),
          keyboard: 301,
        ),
      );
      expect(_shown(motion).top, moreOrLessEquals(from, epsilon: 0.01));
      motion.advance(6);
      expect(_shown(motion).top, moreOrLessEquals(to, epsilon: 0.01));
    }
  });

  test('a finger that catches a sheet a keyboard had taller finds it where it '
      'is and does not stretch it off', () {
    final motion = _opening([_fixed]);
    _keyboard(motion, 0, 336, springs: true);
    motion.advance(2);
    _keyboard(motion, 2, 0, springs: true);
    _staysThrough(motion, 2.02, () {
      motion
        ..dragStart(2.02, 300)
        ..dragUpdate(2.02, 300);
    });
    for (var i = 1; i <= 120; i++) {
      final t = 2.02 + i * _frame;
      motion
        ..advance(t)
        ..dragUpdate(t, 300);
      expect(_shown(motion).width, inInclusiveRange(375, 402), reason: '$i');
    }
    expect(motion.height, closeTo(motion.heights.single, 0.5));
  });

  test('a finger that catches a sheet that may not leave on its way in finds '
      'it where it is, and has tried nothing by that', () {
    final events = <SheetEvent>[];
    final motion = _opening([_fixed], onEvent: events.add)..dismissible = false;
    _staysThrough(motion, 0.1, () {
      motion
        ..dragStart(0.1, 700)
        ..dragUpdate(0.1, 700);
    });
    motion.dragEnd(0.1, 0);
    expect(events, isEmpty);
    motion.advance(2);
    expect(motion.offset, closeTo(0, 0.01));
    // One at rest that a finger pulls as far tells of it.
    motion
      ..dragStart(2, 600)
      ..dragUpdate(2.1, 800)
      ..dragEnd(2.1, 0);
    expect(events.single, isA<SheetDismissRefused>());
  });

  test('Android back takes a sheet from a finger that scrubs it into its '
      'source where it is', () {
    final motion = _opening([_large], zooms: true)
      ..advance(2)
      ..dragStart(2, 300);
    for (var i = 0; i <= 60; i++) {
      motion.dragUpdate(2 + i * _frame, 300 + 4.0 * i);
    }
    motion.advance(3);
    motion.dragUpdate(3, 540);
    _staysThrough(motion, 3, () {
      motion
        ..backStarted(3)
        ..backMoved(3, 0);
    });
    motion.advance(3.5);
    expect(_shown(motion).width, lessThan(380));
    motion
      ..backEnded(3.5, commits: false, velocity: 0)
      ..advance(6);
    expect(motion.zoom, isNull);
    expect(_shown(motion).width, closeTo(402, 0.5));
  });

  test("a sheet that Android's back has pulled down from its largest detent "
      'leaves as it stood', () {
    final motion = _opening([_medium, _large], selected: _large)
      ..advance(2)
      ..backStarted(2);
    for (var i = 0; i <= 30; i++) {
      motion.backMoved(2 + i * _frame, i / 100);
    }
    motion.advance(2.5);
    expect(_shown(motion).width, lessThan(396));
    _staysThrough(motion, 2.5, () {
      motion
        ..backEnded(2.5, commits: true, velocity: 1)
        ..leave(2.5);
    });
    motion.advance(2.54);
    expect(_shown(motion).width, lessThan(396));
    motion.advance(5);
    expect(motion.isDismissed, isTrue);
  });

  test('a sheet dragged down from its largest detent and thrown away stays as '
      'wide as the finger had it', () {
    final motion = _opening([_medium, _large], selected: _large)
      ..advance(2)
      ..dragStart(2, 100);
    for (var i = 0; i <= 60; i++) {
      motion.dragUpdate(2 + i * _frame, 100 + 10.0 * i);
    }
    _staysThrough(motion, 2.5, () => motion.dragEnd(2.5, 1500), within: 1);
    motion.advance(2.55);
    expect(_shown(motion).width, lessThan(390));
  });

  test('a sheet thrown away while pulled taller than its smallest detent '
      'leaves whole', () {
    final motion = _opening([_medium, _large])
      ..advance(2)
      ..dragStart(2, 500)
      ..dragUpdate(2.1, 380)
      ..dragEnd(2.1, 6000);
    expect(motion.isDismissing, isTrue);
    motion.advance(5);
    expect(
      motion.visibleRect(_screen.height).top,
      greaterThanOrEqualTo(_screen.height - 0.5),
    );
  });

  test('a sheet that leaves as a keyboard comes up is off the screen before '
      'it is gone', () {
    for (final springs in [true, false]) {
      final motion = _opening([_medium, _large])..advance(2);
      motion.dismiss(2);
      var t = 2.0;
      for (var i = 1; !motion.isDismissed; i++) {
        motion.advance(t += _frame);
        if (springs && i == 10) _keyboard(motion, t, 336, springs: true);
        if (!springs && i >= 10 && i < 40) _keyboard(motion, t, 11.2 * (i - 9));
        expect(i, lessThan(300));
      }
      expect(
        motion.visibleRect(_screen.height).top,
        greaterThanOrEqualTo(_screen.height - 1),
        reason: '$springs',
      );
    }
  });

  group('a window that changes its size', () {
    const turned = Size(874, 402);

    void turn(SheetMotion motion, double t) => motion.layout(
      t,
      SheetLayout(
        size: turned,
        detents: motion.lastLayout!.detents,
        selected: motion.lastLayout!.selected,
        padding: const EdgeInsets.only(bottom: 21),
        stance: const FullScreenSheetStance(),
      ),
    );

    void resize(SheetMotion motion, double t, double height) => motion.layout(
      t,
      SheetLayout(
        size: Size(_screen.width, height),
        detents: motion.lastLayout!.detents,
        selected: motion.lastLayout!.selected,
        padding: motion.lastLayout!.padding,
      ),
    );

    double topOf(SheetMotion motion) =>
        motion.visibleRect(motion.lastLayout!.size.height).top;

    /// How far up its window [motion] draws the sheet, 1 at its top.
    double share(SheetMotion motion) =>
        1 - topOf(motion) / motion.lastLayout!.size.height;

    for (final (way, start) in <(String, void Function(SheetMotion))>[
      ('goes down to a lower detent', (motion) => motion.animateTo(2, 0)),
      ('goes up to a higher detent', (motion) => motion.animateTo(2, 2)),
      ('leaves', (motion) => motion.dismiss(2)),
    ]) {
      test('has no sheet that $way stand above it once it turned', () {
        for (var wait = 0; wait < 40; wait++) {
          final motion = _opening([_low, _medium, _large], selected: _medium)
            ..advance(2);
          start(motion);
          var t = 2 + wait * _frame;
          motion.advance(t);
          turn(motion, t);
          for (var i = 0; i < 60; i++) {
            expect(
              topOf(motion),
              greaterThan(-0.5),
              reason: 'turned after $wait frames, $i later',
            );
            motion.advance(t += _frame);
          }
        }
      });
    }

    // Measured on the iOS 27.3 simulator, large to medium and coming in as a
    // phone turns: the place goes over with the turn, and the sheet is as many
    // points from it as on its way without the turn.
    for (final (way, starts, start)
        in <(String, double, void Function(SheetMotion))>[
          ('comes in', 0, (motion) {}),
          (
            'goes down to a lower detent',
            2,
            (motion) => motion.animateTo(2, 0),
          ),
          ('goes up to a higher detent', 2, (motion) => motion.animateTo(2, 2)),
          ('leaves', 2, (motion) => motion.dismiss(2)),
        ]) {
      test('has a sheet that $way go on as many points from its place', () {
        SheetMotion sheet() {
          final motion = _opening([_low, _medium, _large], selected: _medium);
          if (starts > 0) motion.advance(starts);
          start(motion);
          return motion;
        }

        const taller = 1000.0;
        final place = topOf(sheet()..advance(starts + 4));
        final (rests, goes) = (sheet(), starts + 4);
        rests.advance(goes);
        resize(rests, goes, taller);
        final placeThere = topOf(rests);
        for (var wait = 1; wait < 60; wait += 3) {
          final (left, resized) = (sheet(), sheet());
          var t = starts + wait * _frame;
          resized.advance(t);
          resize(resized, t, taller);
          for (var i = 0; i < 60; i++) {
            left.advance(t);
            resized.advance(t);
            expect(
              topOf(resized) - placeThere,
              // The gap under a floating sheet closes over the way between two
              // detents, which is another one there.
              closeTo(topOf(left) - place, 3),
              reason: 'resized after $wait frames, $i later',
            );
            t += _frame;
          }
        }
      });
    }

    test('has no sheet that goes up stand below its smallest detent', () {
      final rests = _opening([_medium, _large])..advance(2);
      resize(rests, 2, _screen.height / 2);
      for (var wait = 0; wait < 40; wait++) {
        final motion = _opening([_medium, _large])
          ..advance(2)
          ..animateTo(2, 1);
        var t = 2 + wait * _frame;
        motion.advance(t);
        resize(motion, t, _screen.height / 2);
        for (var i = 0; i < 60; i++) {
          expect(
            topOf(motion),
            // Its gap to the bottom goes over from the one it had.
            lessThan(topOf(rests) + 8),
            reason: 'resized after $wait frames, $i later',
          );
          motion.advance(t += _frame);
        }
      }
    });

    test('keeps a sheet under the finger that holds it', () {
      final motion = _opening([_medium, _large])
        ..advance(2)
        ..dragStart(2, 500)
        ..dragUpdate(2, 350);
      var t = 2.0;
      for (var i = 1; i <= 24; i++) {
        final was = share(motion);
        resize(motion, t += _frame, _screen.height - 12 * i);
        expect(share(motion), closeTo(was, 0.012), reason: '$i');
        final top = _shown(motion).top;
        motion.dragUpdate(t, 350);
        expect(_shown(motion).top, closeTo(top, 0.01), reason: '$i');
        motion.dragUpdate(t, 349);
        expect(_shown(motion).top, closeTo(top - 1, 0.3), reason: '$i');
        motion.dragUpdate(t, 350);
      }
    });
  });

  test('whatever takes a sheet that slides, it goes on from where it is', () {
    for (var seed = 0; seed < 400; seed++) {
      final random = math.Random(seed);
      final sets = [
        [_medium, _large],
        [_low, _medium, _large],
        [_large],
        [_fixed],
      ];
      final detents = sets[random.nextInt(sets.length)];
      final motion = _opening(
        detents,
        selected: detents[random.nextInt(detents.length)],
      );
      var t = 0.05;
      for (var step = 0; step < 10; step++) {
        t += random.nextDouble() * 0.2;
        final up = motion.lastLayout!.keyboard == 0;
        final to = random.nextInt(motion.heights.length);
        _staysThrough(
          motion,
          t,
          () {
            switch (random.nextInt(5)) {
              case 0:
                motion
                  ..dragStart(t, 500)
                  ..dragUpdate(t, 500);
              case 1:
                motion.dragCancel(t);
              case 2:
                motion.backStarted(t);
              case 3:
                motion
                  ..backEnded(t, commits: false, velocity: 0)
                  ..animateTo(t, to);
              case 4:
                _keyboard(motion, t, up ? 336 : 0, springs: true);
            }
          },
          // A finger that takes a floating sheet still growing to its smallest
          // detent slides it down by the rest, which closes the gap under it.
          within: 10,
        );
      }
    }
  });
}
