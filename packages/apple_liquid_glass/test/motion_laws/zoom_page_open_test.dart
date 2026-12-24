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
}
