// Run with `flutter test --enable-impeller`: a band draws its law only there.
@Tags(['composer'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/rendering.dart';
import 'package:liquid_glass_renderer/src/painting/glass_appearance.dart';
import 'package:liquid_glass_renderer/src/painting/glass_color_model.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/plan/plan_result.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

import 'hosted_band.dart';
import 'plan_watch.dart';
import 'shared.dart';

const _key = ValueKey('page');

LiquidGlassFrostBand _band({
  double saturation = 1,
  double lighten = 0,
  double presence = 1,
}) => LiquidGlassFrostBand.hard(
  sigma: 2,
  edge: AxisDirection.up,
  fadeColor: const Color(0x00000000),
  lineColor: const Color(0x00000000),
  saturation: saturation,
  lighten: lighten,
  presence: presence,
);

// Two pieces of glass that blur wider than the band under them, tinted apart
// so that the band joins neither.
Widget _page(LiquidGlassFrostBand band) => RepaintBoundary(
  key: _key,
  child: Stack(
    textDirection: TextDirection.ltr,
    children: [
      const Positioned.fill(child: ColoredBox(color: Color(0xFFB03020))),
      Positioned(
        left: 0,
        top: 0,
        right: 0,
        height: 116,
        child: HostedBand(band),
      ),
      for (final (left, tint) in const [
        (20.0, Color(0x3300FF00)),
        (180.0, Color(0x330000FF)),
      ])
        Positioned(
          left: left,
          top: 30,
          width: 60,
          height: 44,
          child: RawGlassLayer(
            settings: const GlassOptics(blur: 6),
            defaultAppearance: GlassAppearance(
              tint: tint,
              colorModel: const GlassColorModel.direct(
                brightness: Brightness.light,
              ),
            ),
            child: const RawGlass(
              shape: LiquidRoundedSuperellipse(radius: 22),
              child: SizedBox.expand(),
            ),
          ),
        ),
    ],
  ),
);

void main() {
  setUp(() {
    final copies = debugLiquidGlassReadsCopies;
    addTearDown(() => debugLiquidGlassReadsCopies = copies);
  });

  for (final (name, band, leftOut) in [
    ('that only frosts', _band(), true),
    ('that colors what it frosts', _band(saturation: 0, lighten: 0.3), false),
    (
      'that colors and shows in part',
      _band(saturation: 0, lighten: 0.3, presence: 0.4),
      false,
    ),
  ]) {
    testWidgets('glass that blurs wider than a band $name shows the band as '
        'the backdrop read does', (tester) async {
      useView(tester, const Size(600, 400), pixelRatio: 2);
      final images = <RgbaImage>[];
      final watch = PlanWatch();
      GlassRead? glass;
      for (final copies in [false, true]) {
        debugLiquidGlassReadsCopies = copies;
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(_page(band));
        await tester.pump(const Duration(milliseconds: 16));
        glass = watch.last!.reads.last;
        images.add(
          await boundaryImage(tester, find.byKey(_key), pixelRatio: 2),
        );
      }
      final [read, copied] = images;
      for (final x in [50, 130, 210]) {
        final want = read.rgbaAt(x * 2, 104);
        final got = copied.rgbaAt(x * 2, 104);
        expect(
          [got.r - want.r, got.g - want.g, got.b - want.b],
          everyElement(inInclusiveRange(-2, 2)),
          reason: '$got from a copy, $want from the backdrop at $x',
        );
      }
      // Glass over a band that only frosts adds the frost to its own blur and
      // spares its copy the band.
      expect(glass!.nested, hasLength(leftOut ? 0 : 1));
      expect(glass.frostLeftOut, leftOut ? 2 : 0);
    }, skip: skipProperGlassTests);
  }
}
