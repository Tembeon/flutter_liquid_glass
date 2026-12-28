import 'package:apple_liquid_glass/src/motion_laws/row_search_motion.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Where the field and its close button stand is held to the readings through
  // the widgets, in bar_column_search_test.dart.
  test('a row of any width holds the field and its close button side by side, '
      'the same from either side', () {
    for (final width in [0.0, 40.0, 60.0, 200.0, 300.0, 847.0]) {
      for (final shown in [0.0, 0.5, 1.0]) {
        for (final swell in const [Size(1, 1), Size(1.04, 1.2)]) {
          final reason = '$width wide, $shown shown, swollen by $swell';
          ({Rect field, Rect close}) placed(TextDirection textDirection) =>
              RowSearchLayout.placedIn(
                left: 20,
                right: 20 + width,
                shown: shown,
                swell: swell,
                textDirection: textDirection,
              );
          final (:field, :close) = placed(TextDirection.ltr);
          expect(field.width, greaterThanOrEqualTo(0), reason: reason);
          expect(field.top, 0, reason: reason);
          expect(
            field.height,
            RowSearchLayout.height * swell.height,
            reason: reason,
          );
          expect(
            close.size,
            const Size.square(RowSearchLayout.height),
            reason: reason,
          );
          expect(close.right, 20 + width, reason: reason);
          if (swell == const Size(1, 1)) {
            if (width >= RowSearchLayout.gap + RowSearchLayout.height) {
              expect(field.left, greaterThanOrEqualTo(20), reason: reason);
            }
            if (shown == 1) {
              expect(
                close.left - field.right,
                RowSearchLayout.gap,
                reason: reason,
              );
            }
          }
          final mirrored = placed(TextDirection.rtl);
          for (final (one, other) in [
            (field, mirrored.field),
            (close, mirrored.close),
          ]) {
            expect(
              other,
              rectMoreOrLessEquals(
                Rect.fromLTRB(
                  40 + width - one.right,
                  one.top,
                  40 + width - one.left,
                  one.bottom,
                ),
              ),
              reason: reason,
            );
          }
        }
      }
    }
  });
}
