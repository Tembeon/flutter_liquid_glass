import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';
import 'package:material_ui/material_ui.dart';

import 'shared.dart';

const _key = ValueKey('screen');

/// A page under one glass of [frost], scaled by [scale] about its center.
Widget underlayScene({double shift = 0, double frost = 0, double scale = 1}) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: _key,
        child: Stack(
          children: [
            Positioned.fill(child: underlayPage(shift: shift)),
            Positioned.fromRect(
              rect: const Rect.fromLTWH(30, 40, 200, 110),
              child: Transform.scale(
                scale: scale,
                child: RawGlassLayer(
                  settings: const GlassOptics.ios27Regular().copyWith(
                    blur: frost,
                  ),
                  child: const Padding(
                    padding: EdgeInsets.all(10),
                    child: RawGlass(
                      shape: LiquidRoundedSuperellipse(radius: 28),
                      child: SizedBox.expand(),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

/// The one glass layer of the scene.

/// Renders the scene reading its backdrop, then over a copy, and returns
/// the largest channel difference.
Future<int> underlayParity(
  WidgetTester tester, {
  required double frost,
  double scale = 1,
}) async {
  useView(tester, const Size(260, 200));
  // flutter_tester renders only a process's first backdrop filter reliably,
  // so the reference reads the backdrop first.
  debugLiquidGlassReadsCopies = false;
  await tester.pumpWidget(underlayScene(frost: frost, scale: scale));
  final reading = await boundaryPixels(tester, find.byKey(_key));
  debugLiquidGlassReadsCopies = true;
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(underlayScene(frost: frost, scale: scale));
  expect(glassLayerOf(tester).debugDrewOverCopy, isTrue);
  return largestDifference(
    reading,
    await boundaryPixels(tester, find.byKey(_key)),
  );
}
