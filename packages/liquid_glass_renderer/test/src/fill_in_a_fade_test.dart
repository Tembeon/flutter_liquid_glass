@Tags(['composer'])
library;

import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_test/same_bytes.dart';

import 'recording_scene.dart';
import 'shared.dart';

// A read of the backdrop in a fade that holds more than the read has the page
// read for the whole fade first (`FadeSeedLayer`): two passes of the screen a
// frame for one fill of a card on glass, where a copy takes the card alone.

const _view = Size(320, 240);
const _boundary = Key('boundary');

const _fill = LiquidGlassFilterEffect.colorMatrix([
  ...[1, 0, 0, 0, -40],
  ...[0, 1, 0, 0, -40],
  ...[0, 0, 1, 0, -40],
  ...[0, 0, 0, 1, 0],
]);

const _label = Center(
  child: SizedBox(
    width: 60,
    height: 16,
    child: ColoredBox(color: Color(0xC0F0C040)),
  ),
);

class const _Card({
  required final double opacity,
  required final bool labeled,
  required final double shift,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: RepaintBoundary(
      key: _boundary,
      child: Stack(
        fit: StackFit.expand,
        children: [
          underlayPage(shift: shift),
          Center(
            child: LiquidGlassLayer(
              settings: const LiquidGlassSettings.custom(
                colorModel: LiquidGlassColorModel.direct(),
                blur: 8,
              ),
              child: LiquidGlass(
                shape: const LiquidRoundedSuperellipse(radius: 30),
                child: SizedBox(
                  width: 220,
                  height: 140,
                  child: FadeTransition(
                    opacity: AlwaysStoppedAnimation(opacity),
                    child: Center(
                      child: SizedBox(
                        width: 160,
                        height: 70,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            const LiquidGlassBackdropFilter(
                              effect: _fill,
                              child: SizedBox.expand(),
                            ),
                            if (labeled) _label,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

void main() {
  final binding = RecordingBinding();

  Future<void> start(WidgetTester tester) async {
    await tester.runAsync(precacheLiquidGlass);
    useView(tester, _view);
    debugLiquidGlassReadsCopies = true;
    addTearDown(() => debugLiquidGlassReadsCopies = false);
  }

  Future<int> reads(
    WidgetTester tester, {
    required double opacity,
    bool labeled = true,
    double shift = 0,
  }) async {
    binding.scenes.clear();
    await tester.pumpWidget(
      _Card(opacity: opacity, labeled: labeled, shift: shift),
    );
    return binding.scenes.last.all(#pushBackdropFilter).length;
  }

  testWidgets(
    'a fill that fades with what lies on it reads no backdrop',
    (tester) async {
      await start(tester);
      // What lies under the fill changes every frame, as in a sheet that grows.
      var shift = 0.0;
      for (final opacity in [0.2, 0.4, 0.7, 0.9, 1.0, 0.8, 0.3]) {
        expect(
          await reads(tester, opacity: opacity, shift: shift += 0.05),
          0,
          reason: 'at $opacity',
        );
      }
    },
    skip: skipProperGlassTests,
  );

  testWidgets(
    'a fill alone in its fade takes the one read, and none as a label joins it',
    (tester) async {
      await start(tester);
      expect(await reads(tester, opacity: 0.3, labeled: false), 1);
      expect(await reads(tester, opacity: 0.3), 0);
      expect(await reads(tester, opacity: 0.3, labeled: false), 1);
    },
    skip: skipProperGlassTests,
  );

  testWidgets(
    'a fill that fades with a label shows its share of the whole',
    (tester) async {
      await start(tester);
      Future<Uint8List> at(double opacity, {double shift = 0}) async {
        await reads(tester, opacity: opacity, shift: shift);
        return boundaryPixels(tester, find.byKey(_boundary));
      }

      final bare = await at(0);
      final whole = await at(1);
      final part = await at(0.6);
      var worst = 0.0;
      for (var i = 0; i < part.length; i++) {
        final off = (part[i] - (bare[i] * 0.4 + whole[i] * 0.6)).abs();
        if (off > worst) worst = off;
      }
      expect(worst, lessThanOrEqualTo(2));

      final moved = await at(0.5, shift: 0.3);
      await tester.pumpWidget(const SizedBox());
      expect(await at(0.5, shift: 0.3), sameBytesAs(moved));
    },
    skip: skipProperGlassTests,
  );
}
