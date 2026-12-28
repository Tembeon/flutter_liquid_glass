import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_layout.dart';
import 'package:apple_liquid_glass/src/motion_laws/sheet_motion.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

const _source = SourceGeometry(rect: Rect.fromLTWH(60, 200, 120, 80));

SourceGeometry _faint(double opacity) =>
    SourceGeometry(rect: _source.rect, opacity: opacity);

const _layout = SheetLayout(
  size: Size(402, 874),
  detents: [GlassSheetDetent.medium],
  selected: GlassSheetDetent.medium,
  padding: EdgeInsets.only(top: 62, bottom: 34),
);

SheetMotion _opening({
  required bool glass,
  SourceGeometry source = _source,
  ManualMotionClock? clock,
}) {
  final motion = SheetMotion.presented(
    clock: clock ?? ManualMotionClock(frameRate: 120),
  );
  if (glass) motion.glassSource = () => const ZoomGlass();
  return motion
    ..sourceMoved(0, source)
    ..layout(0, _layout)
    ..open(0);
}

// The largest step of the sheet's opacity a frame, from [from] until it is
// dismissed, and when that is.
({double step, double end}) _leaves(SheetMotion motion, double from) {
  var step = 0.0;
  var last = motion.zoom!.opacity;
  var t = from;
  for (; t < from + 3 && !motion.isDismissed; t += 1 / 120) {
    motion.advance(t);
    final opacity = motion.zoom!.opacity;
    if ((opacity - last).abs() > step) step = (opacity - last).abs();
    last = opacity;
  }
  return (step: step, end: t);
}

void main() {
  for (final (what, glass) in [('a card', false), ('glass', true)]) {
    test('a sheet out of $what that shows faintly is as faint there, and whole '
        'as it rests', () {
      final motion = _opening(glass: glass, source: _faint(0.4));
      expect(motion.zoom!.opacity, 0.4);
      motion.advance(0.1);
      final SheetZoom(:opacity, :reach) = motion.zoom!;
      expect(reach, inExclusiveRange(0, 1));
      expect(opacity, closeTo(0.4 + 0.6 * reach, 1e-9));
      motion.advance(5);
      expect(motion.zoom, isNull);

      motion
        ..dismiss(5)
        ..advance(5.05)
        ..sourceMoved(5.05, _faint(0));
      expect(motion.zoom!.opacity, closeTo(motion.zoom!.reach, 1e-9));
      expect(_leaves(motion, 5.05).step, lessThan(0.15));
      expect(motion.zoom!.opacity, lessThan(0.01));
    });

    test('a sheet out of $what fades out on its way back where nothing shows '
        'that, and is dismissed no sooner than it has', () {
      for (final gone in [
        4.0,
        if (glass) ...[5.0, 5.1, 5.3],
      ]) {
        final motion = _opening(glass: glass)..advance(4);
        if (gone < 5) motion.sourceMoved(gone, null);
        motion.dismiss(5);
        if (gone >= 5) motion.sourceMoved(gone, null);
        expect(motion.zoom!.opacity, 1, reason: 'gone at $gone');
        expect(_leaves(motion, gone < 5 ? 5 : gone).step, lessThan(0.15));
        expect(motion.isDismissed, isTrue);
        expect(motion.zoom!.opacity, lessThan(0.01), reason: 'gone at $gone');
      }
    });

    test('a sheet out of $what comes in again with its source, and as it is '
        'presented again', () {
      SheetMotion bare() => _opening(glass: glass)
        ..advance(4)
        ..sourceMoved(4, null)
        ..advance(5)
        ..dismiss(5)
        ..advance(5.15);
      final back = bare();
      final faint = back.zoom!.opacity;
      expect(faint, inExclusiveRange(0.05, 0.9));
      back.sourceMoved(5.15, _source);
      expect(back.zoom!.opacity, faint);
      expect(_leaves(back, 5.15).step, lessThan(0.15));
      expect(back.zoom!.opacity, closeTo(1, 0.01));

      final presented = bare()..present(5.15);
      expect(presented.zoom!.opacity, faint);
      presented.advance(5.5);
      expect(presented.zoom?.opacity ?? 1, closeTo(1, 0.05));
    });
  }

  test('a sheet whose card goes on its way back lands where that was, whole, '
      'and is gone', () {
    for (final gone in [5.0, 5.1, 5.3]) {
      final motion = _opening(glass: false)
        ..advance(5)
        ..dismiss(5)
        ..advance(gone)
        ..sourceMoved(gone, null);
      final stays = _opening(glass: false)
        ..advance(5)
        ..dismiss(5);
      for (var t = gone; !stays.isDismissed; t += 1 / 120) {
        motion.advance(t);
        stays.advance(t);
        expect(motion.zoom!.opacity, 1, reason: 'gone at $gone');
        expect(
          motion.zoom!.rect,
          rectMoreOrLessEquals(stays.zoom!.rect, epsilon: 1e-6),
        );
      }
      expect(motion.isDismissed, isTrue);
      expect(
        motion.zoom!.rect,
        rectMoreOrLessEquals(_source.rect, epsilon: 0.5),
      );
    }
  });

  for (final glass in [false, true]) {
    test('a sheet opened again as the last one goes back into '
        '${glass ? 'glass' : 'a card'} comes out of it as any other, that one '
        'gone, and what lies below goes on', () {
      SheetMotion next(ManualMotionClock clock) =>
          SheetMotion.presented(clock: clock)
            ..glassSource = (() => glass ? const ZoomGlass() : null)
            ..sourceMoved(5.1, _source);
      List<(Rect, Rect?, double, double)> run(
        SheetMotion motion,
        List<double> below,
      ) {
        motion
          ..open(5.1)
          ..layout(5.1, _layout);
        final frames = <(Rect, Rect?, double, double)>[];
        for (var t = 5.1; motion.zoom != null; t += 1 / 120) {
          motion.advance(t);
          final zoom = motion.zoom;
          if (zoom == null) break;
          frames.add((
            motion.liquid?.rect ?? zoom.rect,
            motion.liquid?.drop.outerRect,
            zoom.look,
            zoom.reach,
          ));
          below.add(motion.dimming);
        }
        return frames;
      }

      final clock = ManualMotionClock(frameRate: 120);
      final alone = run(next(clock), []);

      final last = _opening(glass: glass, clock: clock)
        ..advance(5)
        ..leave(5)
        ..advance(5.1);
      final dimming = last.dimming;
      expect(dimming, inExclusiveRange(0.05, 0.95));
      final below = <double>[];
      expect(run(next(clock)..landing = last, below), alone);
      expect(last.zoom!.opacity, 0);
      expect(last.dimming, 0);
      expect(below.first, closeTo(dimming, 1e-6));
      for (var i = 1; i < below.length; i++) {
        expect(below[i], closeTo(below[i - 1], 0.12), reason: '$i');
      }
      expect(below.last, closeTo(1, 0.01));
    });
  }
}
