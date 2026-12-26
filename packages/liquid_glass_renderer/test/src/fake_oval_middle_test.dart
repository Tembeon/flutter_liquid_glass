import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/ios27/ios27_looks.dart';
import 'package:liquid_glass_renderer/src/painting/glass_appearance.dart';
import 'package:liquid_glass_renderer/src/painting/glass_color_model.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';
import 'package:material_ui/material_ui.dart';

import 'shared.dart';

const _key = ValueKey('screen');

// How far, in 8-bit levels, any pixel within [reach] of the middle of a fake
// glass oval of [size] over a solid page lies from the face well beside it.
Future<int> _spotInTheMiddle(
  WidgetTester tester, {
  required Size size,
  required GlassColorModel colorModel,
  int reach = 40,
}) async {
  useView(tester, size);
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: _key,
        child: ColoredBox(
          color: const Color(0xFFB0B0B0),
          child: RawGlassLayer(
            fake: true,
            settings: const GlassOptics(blur: 0),
            defaultAppearance: GlassAppearance(colorModel: colorModel),
            child: const RawGlass(
              shape: LiquidOval(),
              child: SizedBox.expand(),
            ),
          ),
        ),
      ),
    ),
  );
  for (var frame = 0; frame < 10; frame++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  final image = await boundaryImage(tester, find.byKey(_key));
  final x = size.width ~/ 2;
  final y = size.height ~/ 2;
  final face = image.rgbaAt(x + reach + 20, y);
  var farthest = 0;
  for (var dy = -reach; dy <= reach; dy++) {
    for (var dx = -reach; dx <= reach; dx++) {
      final at = image.rgbaAt(x + dx, y + dy);
      for (final difference in [at.r - face.r, at.g - face.g, at.b - face.b]) {
        if (difference.abs() > farthest) farthest = difference.abs();
      }
    }
  }
  return farthest;
}

void main() {
  // The middle of these ovals lies far deeper than any light or shadow of the
  // rim reaches, so the face is one color there.
  for (final size in const [Size(301, 301), Size(601, 401)]) {
    for (final (name, colorModel) in const [
      (
        'direct glass with a bevel shadow',
        GlassColorModel.direct(
          brightness: Brightness.light,
          bevelShadowStrength: 0.5,
        ),
      ),
      ('an iOS 27 look', Ios27RegularLook(brightness: Brightness.light)),
    ]) {
      testWidgets('a fake oval of $size in $name has nothing in its middle', (
        tester,
      ) async {
        expect(
          await _spotInTheMiddle(tester, size: size, colorModel: colorModel),
          lessThanOrEqualTo(1),
        );
      });
    }
  }
}
