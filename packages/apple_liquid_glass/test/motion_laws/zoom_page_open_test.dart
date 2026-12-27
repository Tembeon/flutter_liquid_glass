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
      'moved, which moves them', () {
    final moved = SourceGeometry(
      rect: source.rect.shift(const Offset(0, 300)),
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

  test('a page pushed again over one that a finger pulled out and let go shows '
      'as much of its content as that did', () {
    double seen(ZoomPageMotion page) =>
        page.fade * (page.isLookOnTop ? 1 - page.lookOpacity : 1);

    for (final after in [0.0, 0.03, 0.06, 0.1, 0.15]) {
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
      final before = seen(page);
      page.advance(t + 0.001);
      final speed = seen(page) - before;
      final again =
          ZoomPageMotion(
              page: Offset.zero & const Size(402, 874),
              clock: page.clock,
            )
            ..landing = page
            ..sourceMoved(t + 0.001, source)
            ..open(t + 0.001);
      expect(again.isLookOnTop, isFalse);
      expect(seen(again), closeTo(before + speed, 1e-6), reason: '$after');
      again.advance(t + 0.002);
      expect(
        seen(again),
        closeTo(before + 2 * speed, 0.002),
        reason: '$after: it goes on as fast',
      );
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
}
