import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';
import 'package:material_ui/material_ui.dart';

import 'shared.dart';

// Stripes on a bright page, the glass under an opacity of [opacity].
Widget _scene(double opacity) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      const Positioned.fill(child: ColoredBox(color: Color(0xFFE8E0D0))),
      for (var i = 0; i < 18; i++)
        Positioned(
          left: i * 14,
          top: 0,
          width: 6,
          height: 160,
          child: ColoredBox(color: Color(0xFF000000 | i * 1399874 & 0xFFFFFF)),
        ),
      Positioned(
        left: 40,
        top: 40,
        width: 150,
        height: 80,
        child: Opacity(
          opacity: opacity,
          child: const RawGlassLayer(
            settings: GlassOptics.ios27Regular(),
            child: RawGlass(
              shape: LiquidRoundedSuperellipse(radius: 28),
              child: SizedBox.expand(),
            ),
          ),
        ),
      ),
    ],
  ),
);

void main() {
  // The rim's light goes past white. Where the glass covers a pixel in part
  // that light once left the shader as more color than coverage: an opacity
  // halved it before the page cut it to white, and the edge of glass over a
  // copy came out up to 11 levels brighter here than half way to the glass.
  // Whole glass has the light cut too: those pixels lie nearer to the same
  // glass drawn at eight times the pixels and averaged than they did.
  for (final copies in [true, false]) {
    testWidgets('glass under half an opacity lies half way between the page '
        'and the glass, its edge too (copies=$copies)', (tester) async {
      useView(tester, const Size(480, 320), pixelRatio: 2);
      debugLiquidGlassReadsCopies = copies;
      final page = await pumpViewImage(tester, _scene(0));
      final whole = await pumpViewImage(tester, _scene(1));
      final half = await pumpViewImage(tester, _scene(0.5));
      var most = 0.0;
      for (var i = 0; i < half.bytes.length; i++) {
        final apart = (half.bytes[i] - (page.bytes[i] + whole.bytes[i]) / 2)
            .abs();
        if (apart > most) most = apart;
      }
      expect(most, lessThanOrEqualTo(2));
      expect(largestDifference(page.bytes, whole.bytes), greaterThan(40));
    }, skip: skipProperGlassTests);
  }
}
