import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

Path _star(Size size) => const StarBorder().getOuterPath(Offset.zero & size);

void main() {
  test('a dot shorthand makes each kind of shape', () {
    const side = BorderSide(width: 2);
    const shapes = <LiquidShape>[
      .roundedSuperellipse(radius: 24),
      .roundedRectangle(radius: 8, side: side),
      .oval(),
      .path(_star),
    ];
    expect(shapes, const [
      LiquidRoundedSuperellipse(radius: 24),
      LiquidRoundedRectangle(radius: 8, side: side),
      LiquidOval(),
      LiquidPathShape(_star),
    ]);
  });
}
