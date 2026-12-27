import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_motion.dart';
import 'package:apple_liquid_glass/src/motion_laws/zoom_page_motion.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const source = SourceGeometry(
    rect: Rect.fromLTWH(20, 100, 120, 120),
  );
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
      'scrolled, which moves them', () {
    final moved = SourceGeometry(
      rect: source.rect.shift(const Offset(0, 300)),
      scrolled: const Offset(0, -300),
    );
    final page = opened(reduceMotion: false)
      ..start(0)
      ..advance(2)
      ..leave(2)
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
      ..advance(2.1);
    for (final (drawn, move) in [
      (page.select((m) => m.rect), page.sourceMoved),
      (sheet.select((m) => m.zoom!.rect), sheet.sourceMoved),
    ]) {
      drawn.addListener(() {});
      final top = drawn.value.top;
      move(2.1, moved);
      expect(drawn.value.top, greaterThan(top + 1));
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

  // How fast the center of what [drawn] reads goes over the millisecond after
  // [t].
  Offset speed(double t, Motion motion, Rect Function() drawn) {
    final from = drawn().center;
    motion.advance(t + 0.001);
    return (drawn().center - from) / 0.001;
  }

  test('a page and a sheet opened again as they zoom back into a source that '
      'has moved go on as fast as they were drawn', () {
    final moved = SourceGeometry(
      rect: source.rect.shift(const Offset(200, 500)),
    );
    final page = opened(reduceMotion: false)
      ..start(0)
      ..advance(2)
      ..leave(2)
      ..sourceMoved(2, moved)
      ..advance(2.1);
    var before = speed(2.1, page, () => page.rect);
    final again =
        ZoomPageMotion(
            page: Offset.zero & const Size(402, 874),
            clock: page.clock,
          )
          ..landing = page
          ..sourceMoved(2.101, moved)
          ..open(2.101);
    expect(
      (speed(2.101, again, () => again.rect) - before).distance,
      lessThan(0.05 * before.distance),
    );

    for (final glass in [null, const ZoomGlass()]) {
      final sheet = presented()..glassSource = () => glass;
      sheet
        ..advance(2)
        ..leave(2)
        ..sourceMoved(2, moved)
        ..advance(2.1);
      Rect drawn() => sheet.liquid?.rect ?? sheet.zoom!.rect;
      before = speed(2.1, sheet, drawn);
      sheet.open(2.101);
      expect(
        (speed(2.101, sheet, drawn) - before).distance,
        lessThan(0.05 * before.distance),
        reason: '$glass',
      );
    }
  });

  test('a page pushed again as the one before it fades out with a source that '
      'had gone shows as much of its look, and comes back from there', () {
    final page = opened(reduceMotion: false)
      ..start(0)
      ..advance(2)
      ..leave(2)
      ..sourceMoved(2.02, null)
      ..advance(2.25)
      // The source is back, as in a list that was scrolled past it.
      ..sourceMoved(2.25, source)
      ..advance(2.27);
    final left = page.lookOpacity;
    expect(left, inExclusiveRange(0.02, 0.5));
    final again =
        ZoomPageMotion(
            page: Offset.zero & const Size(402, 874),
            clock: page.clock,
          )
          ..landing = page
          ..sourceMoved(2.271, source)
          ..open(2.271);
    expect(again.lookOpacity, closeTo(left, 0.05));
    again.advance(3);
    expect(again.lookOpacity, closeTo(1, 0.01));
  });

  test('a page pushed again as the one before it goes back into a source that '
      'has grown draws the look of it on from there', () {
    const grown = SourceGeometry(rect: Rect.fromLTWH(20, 100, 240, 200));
    final page = opened(reduceMotion: false)
      ..start(0)
      ..advance(2)
      ..leave(2)
      ..advance(2.05);
    expect(page.lookSize, source.rect.size);
    page
      ..sourceMoved(2.05, grown)
      ..advance(2.1);
    final before = page.lookPlacement.scale;
    page.advance(2.101);
    expect(page.lookSize.width, inExclusiveRange(150, 230));
    final again =
        ZoomPageMotion(
            page: Offset.zero & const Size(402, 874),
            clock: page.clock,
          )
          ..landing = page
          ..sourceMoved(2.101, grown)
          ..open(2.101);
    expect(again.lookPlacement.scale, closeTo(before, 0.02 * before));
    page.advance(5);
    expect(page.lookSize, grown.rect.size);
  });

  test('a page pushed again over one that a finger pulled out and let go shows '
      'as much of its content and of the look over it as that did, and goes on '
      'as fast', () {
    for (final after in [0.0, 0.03, 0.06, 0.1, 0.15, 0.3]) {
      final t = 1 + after;
      final page = opened(reduceMotion: false);
      page
        ..pullStarted(0, AxisDirection.up)
        ..open(0)
        ..pullMoved(0, 0)
        ..pullMoved(0.01, 140)
        ..advance(1)
        ..leave(1)
        ..advance(t);
      expect(page.isLookOnTop, isTrue);
      final (fade, look) = (page.fade, page.lookOpacity);
      page.advance(t + 0.001);
      final (faded, looked) = (page.fade - fade, page.lookOpacity - look);
      final again =
          ZoomPageMotion(
              page: Offset.zero & const Size(402, 874),
              clock: page.clock,
            )
            ..landing = page
            ..sourceMoved(t + 0.001, source)
            ..open(t + 0.001);
      expect(again.isLookOnTop, isTrue);
      expect(again.fade, closeTo(fade + faded, 1e-6), reason: '$after');
      expect(again.lookOpacity, closeTo(look + looked, 1e-6), reason: '$after');
      again.advance(t + 0.002);
      expect(again.fade, closeTo(fade + 2 * faded, 0.002), reason: '$after');
      expect(
        again.lookOpacity,
        closeTo(look + 2 * looked, 0.002),
        reason: '$after',
      );
      again
        ..start(t + 0.002)
        ..advance(t + 1);
      expect(again.fade, closeTo(1, 1e-3));
      expect(again.lookOpacity, closeTo(0, 1e-3));
    }
  });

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

    final page = left()..advance(2.1);
    final again =
        ZoomPageMotion(
            page: Offset.zero & const Size(402, 874),
            clock: page.clock,
          )
          ..landing = page
          ..sourceMoved(2.1, source)
          ..open(2.1);
    expect(again.lookOpacity, closeTo(0, 1e-3));
    again.advance(3);
    expect(again.lookOpacity, closeTo(1, 0.01));
  });

  test('a page rests at once as the one pushed again takes its picture over, '
      'also one whose source changed its size or went meanwhile', () {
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

  test('a page whose source has gone fades out with the look over it', () {
    final motion = opened(reduceMotion: false)
      ..start(0)
      ..advance(2)
      ..leave(2)
      ..sourceMoved(2, null)
      ..advance(2.1);
    expect(motion.fade, inExclusiveRange(0.2, 0.8));
    expect(motion.lookOpacity, lessThan(motion.fade));
    motion.advance(3);
    expect(motion.fade, closeTo(0, 1e-3));
    expect(motion.lookOpacity, closeTo(0, 1e-3));
  });

  test('a page pushed again over one that zooms back turns around from where '
      'it was last drawn, though its opening counts from the push', () {
    for (final after in [0.0, 0.03, 0.1, 0.2]) {
      final pushed = 2 + after;
      final page = opened(reduceMotion: false)
        ..start(0)
        ..advance(2)
        ..leave(2)
        ..advance(pushed);
      final again =
          ZoomPageMotion(
              page: Offset.zero & const Size(402, 874),
              clock: page.clock,
            )
            ..landing = page
            ..sourceMoved(pushed, source)
            ..open(pushed)
            ..advance(pushed + 0.016);
      final before = (again.rect, again.fade, again.reach, again.dimming);
      again.start(pushed);
      expect(
        (again.rect, again.fade, again.reach, again.dimming),
        before,
        reason: '$after',
      );
      again.advance(3);
      expect(again.rect.height, closeTo(874, 1));
    }
  });

  test('a page pushed again over one that zooms back turns around from where '
      'it was last drawn, though its opening counts from the push', () {
    for (final after in [0.0, 0.03, 0.1, 0.2]) {
      final pushed = 2 + after;
      final page = opened(reduceMotion: false)
        ..start(0)
        ..advance(2)
        ..leave(2)
        ..advance(pushed);
      final again =
          ZoomPageMotion(
              page: Offset.zero & const Size(402, 874),
              clock: page.clock,
            )
            ..landing = page
            ..sourceMoved(pushed, source)
            ..open(pushed)
            ..advance(pushed + 0.016);
      final before = (again.rect, again.fade, again.reach, again.dimming);
      again.start(pushed);
      expect(
        (again.rect, again.fade, again.reach, again.dimming),
        before,
        reason: '$after',
      );
      again.advance(3);
      expect(again.rect.height, closeTo(874, 1));
    }
  });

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

  test('a sheet at rest leaves by a slide under Reduce Motion, whatever it '
      'came by', () {
    final sheet = presented()
      ..advance(2)
      ..traits = const MotionTraits(reduceMotion: true)
      ..leave(2);
    expect(sheet.hidesSource, isFalse);
    sheet.advance(2.1);
    expect(sheet.zoom, isNull);
    expect(sheet.offset, greaterThan(0));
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
      expect(zoomed.recede, closeTo(zoomed.fade, 1e-6));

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

  test('a finger that takes a page faded in under Reduce Motion zooms it, over '
      'the page below as the setting has it now', () {
    for (final (now, recede) in [(false, 1.0), (true, 0.0)]) {
      final page = opened(reduceMotion: true)
        ..start(0)
        ..advance(2)
        ..traits = MotionTraits(reduceMotion: now)
        ..dragStart(2, const Offset(200, 300));
      expect(page.hidesSource, isTrue, reason: '$now');
      expect(page.recede, recede, reason: '$now');
      page
        ..dragUpdate(2.01, const Offset(200, 320))
        ..dragUpdate(2.02, const Offset(200, 400))
        ..advance(2.2);
      expect(page.rect.width, lessThan(395), reason: '$now');
      page
        ..stay(2.2)
        ..advance(4)
        ..leave(4);
      expect(page.hidesSource, !now);
    }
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
