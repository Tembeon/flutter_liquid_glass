import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/src/foundation/sheet_detent.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_event.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_layout.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_motion.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/onset.dart';

const _layout = SheetLayout(
  size: Size(402, 874),
  padding: EdgeInsets.only(top: 62, bottom: 34),
  detents: [GlassSheetDetent.large, GlassSheetDetent.medium],
  selected: GlassSheetDetent.medium,
);

SheetMotion _shown({void Function(SheetEvent event)? onEvent}) {
  final motion = SheetMotion.presented(onEvent: onEvent);
  motion.open(0);
  motion.layout(0, _layout);
  motion.advance(3);
  return motion;
}

void main() {
  test('a full-screen placement lays the sheet out as a full-screen sheet '
      'was: hung from the bottom edge, every detent the container, the '
      'large one docked, no capsule', () {
    const layout = SheetLayout(
      size: Size(874, 402),
      padding: EdgeInsets.only(bottom: 21),
      detents: [GlassSheetDetent.height(80), GlassSheetDetent.large],
      selected: GlassSheetDetent.large,
      stance: FullScreenSheetStance(),
    );
    expect(layout.fullScreen, isTrue);
    expect(layout.edgeAttached, isTrue);
    expect(layout.form, isFalse);
    final resolved = layout.resolve();
    expect(resolved.heights, [402, 402]);
    expect(resolved.capsules, [false, false]);
    expect(resolved.docked, 1);
    expect(layout.keyboardOverSheet, 0);
    expect(
      layout.copyWith(keyboard: 120).keyboardOverSheet,
      120,
      reason: 'the keyboard is not lifted by a bottom safe area',
    );

    const card = FormSheetStance(Rect.fromLTWH(117, 107, 580, 660));
    expect(
      card,
      isNot(const FloatingSheetStance(Rect.fromLTWH(117, 107, 580, 660))),
    );
    expect(card.toString(), startsWith('FormSheetStance(Rect.'));
    const floating = SheetLayout(
      size: Size(580, 874),
      detents: [GlassSheetDetent.large],
      selected: GlassSheetDetent.large,
      stance: card,
    );
    expect(floating.edgeAttached, isFalse);
    expect(floating.form, isTrue);
    expect(floating.copyWith(keyboard: 10).stance, card);
    expect(
      floating,
      isNot(
        const SheetLayout(
          size: Size(580, 874),
          detents: [GlassSheetDetent.large],
          selected: GlassSheetDetent.large,
          stance: FloatingSheetStance(Rect.fromLTWH(117, 107, 580, 660)),
        ),
      ),
    );
  });

  test('a resize that reorders the detents moves the docked and the '
      'undimmed detent with them', () {
    const detents = [GlassSheetDetent.large, GlassSheetDetent.height(700)];
    SheetLayout at(double height) => SheetLayout(
      size: Size(402, height),
      padding: const EdgeInsets.only(top: 62, bottom: 34),
      detents: detents,
      selected: GlassSheetDetent.large,
      largestUndimmed: detents.first,
    );
    final motion = SheetMotion.presented();
    motion.open(0);
    motion.layout(0, at(874));
    motion.advance(3);
    expect(motion.dockedIndex, 1);
    expect(motion.undimmedIndex, 1);
    motion.layout(3, at(700));
    expect(motion.dockedIndex, 0);
    expect(motion.undimmedIndex, 0);
  });

  test('a press swells a floating sheet, and not under Reduce Motion', () {
    final motion = _shown();
    final rest = motion.scale;
    motion.traits = const MotionTraits(reduceMotion: true);
    motion.press(3);
    motion.advance(4);
    expect(motion.scale, rest);
    motion.unpress(4);
    motion.traits = const MotionTraits();
    motion.press(5);
    motion.advance(6);
    expect(motion.scale, greaterThan(rest));
  });

  test("UIKit's top offset is 10 on a phone with a home indicator in "
      'compact width, 8 compact in height, and 20 elsewhere', () {
    double offset({
      bool phone = true,
      bool homeIndicator = true,
      bool compactWidth = true,
      bool compactHeight = false,
      bool innerDisplay = false,
    }) => SheetLayout.topOffsetFor(
      phone: phone,
      homeIndicator: homeIndicator,
      compactWidth: compactWidth,
      compactHeight: compactHeight,
      innerDisplay: innerDisplay,
    );
    expect(offset(), 10);
    expect(offset(compactHeight: true, compactWidth: false), 8);
    expect(offset(homeIndicator: false), 20);
    expect(offset(phone: false, compactWidth: false), 20);
    expect(offset(innerDisplay: true), 20);
  });

  test('the medium detent stands no taller than below a crease across the '
      'window, for a detent that reads it too, and a keyboard raises it from '
      'there', () {
    const size = Size(653, 951);
    const padding = EdgeInsets.only(top: 82, bottom: 34);
    final most = SheetLayout.mediumBelowCrease(size.height, padding);
    expect(most, 421.5);
    List<double> values({double keyboard = 0, double? mediumMaximum}) {
      final heights = SheetLayout(
        size: size,
        padding: padding,
        keyboard: keyboard,
        mediumMaximum: mediumMaximum,
        detents: [
          GlassSheetDetent.medium,
          GlassSheetDetent.custom(
            (context) => context.resolvedValueOf(GlassSheetDetent.medium)! + 50,
          ),
          const GlassSheetDetent.fraction(0.56),
          GlassSheetDetent.large,
        ],
        selected: GlassSheetDetent.medium,
      ).resolve();
      return [for (final height in heights.heights) height - padding.bottom];
    }

    expect(values(mediumMaximum: most), [
      421.5,
      closeTo(467.6, 1e-9),
      471.5,
      835,
    ]);
    expect(values(), [
      closeTo(467.6, 1e-9),
      closeTo(467.6, 1e-9),
      closeTo(517.6, 1e-9),
      835,
    ]);
    expect(values(mediumMaximum: 600), values());
    expect(values(mediumMaximum: most, keyboard: 300).first, 721.5);
  });

  test('a sheet recedes by 16 points at each side, and by 20 on a phone wider '
      'than 402 points, unless its window has a safe area at both sides or the '
      'sheet stands clear of them', () {
    double margin(
      double width, {
      bool insetBothSides = false,
      bool clearOfSides = false,
    }) => SheetLayout.recede(
      depth: 1,
      recede: 1,
      width: width,
      top: 8,
      fullTop: 8,
      topOffset: 10,
      insetBothSides: insetBothSides,
      clearOfSides: clearOfSides,
    ).shift.dx;
    expect(margin(402), closeTo(16, 1e-9));
    expect(margin(440), closeTo(20, 1e-9));
    expect(margin(440, insetBothSides: true), closeTo(16, 1e-9));
    expect(margin(450, clearOfSides: true), closeTo(16, 1e-9));
  });

  test('the medium detent is 0.56 of the maximum in a container taller than '
      '568 points, and 0.63 in one as tall or shorter', () {
    double medium(Size size, EdgeInsets padding) {
      final layout = SheetLayout(
        size: size,
        padding: padding,
        detents: const [GlassSheetDetent.medium],
        selected: GlassSheetDetent.medium,
      );
      return layout.resolve().heights.single - padding.bottom;
    }

    expect(
      medium(const Size(402, 874), const EdgeInsets.only(top: 62, bottom: 34)),
      closeTo(0.56 * 778, 1e-9),
    );
    expect(
      medium(const Size(320, 568), const EdgeInsets.only(top: 20)),
      closeTo(0.63 * 548, 1e-9),
    );
  });

  test('GlassSheetDetent resolves medium to 0.56 of the maximum, large to '
      'the whole maximum, and a height clamped to it', () {
    expect(GlassSheetDetent.medium.resolve(778), closeTo(435.68, 0.01));
    expect(GlassSheetDetent.large.resolve(778), 778);
    expect(const GlassSheetDetent.height(200).resolve(778), 200);
    expect(const GlassSheetDetent.height(900).resolve(778), 778);
  });

  group('before its first layout', () {
    test('an opened sheet is opening, an unopened one hidden', () {
      final motion = SheetMotion.presented();
      expect(motion.isLaidOut, isFalse);
      expect(motion.presence, PresenceStatus.hidden);
      motion.open(0);
      expect(motion.presence, PresenceStatus.opening);
    });

    test('a leave ends the presentation and the sheet never shows', () {
      final motion = SheetMotion.presented();
      motion.open(0);
      expect(motion.leave(0.1), isFalse);
      expect(motion.presence, PresenceStatus.hidden);
      motion.layout(0.2, _layout);
      motion.advance(3);
      expect(motion.offset, motion.hiddenOffset);
    });

    test('the first layout presents an opened sheet', () {
      final motion = SheetMotion.presented();
      motion.open(0);
      motion.layout(0, _layout);
      expect(motion.presence, PresenceStatus.opening);
      motion.advance(3);
      expect(motion.presence, PresenceStatus.shown);
      expect(motion.offset, closeTo(0, 1e-9));
      // Medium is the smaller of the two: the layout sorts them.
      expect(motion.index, 0);
      expect(motion.detentAt(0), 1);
      expect(motion.dockedIndex, 1);
    });
  });

  group('a keyboard', () {
    test('raises every detent by its height, up to the maximum', () {
      final motion = _shown();
      const maximum = 874.0 - 62 - 34;
      final medium = motion.heights[0];
      motion.layout(3, _layout.copyWith(keyboard: 300));
      expect(motion.heights, [medium + 300, maximum + 34]);
    });

    test('takes the sheet to its largest detent, unreported', () {
      final events = <SheetEvent>[];
      final motion = _shown(onEvent: events.add);
      motion.layout(3, _layout.copyWith(keyboard: 300));
      expect(motion.index, 1);
      motion.advance(5);
      expect(events, isEmpty);
      expect(motion.height, closeTo(motion.heights[1], 1e-9));
    });

    test("moves the sheet on the keyboard's own spring, critically damped "
        'at a response of 0.2667 s, where UIKit announces the keyboard', () {
      final motion = _shown();
      final from = motion.height;
      motion.layout(
        3,
        _layout.copyWith(keyboard: 300),
        keyboardSprings: true,
      );
      final to = motion.heights[1];
      motion.advance(3.1);
      final share = criticalStep(0.2667, 0.1);
      expect(
        motion.height,
        moreOrLessEquals(from + (to - from) * share, epsilon: 0.5),
      );
    });

    test('that comes frame by frame leaves the sheet no lower than its detent '
        'over the keyboard, on its own spring to the largest one and back', () {
      final motion = _shown();
      final medium = motion.height;
      var last = medium;
      var t = 3.0;
      for (var i = 1; i <= 15; i++, t += 1 / 60) {
        motion.layout(t, _layout.copyWith(keyboard: i * 20));
        expect(motion.height, greaterThanOrEqualTo(medium + i * 20 - 1e-6));
        expect(motion.height - last, lessThan(40), reason: 'frame $i');
        last = motion.height;
      }
      motion.advance(t + 2);
      final large = motion.heights[1];
      expect(motion.height, closeTo(large, 1e-9));
      motion.layout(t + 2, _layout);
      expect(motion.height, closeTo(large, 1e-9));
      motion.advance(t + 4);
      expect(motion.height, closeTo(medium, 1e-9));
    });

    group('the content gives room to', () {
      SheetLayout over(double keyboard, {required double fitted}) =>
          SheetLayout(
            size: _layout.size,
            padding: _layout.padding,
            detents: const [GlassSheetDetent.fitted],
            selected: GlassSheetDetent.fitted,
            fittedHeight: fitted,
            keyboard: keyboard,
          );
      SheetMotion shown() => SheetMotion.presented()
        ..open(0)
        ..layout(0, over(0, fitted: 500))
        ..advance(3);

      for (final springs in [false, true]) {
        test('leaves the sheet as tall as it was in every frame '
            '(${springs ? 'announced' : 'frame by frame'})', () {
          final motion = shown();
          final rest = motion.height;
          var live = 0.0;
          for (var i = 0; i <= 30; i++) {
            final t = 3 + i / 60;
            final now = springs
                ? 300 * criticalStep(0.2667, i / 60)
                : math.min<double>(300, i * 15);
            final keyboard = springs ? 300.0 : now;
            motion
              ..layout(
                t,
                over(keyboard, fitted: 500 - live),
                keyboardSprings: springs,
              )
              ..layout(
                t,
                over(keyboard, fitted: 500 - now),
                keyboardSprings: springs,
                fittedOver: now,
              );
            live = now;
            expect(motion.height, closeTo(rest, 0.5), reason: 'frame $i');
          }
        });
      }

      test('takes the sheet no further than the content went, nor against '
          'it', () {
        final motion = shown();
        final rest = motion.height;
        motion
          ..layout(3, over(100, fitted: 500))
          ..layout(3, over(100, fitted: 460), fittedOver: 100);
        expect(motion.height, closeTo(rest + 60, 1e-9));
        motion.layout(3, over(100, fitted: 480), fittedOver: 0);
        expect(motion.height, closeTo(rest + 60, 1e-9));
      });
    });

    test('raises a sheet that turns out of the full screen under it', () {
      final motion = _shown();
      final turned = SheetLayout(
        size: const Size(874, 402),
        padding: const EdgeInsets.only(bottom: 21),
        detents: _layout.detents,
        selected: _layout.selected,
        stance: const FullScreenSheetStance(),
        keyboard: 300,
      );
      motion
        ..layout(3, turned)
        ..layout(5, _layout.copyWith(keyboard: 300));
      expect(motion.index, 1);
    });

    test('hiding returns the sheet to the selected detent, unreported', () {
      final events = <SheetEvent>[];
      final motion = _shown(onEvent: events.add);
      motion.layout(3, _layout.copyWith(keyboard: 300));
      motion.advance(5);
      motion.layout(5, _layout);
      expect(motion.index, 0);
      motion.advance(7);
      expect(events, isEmpty);
      expect(motion.height, closeTo(motion.heights[0], 1e-9));
    });

    test('tall enough to raise a detent to the maximum, docks the sheet as '
        'the large detent does, whatever order the app lists them in', () {
      final motion = _shown();
      final dimming = motion.dimming;
      motion.layout(3, _layout.copyWith(keyboard: 700));
      motion.advance(6);
      expect(motion.heights[0], motion.heights[1]);
      expect(motion.dock, 1);
      expect(motion.fill, 1);
      expect(motion.dimming, dimming);
    });

    test('a layout that changes only the selected detent does nothing', () {
      final motion = _shown();
      motion.layout(3, _layout.copyWith(selected: GlassSheetDetent.large));
      expect(motion.index, 0);
      expect(motion.isSettled, isTrue);
    });
  });

  test('a form sheet leaves on a release at 1000 pt/s down or 450 points '
      'down, each on its own: the iPad Pro 11 releases (iOS 27.2 simulator, '
      'a 580 x 660 card)', () {
    const dismissed = [
      (200.5, 1032.0),
      (240.0, 1116.0),
      (255.0, 1302.0),
      (292.0, 1104.0),
      (328.0, 1674.0),
      (450.0, 1230.0),
      (346.0, 1944.0),
      (560.0, 953.0),
      (570.0, 901.0),
      (477.5, 318.0),
      (580.0, 372.0),
    ];
    const stayed = [
      (189.5, 978.0),
      (212.0, 984.0),
      (216.0, 967.0),
      (220.0, 980.0),
      (200.0, 932.0),
      (180.0, 846.0),
      (150.0, 931.0),
      (140.0, 660.0),
      (109.0, 558.0),
      (53.0, 474.0),
      (429.5, 288.0),
      (382.0, 240.0),
      (315.0, 210.0),
      (286.5, 186.0),
      (184.5, 132.0),
    ];
    for (final (travel, velocity) in dismissed) {
      expect(
        SheetLayout.formReleaseDismisses(travel: travel, velocity: velocity),
        isTrue,
        reason: '$travel points at $velocity pt/s dismissed',
      );
    }
    for (final (travel, velocity) in stayed) {
      expect(
        SheetLayout.formReleaseDismisses(travel: travel, velocity: velocity),
        isFalse,
        reason: '$travel points at $velocity pt/s returned',
      );
    }
  });

  group('clear of the window', () {
    const safe = EdgeInsets.only(top: 32, bottom: 20);

    test('a page sheet stands clear where the window has room for it, at '
        'the frames of the iPad windows (iOS 27.2 simulator, detents medium '
        'and large)', () {
      const frames = [
        (Size(1210, 834), Rect.fromLTWH(137, 76, 936, 738)),
        (Size(1180, 820), Rect.fromLTWH(122, 76, 936, 724)),
        (Size(1024, 1366), Rect.fromLTWH(44, 32, 936, 1314)),
        (Size(1366, 1024), Rect.fromLTWH(219, 76, 928, 928)),
        (Size(1032, 1376), Rect.fromLTWH(48, 32, 936, 1324)),
        (Size(1134, 1032), Rect.fromLTWH(103, 76, 928, 936)),
      ];
      for (final (window, frame) in frames) {
        expect(
          SheetLayout.detachedFrame(window, safe),
          rectMoreOrLessEquals(frame, epsilon: 1e-9),
          reason: '$window',
        );
      }
      expect(SheetLayout.detachedFrame(const Size(834, 1210), safe), isNull);
      expect(SheetLayout.detachedFrame(const Size(820, 1180), safe), isNull);
    });

    test('the side safe areas narrow the room and center the sheet in what '
        'is left; with both sides safe, the margins are 16', () {
      expect(
        SheetLayout.detachedFrame(
          const Size(1032, 1376),
          safe.copyWith(left: 50),
        ),
        isNull,
      );
      expect(
        SheetLayout.detachedFrame(
          const Size(1032, 1376),
          safe.copyWith(left: 20, right: 20),
        ),
        rectMoreOrLessEquals(
          const Rect.fromLTWH(52, 32, 928, 1324),
          epsilon: 1e-9,
        ),
      );
      expect(
        SheetLayout.detachedFrame(
          const Size(1210, 834),
          safe.copyWith(left: 40),
        ),
        rectMoreOrLessEquals(
          const Rect.fromLTWH(157, 76, 936, 738),
          epsilon: 1e-9,
        ),
      );
    });

    // The Pro 11 in landscape: the sheet's column of the window, from its
    // top to its bottom.
    const layout = SheetLayout(
      size: Size(936, 834),
      padding: EdgeInsets.only(top: 76, bottom: 20),
      detents: [GlassSheetDetent.medium, GlassSheetDetent.large],
      selected: GlassSheetDetent.medium,
      stance: FloatingSheetStance(Rect.fromLTWH(0, 76, 936, 738)),
    );

    SheetMotion shown(SheetLayout layout) {
      final motion = SheetMotion.presented();
      motion.open(0);
      motion.layout(0, layout);
      motion.advance(3);
      return motion;
    }

    test('rests at its own height on the bottom safe area, never docks and '
        'keeps glass and corners of 32 at every detent', () {
      final motion = shown(layout);
      expect(motion.heights[0], moreOrLessEquals(0.56 * 738, epsilon: 1e-9));
      expect(motion.heights[1], 738);
      expect(motion.dockedIndex, isNull);
      expect(
        motion.visibleRect(834),
        rectMoreOrLessEquals(
          const Rect.fromLTRB(0, 814 - 0.56 * 738, 936, 814),
          epsilon: 1e-6,
        ),
      );
      expect(motion.borderRadius.bottomLeft.x, 32);
      expect(motion.borderRadius.topLeft.x, 32);
      motion.animateTo(3, 1);
      motion.advance(6);
      expect(
        motion.visibleRect(834),
        rectMoreOrLessEquals(
          const Rect.fromLTRB(0, 76, 936, 814),
          epsilon: 1e-6,
        ),
      );
      expect(motion.fill, 0);
      expect(motion.dock, 0);
      expect(motion.borderRadius.bottomLeft.x, 32);
    });

    test('hides below the window, past the safe area it stands on', () {
      final motion = shown(layout);
      motion.dismiss(3);
      motion.advance(6);
      expect(motion.isDismissed, isTrue);
      expect(motion.visibleRect(834).top, moreOrLessEquals(834, epsilon: 0.5));
    });

    test('a window turned wide lets a docked sheet go clear of its edges: '
        'it leaves the fill for glass and stops docking', () {
      final motion = shown(
        const SheetLayout(
          size: Size(834, 1210),
          padding: EdgeInsets.only(top: 32, bottom: 20),
          detents: [GlassSheetDetent.medium, GlassSheetDetent.large],
          selected: GlassSheetDetent.large,
        ),
      );
      expect(motion.dockedIndex, 1);
      expect(motion.fill, 1);
      motion.layout(3, layout.copyWith(selected: GlassSheetDetent.large));
      motion.advance(6);
      expect(motion.dockedIndex, isNull);
      expect(motion.fill, 0);
      expect(
        motion.visibleRect(834),
        rectMoreOrLessEquals(
          const Rect.fromLTRB(0, 76, 936, 814),
          epsilon: 1e-6,
        ),
      );
    });
  });

  test("the top corners are 38 on the window's bottom edge, where a capsule's "
      'are half its height, 32 clear of it, the radius the app prefers where '
      "it gives one and the display's in full screen", () {
    const peek = GlassSheetDetent.height(80);
    const detents = [peek, GlassSheetDetent.medium, GlassSheetDetent.large];
    const card = Rect.fromLTWH(0, 76, 936, 738);
    SheetLayout layoutOf(SheetStance stance) => SheetLayout(
      size: const Size(936, 834),
      padding: const EdgeInsets.only(top: 76, bottom: 20),
      detents: detents,
      selected: GlassSheetDetent.medium,
      stance: stance,
    );
    for (final (stance, own, atPeek) in [
      (const EdgeAttachedSheetStance(), 38.0, 40.0),
      (const FloatingSheetStance(card), 32.0, 32.0),
    ]) {
      final motion = SheetMotion.presented(displayRadius: 62)
        ..open(0)
        ..layout(0, layoutOf(stance))
        ..advance(3);
      expect(motion.borderRadius.topLeft.x, own, reason: '$stance');
      motion.preferredRadius = 24;
      expect(motion.borderRadius.topLeft.x, 24, reason: '$stance');
      motion.preferredRadius = null;
      expect(motion.borderRadius.topLeft.x, own, reason: '$stance');
      motion
        ..animateTo(3, 0)
        ..advance(6);
      expect(
        motion.borderRadius.topLeft.x,
        moreOrLessEquals(atPeek),
        reason: '$stance',
      );
      motion
        ..layout(6, layoutOf(const FullScreenSheetStance()))
        ..advance(9);
      expect(motion.borderRadius.topLeft.x, 62, reason: '$stance');
    }
  });

  test('a floating sheet keeps its top below the safe area in a window of any '
      'proportions', () {
    for (final size in const [Size(402, 874), Size(700, 391), Size(980, 391)]) {
      for (final padding in const [
        EdgeInsets.zero,
        EdgeInsets.only(top: 24, bottom: 20),
      ]) {
        for (final keyboard in const [0.0, 291.0]) {
          for (final detent in const [
            GlassSheetDetent.fitted,
            GlassSheetDetent.height(900),
            GlassSheetDetent.fraction(1),
          ]) {
            final motion = SheetMotion.presented()
              ..open(0)
              ..layout(
                0,
                SheetLayout(
                  size: size,
                  padding: padding,
                  keyboard: keyboard,
                  detents: [detent],
                  selected: detent,
                  fittedHeight: 200,
                ),
              )
              ..advance(10);
            expect(
              motion.visibleRect(size.height).top,
              greaterThanOrEqualTo(padding.top - 1e-6),
              reason: '$detent in $size, $padding, keyboard $keyboard',
            );
          }
        }
      }
    }
  });

  group("on iPhone Duo, short of the window's sides", () {
    const detents = [
      GlassSheetDetent.height(70),
      GlassSheetDetent.medium,
      GlassSheetDetent.large,
    ];
    SheetMotion shown(Size window, int detent, {bool scalesOnTouch = true}) {
      final frame = SheetLayout.insetFrame(
        window,
        const EdgeInsets.only(bottom: 34),
      );
      final motion = SheetMotion.presented(
        scalesOnTouch: scalesOnTouch,
        clock: ManualMotionClock(),
      );
      motion.open(0);
      motion.layout(
        0,
        SheetLayout(
          size: Size(frame.width, window.height),
          padding: EdgeInsets.only(top: frame.top, bottom: 34),
          detents: detents,
          selected: detents[detent],
          stance: InsetSheetStance(frame),
        ),
      );
      motion.advance(3);
      return motion;
    }

    test('floats as wide as it docks, and scales only for a capsule its '
        'frame does not hold clear of the sides', () {
      for (final (window, scales) in [
        (const Size(466, 678), const <double>[410 / 450, 1, 1]),
        (const Size(951, 669), const <double>[1, 1, 1]),
      ]) {
        for (var i = 0; i < detents.length; i++) {
          final motion = shown(window, i);
          final rect = motion.visibleRect(window.height);
          final reason = '$window at ${detents[i]}';
          expect(motion.scale, moreOrLessEquals(scales[i]), reason: reason);
          expect(
            window.height - rect.bottom,
            moreOrLessEquals(const <double>[28, 8, 0][i]),
            reason: reason,
          );
        }
      }
    });

    test('docks as the bottom gap closes, its bottom corners turning square '
        'in step', () {
      const window = Size(951, 669);
      final motion = shown(window, 1);
      final from = motion.height;
      motion.animateTo(3, 2);
      var steps = 0;
      for (var t = 3.0; t < 4; t += 1 / 60) {
        motion.advance(t);
        final way = (motion.height - from) / (661 - from);
        if (way >= 0.999) break;
        steps++;
        final rect = motion.visibleRect(window.height);
        expect(rect.width, 653);
        expect(669 - rect.bottom, moreOrLessEquals(8 * (1 - way)));
        expect(
          motion.borderRadius.bottomLeft.x,
          moreOrLessEquals(40 * (1 - way)),
        );
      }
      expect(steps, greaterThan(10));
    });

    test('its bottom corners turn square in step with the bottom gap under a '
        'finger', () {
      for (final window in const [Size(466, 678), Size(951, 669)]) {
        final motion = shown(window, 1, scalesOnTouch: false);
        final top = motion.visibleRect(window.height).top;
        motion
          ..press(3)
          ..dragStart(3, top);
        var t = 3.0;
        var between = 0;
        for (var y = top; y > 0; y -= 4) {
          motion.dragUpdate(t += 1 / 60, y);
          final gap = window.height - motion.visibleRect(window.height).bottom;
          if (gap > 0 && gap < 8) between++;
          expect(
            motion.borderRadius.bottomLeft.x,
            moreOrLessEquals(40 * gap / 8),
            reason: '$window, $gap above the edge',
          );
        }
        expect(between, greaterThan(2));
        expect(motion.borderRadius.bottomLeft.x, 0);
      }
    });
  });
}
