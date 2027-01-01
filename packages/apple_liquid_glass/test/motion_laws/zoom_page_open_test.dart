import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/motion_laws/zoom_page_motion.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const source = SourceGeometry(
    rect: Rect.fromLTWH(20, 100, 120, 120),
  );
  // [source] on a page that stands back by [recede].
  SourceGeometry receded(double recede) {
    final scale = ZoomPageTuning.recedeScale(402, recede);
    const middle = Offset(201, 437);
    return SourceGeometry(
      rect: Rect.fromCenter(
        center: middle + (source.rect.center - middle) * scale,
        width: source.rect.width * scale,
        height: source.rect.height * scale,
      ),
      laidOutSize: source.rect.size,
    );
  }

  ZoomPageMotion opened({required bool reduceMotion}) =>
      ZoomPageMotion(
          page: Offset.zero & const Size(402, 874),
          clock: ManualMotionClock(),
        )
        ..traits = MotionTraits(reduceMotion: reduceMotion)
        ..sourceMoved(0, source)
        ..open(0);

  test('until its zoom starts the page is the look of its source, and nothing '
      'under Reduce Motion, where the source shows itself', () {
    expect(opened(reduceMotion: false).lookOpacity, 1);
    expect(opened(reduceMotion: true).lookOpacity, 0);
    expect(opened(reduceMotion: true).hidesSource, isFalse);
  });

  test(
    'it zooms out of a source that scrolls from where that is, as out of one '
    'that stands there',
    () {
      Rect zoomed({required double by}) {
        final motion = opened(reduceMotion: false);
        motion
          ..sourceMoved(
            0.016,
            SourceGeometry(rect: source.rect.shift(Offset(0, by))),
          )
          // The time of the push, which its first frame comes after.
          ..start(0.002)
          ..advance(0.032);
        return motion.rect;
      }

      final stood = zoomed(by: 0);
      final scrolled = zoomed(by: 1);
      expect(stood.width, greaterThan(source.rect.width + 10));
      expect(scrolled.top - stood.top, inInclusiveRange(0, 1));
    },
  );

  test('a zoom is as faint as its source is there, and whole on the page', () {
    SourceGeometry faint(double opacity) =>
        SourceGeometry(rect: source.rect, opacity: opacity);
    final motion = opened(reduceMotion: false);
    expect(motion.opacity, 1);
    motion.sourceMoved(0, faint(0.4));
    expect(motion.opacity, 0.4);
    motion
      ..start(0)
      ..advance(0.1);
    expect(motion.opacity, closeTo(0.4 + 0.6 * motion.reach, 1e-9));
    motion.advance(2);
    expect(motion.opacity, closeTo(1, 1e-9));
    motion.leave(2);
    expect(motion.opacity, closeTo(1, 1e-9));
    motion
      ..advance(2.1)
      ..sourceMoved(2.1, faint(0));
    expect(motion.opacity, motion.reach);
    motion.advance(5);
    expect(motion.opacity, 0);

    final inPlace = opened(reduceMotion: true)
      ..start(0)
      ..sourceMoved(0, faint(0))
      ..advance(0.1);
    expect(inPlace.opacity, 1);
  });

  test('a page and a sheet that zoom back tell at once that their source has '
      'moved, which takes them along', () {
    final moved = SourceGeometry(
      rect: source.rect.shift(const Offset(0, 300)),
    );
    final page = opened(reduceMotion: false)
      ..start(0)
      ..advance(2)
      ..leave(2)
      ..advance(2.05)
      ..advance(2.1);
    final sheet = SheetMotion.presented(clock: ManualMotionClock())
      ..sourceMoved(0, source)
      ..layout(
        0,
        const SheetLayout(
          size: Size(402, 874),
          detents: [GlassSheetDetent.medium],
          selected: GlassSheetDetent.medium,
        ),
      )
      ..open(0)
      ..advance(2)
      ..leave(2)
      ..advance(2.05)
      ..advance(2.1);
    for (final (drawn, move) in [
      (page.select((m) => m.rect), page.sourceMoved),
      (sheet.select((m) => m.zoom!.rect), sheet.sourceMoved),
    ]) {
      drawn.addListener(() {});
      final before = drawn.value;
      move(2.1, moved);
      expect(
        drawn.value,
        rectMoreOrLessEquals(before.shift(const Offset(0, 300)), epsilon: 1e-6),
      );
    }
  });

  SheetMotion presented() => SheetMotion.presented(clock: ManualMotionClock())
    ..sourceMoved(0, source)
    ..layout(
      0,
      const SheetLayout(
        size: Size(402, 874),
        detents: [GlassSheetDetent.medium],
        selected: GlassSheetDetent.medium,
      ),
    )
    ..open(0);

  test('a page that a finger lets go where it took it shows nothing beneath '
      'the look', () {
    final motion = opened(reduceMotion: false)
      ..pullStarted(0, AxisDirection.up)
      ..open(0)
      ..pullMoved(0, 0)
      ..leave(0.1);
    for (var t = 0.1; t < 0.5; t += 0.016) {
      motion.advance(t);
      expect((motion.fade, motion.lookOpacity), (0, 1), reason: '$t');
    }
  });

  test('a page goes back whole beneath the look that comes over it, and is '
      'gone once it has landed', () {
    final motion = opened(reduceMotion: false)
      ..start(0)
      ..advance(2);
    expect(motion.isLookOnTop, isFalse);
    motion.leave(2);
    expect((motion.fade, motion.lookOpacity), (1, 0));
    var landing = 0;
    for (var t = 2.0; t < 3; t += 0.008) {
      motion.advance(t);
      expect(motion.isLookOnTop, isTrue);
      if (motion.reach >= ZoomPageTuning.landingReach) {
        expect(motion.fade, 1, reason: '$t');
      } else if (motion.fade > 0) {
        landing++;
      }
    }
    expect(landing, greaterThan(5), reason: 'it does not go in a frame');
    expect(motion.fade, closeTo(0, 1e-3));
    expect(motion.lookOpacity, closeTo(1, 1e-3));
  });

  test('a page that goes back before it has covered the look fades out over '
      'that as it came', () {
    final motion = opened(reduceMotion: false)
      ..start(0)
      ..advance(0.06);
    final fade = motion.fade;
    expect(fade, inExclusiveRange(0.2, 0.8));
    motion.leave(0.06);
    expect(motion.isLookOnTop, isFalse);
    expect((motion.fade, motion.lookOpacity), (fade, 1));
    motion.advance(1);
    expect(motion.fade, closeTo(0, 1e-3));
    expect(motion.lookOpacity, closeTo(1, 1e-3));
  });

  // Measured on iOS, by how far the page is from its source.
  test('the page shows over the look by its way, as it comes and as it '
      'goes', () {
    final motion = opened(reduceMotion: false)..start(0);
    double way() => (motion.rect.width - 120) / (402 - 120);
    var t = 0.0;
    for (final (at, shown) in const [
      (0.23, 0.35),
      (0.34, 0.54),
      (0.46, 0.75),
      (0.55, 0.90),
      (0.64, 1.0),
    ]) {
      while (way() < at) {
        motion.advance(t += 1 / 1200);
      }
      expect(motion.fade, closeTo(shown, 0.06), reason: 'in, $at');
    }
    motion
      ..advance(t = 2)
      ..leave(2);
    for (final (at, shown) in const [
      (0.89, 0.84),
      (0.78, 0.66),
      (0.66, 0.48),
      (0.54, 0.26),
      (0.44, 0.09),
      (0.27, 0.0),
    ]) {
      while (way() > at) {
        motion.advance(t += 1 / 1200);
      }
      expect(1 - motion.lookOpacity, closeTo(shown, 0.06), reason: 'back, $at');
    }
  });

  // Measured on iOS, by how far the page still is from its source.
  for (final (what, target, shown) in <(String, Rect?, List<(double, double)>)>[
    (
      'a page',
      null,
      [(0.54, 0.94), (0.44, 0.83), (0.27, 0.60), (0.21, 0.48), (0.12, 0.30)],
    ),
    (
      'a page with a photo that its source shows too',
      const Rect.fromLTWH(51, 100, 300, 120),
      [(0.61, 0.98), (0.50, 0.90), (0.40, 0.79), (0.24, 0.54), (0.11, 0.26)],
    ),
  ]) {
    test('beside the look that comes over it $what goes back in its own '
        'time', () {
      final motion = opened(reduceMotion: false)
        ..target = target == null ? null : (() => (of: 'photo', rect: target))
        ..start(0)
        ..advance(2)
        ..leave(2);
      var t = 2.0;
      for (final (way, shown) in shown) {
        while (motion.reach > way) {
          motion.advance(t += 1 / 1200);
        }
        expect(motion.fade, closeTo(shown, 0.03), reason: '$way');
      }
    });
  }

  // Measured on iOS, every 60th of a second.
  for (final target in [null, const Rect.fromLTWH(51, 100, 300, 120)]) {
    test('a page that sets off back with nothing at its source goes to the '
        'middle of the screen and fades out as it gets there, '
        '${target == null ? 'alone' : 'whatever it shows'}', () {
      final motion = opened(reduceMotion: false)
        ..target = target == null ? null : (() => (of: 'photo', rect: target))
        ..start(0)
        ..advance(1.5)
        ..sourceMoved(1.5, null)
        ..advance(2)
        ..leave(2);
      var t = 2.0;
      while (motion.rect.width > 393) {
        motion.advance(t += 1 / 12000);
      }
      for (final (size, shown) in const [
        (Size(393, 851), 0.98),
        (Size(362, 781), 0.91),
        (Size(322, 688), 0.81),
        (Size(279, 589), 0.70),
        (Size(238, 494), 0.58),
        (Size(201, 407), 0.48),
        (Size(168, 332), null),
        (Size(141, 269), 0.30),
        (Size(119, 217), null),
        (Size(100, 175), 0.17),
        (Size(86, 142), null),
        (Size(75, 116), 0.10),
        (Size(66, 96), null),
        (Size(60, 81), 0.04),
      ]) {
        motion.advance(t);
        expect(motion.rect.width, closeTo(size.width, 2), reason: '$size');
        expect(motion.rect.height, closeTo(size.height, 4), reason: '$size');
        expect(
          motion.rect.center,
          offsetMoreOrLessEquals(const Offset(201, 437), epsilon: 0.01),
        );
        expect(motion.contentPlacement.shift, Offset.zero);
        if (shown != null) {
          expect(motion.fade, closeTo(shown, 0.05), reason: '$size');
        }
        t += 1 / 60;
      }
      motion.advance(4);
      expect(motion.fade, closeTo(0, 1e-3));
      expect(motion.rect.width, closeTo(44, 1e-3));
      expect(motion.rect.height, closeTo(44, 1e-3));
      expect(motion.radius, closeTo(22, 1e-3));
    });
  }

  test('a page that sets off back with nothing at its source fades out alone, '
      'and takes the look in where the source comes back', () {
    ZoomPageMotion left() => opened(reduceMotion: false)
      ..start(0)
      ..advance(1.5)
      ..sourceMoved(1.5, null)
      ..advance(2)
      ..leave(2);

    final alone = left();
    var faded = 0;
    for (var t = 2 + 1 / 120; t < 3; t += 1 / 120) {
      alone.advance(t);
      expect(alone.lookOpacity, 0, reason: '$t');
      if (alone.fade > 0.05 && alone.fade < 0.95) faded++;
    }
    expect(alone.fade, closeTo(0, 1e-3));
    expect(faded, greaterThan(5));

    for (final back in [2.02, 2.1, 2.2]) {
      final met = left()
        ..advance(back)
        ..sourceMoved(back, source);
      expect(met.lookOpacity, 0, reason: '$back');
      var last = 0.0;
      for (var t = back + 1 / 120; t < 3.5; t += 1 / 120) {
        met.advance(t);
        expect(met.lookOpacity, lessThan(last + 0.2), reason: '$back, $t');
        last = met.lookOpacity;
      }
      expect(last, closeTo(1, 1e-3), reason: '$back');
    }
  });

  test('a page rests at once as another comes in its place, also one whose '
      'source changed its size or went meanwhile', () {
    for (final change in [
      null,
      SourceGeometry(
        rect: source.rect,
        laidOutSize: source.rect.size * 1.5,
      ),
      SourceGeometry(rect: source.rect.inflate(20)),
    ]) {
      for (final back in [2.02, 2.05, 2.15]) {
        final page = opened(reduceMotion: false)
          ..start(0)
          ..advance(2)
          ..leave(2)
          ..advance(back)
          ..sourceMoved(back, change)
          ..advance(back + 0.02);
        if (change == null) page.sourceMoved(back + 0.02, source);
        expect(page.isSettled, isFalse);
        ZoomPageMotion(
            page: Offset.zero & const Size(402, 874),
            clock: page.clock,
          )
          ..landing = page
          ..sourceMoved(back + 0.02, change ?? source)
          ..open(back + 0.02);
        expect(page.isSettled, isTrue, reason: '$change, $back');
        page.sourceMoved(
          back + 0.04,
          SourceGeometry(rect: source.rect.shift(const Offset(8, 30))),
        );
        expect(page.isSettled, isTrue, reason: 'moved, $change, $back');
      }
    }
  });

  test('a page whose source goes on its way back lands where that was, whole, '
      'and is gone', () {
    List<(Rect, double, double, double)> run({required bool goes}) {
      final motion = opened(reduceMotion: false)
        ..start(0)
        ..advance(2)
        ..leave(2);
      final frames = <(Rect, double, double, double)>[];
      for (var t = 2 + 1 / 120; t < 3.5; t += 1 / 120) {
        motion
          ..advance(t)
          // The page below still stands back.
          ..sourceMoved(t, goes && t > 2.1 ? null : receded(motion.recede));
        frames.add((
          motion.rect,
          motion.fade,
          motion.lookOpacity,
          motion.opacity,
        ));
      }
      expect(motion.presence, PresenceStatus.hidden);
      return frames;
    }

    final stays = run(goes: false);
    final goes = run(goes: true);
    for (final (frame, (rect, fade, look, opacity)) in goes.indexed) {
      final (stood, faded, looked, shown) = stays[frame];
      expect(rect.center, offsetMoreOrLessEquals(stood.center, epsilon: 15));
      expect(fade, closeTo(faded, 1e-6));
      expect(look, closeTo(looked, 1e-6));
      expect(opacity, shown);
    }
    expect(goes.last.$1, rectMoreOrLessEquals(source.rect, epsilon: 0.1));
    expect(goes.last.$3, closeTo(1, 1e-3));
    expect(goes.last.$4, 1);
  });

  // What is left of a page that goes back into its source at 2.1.
  final leaving = <(String, ZoomPageMotion Function())>[
    (
      'zooms back',
      () => opened(reduceMotion: false)
        ..start(0)
        ..advance(2)
        ..leave(2)
        ..advance(2.1),
    ),
    (
      'zooms back into a source that has moved and grown',
      () => opened(reduceMotion: false)
        ..start(0)
        ..advance(2)
        ..leave(2)
        ..advance(2.05)
        ..sourceMoved(
          2.05,
          const SourceGeometry(rect: Rect.fromLTWH(120, 500, 240, 200)),
        )
        ..advance(2.1),
    ),
    (
      'fades out with nothing at its source',
      () => opened(reduceMotion: false)
        ..start(0)
        ..advance(1.5)
        ..sourceMoved(1.5, null)
        ..advance(2)
        ..leave(2)
        ..advance(2.1),
    ),
    (
      'goes back from where a finger pulled it out to',
      () => opened(reduceMotion: false)
        ..pullStarted(0, AxisDirection.up)
        ..open(0)
        ..pullMoved(0, 0)
        ..pullMoved(0.01, 140)
        ..advance(2)
        ..leave(2)
        ..advance(2.1),
    ),
  ];

  for (final (how, leaves) in leaving) {
    test('a page opened again as the last one $how comes out of the source as '
        'any other, that one gone, and what lies below goes on', () {
      final below = <double>[];
      List<(Rect, double, double, double, bool)> run(ZoomPageMotion motion) {
        final frames = <(Rect, double, double, double, bool)>[];
        below.clear();
        void take() {
          frames.add((
            motion.rect,
            motion.fade,
            motion.lookOpacity,
            motion.reach,
            motion.isLookOnTop,
          ));
          below.add(motion.recede);
        }

        motion
          ..sourceMoved(2.1, source)
          ..open(2.1);
        take();
        motion.start(2.1);
        for (var t = 2.1 + 1 / 120; t < 4; t += 1 / 120) {
          motion.advance(t);
          take();
        }
        return frames;
      }

      final page = leaves();
      ZoomPageMotion next() => ZoomPageMotion(
        page: Offset.zero & const Size(402, 874),
        clock: page.clock,
      );
      final alone = run(next());

      final (recede, dimming) = (page.recede, page.dimming);
      final again = next()..landing = page;
      expect(run(again), alone);
      expect(
        (page.fade, page.lookOpacity, page.dimming, page.isSettled),
        (0, 0, 0, true),
      );
      expect(below.first, closeTo(recede, 1e-6));
      expect(recede, dimming);
      for (var i = 1; i < below.length; i++) {
        expect(below[i], closeTo(below[i - 1], 0.12), reason: '$i');
      }
      expect(below.last, closeTo(1, 1e-3));
    });
  }

  test('a sheet that leaves on its way out of its source goes back into it '
      'though Reduce Motion was turned on meanwhile', () {
    final sheet = presented()..advance(0.2);
    final height = sheet.zoom!.rect.height;
    sheet
      ..traits = const MotionTraits(reduceMotion: true)
      ..leave(0.2);
    expect(sheet.hidesSource, isTrue);
    sheet.advance(0.4);
    expect(sheet.zoom!.rect.height, lessThan(height));
    sheet.advance(1.5);
    expect(sheet.isDismissed, isTrue);
    expect(
      (sheet.zoom!.rect.center - source.rect.center).distance,
      lessThan(1),
    );
  });

  test('a sheet at rest fades where it stands under Reduce Motion, whatever it '
      'came by', () {
    final sheet = presented()..advance(2);
    final rest = sheet.visibleRect(874);
    sheet
      ..traits = const MotionTraits(reduceMotion: true)
      ..leave(2);
    expect(sheet.sourceShown, 1);
    sheet.advance(2.1);
    expect(sheet.zoom!.rect, rectMoreOrLessEquals(rest, epsilon: 0.01));
    expect(sheet.zoom!.opacity, inExclusiveRange(0, 1));
    expect(sheet.zoom!.look, 0);
    sheet.advance(4);
    expect(sheet.isDismissed, isTrue);
  });

  test(
    'a page at rest leaves as Reduce Motion is now, whatever it came by',
    () {
      const screen = Rect.fromLTWH(0, 0, 402, 874);
      final zoomed = opened(reduceMotion: false)
        ..start(0)
        ..advance(2)
        ..traits = const MotionTraits(reduceMotion: true)
        ..leave(2);
      expect(zoomed.hidesSource, isFalse);
      zoomed.advance(2.1);
      expect(
        zoomed.rect,
        rectMoreOrLessEquals(screen, epsilon: 0.01),
        reason: 'it fades in place',
      );
      expect(zoomed.lookOpacity, 0);
      expect(zoomed.fade, inExclusiveRange(0, 1));
      expect(
        (zoomed.recede, zoomed.dimming),
        (0, 0),
        reason: 'the page below shows through as it stands',
      );

      final faded = opened(reduceMotion: true)
        ..start(0)
        ..advance(2)
        ..traits = const MotionTraits()
        ..leave(2);
      expect(faded.hidesSource, isTrue);
      expect(faded.rect, screen);
      expect(
        (faded.recede, faded.dimming),
        (1, 1),
        reason: 'the page below stands as it does under any page that zooms',
      );
      faded.advance(2.1);
      expect(faded.rect.width, lessThan(380));
      expect(faded.recede, inExclusiveRange(0, 1));
      faded.advance(4);
      expect(
        (faded.rect.center - source.rect.center).distance,
        lessThan(1),
        reason: 'back in its source',
      );
    },
  );

  test('a page on its way goes back as it came, though Reduce Motion was '
      'switched meanwhile', () {
    final zooming = opened(reduceMotion: false)
      ..start(0)
      ..advance(0.15);
    final width = zooming.rect.width;
    zooming
      ..traits = const MotionTraits(reduceMotion: true)
      ..leave(0.15);
    expect(zooming.hidesSource, isTrue);
    zooming.advance(0.4);
    expect(zooming.rect.width, lessThan(width));

    final fading = opened(reduceMotion: true)
      ..start(0)
      ..advance(0.1);
    final fade = fading.fade;
    fading
      ..traits = const MotionTraits()
      ..leave(0.1);
    expect(fading.hidesSource, isFalse);
    fading.advance(0.3);
    expect(fading.rect, const Rect.fromLTWH(0, 0, 402, 874));
    expect(fading.fade, lessThan(fade));
    expect(fading.recede, 0);
  });

  for (final before in [false, true]) {
    for (final now in [false, true]) {
      test('a finger that takes a page opened with Reduce Motion '
          '${before ? 'on' : 'off'} zooms it over a dimmed page below, which '
          '${now ? 'stands still as it is on' : 'recedes as it is off'}', () {
        final page = opened(reduceMotion: before)
          ..start(0)
          ..advance(2)
          ..traits = MotionTraits(reduceMotion: now)
          ..dragStart(2, const Offset(200, 300));
        final recede = now ? 0 : 1;
        expect(page.hidesSource, isTrue);
        expect(page.recede, closeTo(recede, 1e-6));
        expect(page.dimming, closeTo(1, 1e-6));
        page
          ..dragUpdate(2.01, const Offset(200, 320))
          ..dragUpdate(2.02, const Offset(200, 400))
          ..advance(2.2);
        expect(page.rect.width, lessThan(395));
        expect(page.recede, closeTo(recede, 1e-6));
        expect(page.dimming, closeTo(1, 1e-6));
        page
          ..stay(2.2)
          ..advance(4)
          ..dragStart(4, const Offset(200, 300))
          ..dragUpdate(4.01, const Offset(200, 320))
          ..dragUpdate(4.02, const Offset(200, 500))
          ..advance(4.2)
          ..leave(4.2);
        expect(page.hidesSource, isTrue);
        for (var t = 4.2; !page.isSettled; t += 1 / 120) {
          page.advance(t);
          expect(page.recede, now ? 0 : page.dimming, reason: '$t');
        }
        expect(page.dimming, closeTo(0, 1e-3));
      });
    }
  }

  test('a page that a finger pulls open under Reduce Motion dims the page '
      'below, which stands still', () {
    final page = opened(reduceMotion: true)
      ..pullStarted(0, AxisDirection.up)
      ..open(0);
    final dimmed = <double>[];
    for (var i = 1; i <= 30; i++) {
      page
        ..pullMoved(i / 120, 10.0 * i)
        ..advance(i / 120);
      expect(page.recede, 0, reason: '$i');
      dimmed.add(page.dimming);
    }
    expect(dimmed.last, greaterThan(0.1));
  });

  test('a page opened again as the last one goes back under Reduce Motion, '
      'which is off by then, leaves the page below as it stands', () {
    final last = opened(reduceMotion: true)
      ..start(0)
      ..advance(2)
      ..dragStart(2, const Offset(200, 300))
      ..dragUpdate(2.01, const Offset(200, 320))
      ..dragUpdate(2.02, const Offset(200, 500))
      ..advance(2.2)
      ..leave(2.2)
      ..advance(2.25);
    expect(last.recede, 0);
    expect(last.dimming, inExclusiveRange(0, 1));
    final next =
        ZoomPageMotion(
            page: Offset.zero & const Size(402, 874),
            clock: last.clock,
          )
          ..landing = last
          ..sourceMoved(2.25, source)
          ..open(2.25)
          ..start(2.25);
    for (var t = 2.25; !next.isSettled; t += 1 / 120) {
      next.advance(t);
      expect(next.recede, 0, reason: '$t');
    }
    expect(next.dimming, closeTo(1, 1e-3));
  });

  test('a finger that takes a page still fading in leaves its source shown, '
      'though the page goes back into it', () {
    final page = opened(reduceMotion: true)
      ..start(0)
      ..advance(0.1);
    expect(page.fade, inExclusiveRange(0, 1));
    page
      ..dragStart(0.1, const Offset(200, 300))
      ..dragUpdate(0.11, const Offset(200, 320))
      ..dragUpdate(0.12, const Offset(200, 500))
      ..advance(0.4);
    expect(page.hidesSource, isFalse);
    expect(page.rect.width, lessThan(395));
    page.leave(0.4);
    expect(page.hidesSource, isFalse);
    page.advance(3);
    expect((page.rect.center - source.rect.center).distance, lessThan(1));
  });
}
