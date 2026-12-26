import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass/motion/testing.dart';
import 'package:apple_liquid_glass/motion_laws.dart';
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
}
