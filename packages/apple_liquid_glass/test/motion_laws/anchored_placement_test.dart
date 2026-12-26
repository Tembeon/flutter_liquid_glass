import 'package:apple_liquid_glass/src/motion_laws/anchored_placement.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const bounds = Size(400, 800);
  const padding = EdgeInsets.fromLTRB(10, 50, 20, 30);

  test('the safe area leaves the padding and the margins free on every side, '
      'and never turns inside out', () {
    expect(
      AnchoredPlacement.safeArea(
        bounds,
        padding,
        horizontalMargin: 5,
        verticalMargin: 7,
      ),
      const Rect.fromLTRB(15, 57, 375, 763),
    );
    expect(
      AnchoredPlacement.safeArea(
        const Size(20, 60),
        padding,
        horizontalMargin: 5,
        verticalMargin: 7,
      ),
      const Rect.fromLTRB(15, 57, 15, 57),
    );
  });

  test('an overlay stands in the safe area wherever its anchor is, below it '
      'while it fits there to the point', () {
    final safe = AnchoredPlacement.safeArea(bounds, padding);
    const size = Size(120, 200);
    for (var y = 0.0; y <= 800; y += 5) {
      final (:top, :below) = AnchoredPlacement.placeVertically(
        belowTop: y + 10,
        aboveBottom: y - 10,
        height: size.height,
        safe: safe,
      );
      expect(below, y + 10 + size.height <= safe.bottom, reason: 'at $y');
      if (below) {
        expect(top, y + 10);
      } else {
        expect(top + size.height, y - 10);
        expect(top, greaterThanOrEqualTo(safe.top));
      }
      final left = AnchoredPlacement.clampHorizontal(
        idealLeft: y - 200,
        width: size.width,
        safe: safe,
      );
      expect(left, inInclusiveRange(safe.left, safe.right - size.width));
    }
    expect(
      AnchoredPlacement.placeVertically(
        belowTop: 790,
        aboveBottom: 770,
        height: size.height,
        safe: safe,
        forceBelow: true,
      ),
      (top: 790.0, below: true),
    );
  });
}
