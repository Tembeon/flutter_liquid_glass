// Run with `flutter test --enable-impeller --enable-flutter-gpu`.
//
// Fake glass hides the page it blurs. A page with no ground is seen through,
// and so is its blur: drawn over the page, it let the sharp page show.
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_appearance.dart';
import 'package:liquid_glass_renderer/src/painting/glass_color_model.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

import 'shared.dart';

const _view = Size(200, 100);
const _glass = Rect.fromLTWH(20.3, 20.3, 160, 60);

// Saturated by itself, a shape has a backdrop filter of its own.
const _ownLook = GlassAppearance(
  colorModel: GlassColorModel.direct(
    brightness: Brightness.light,
    glintStrength: 0,
    contourStrength: 0,
    bevelShadowStrength: 0,
    saturation: 0.99,
  ),
);

// Glass that blurs what lies under it and colors none of it: over a page seen
// through it shows what it does over a black one.
class const _Page({
  final Color? ground,
  final GlassAppearance? look,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Stack(
      children: [
        if (ground case final ground?)
          Positioned.fill(child: ColoredBox(color: ground)),
        const Positioned(
          left: 10,
          top: 40,
          child: Text(
            'HHHHHHHHHH',
            style: TextStyle(color: Color(0xFFFFFFFF), fontSize: 20),
          ),
        ),
        Positioned.fromRect(
          rect: _glass,
          child: RawGlassLayer(
            fake: true,
            settings: const GlassOptics(blur: 6),
            defaultAppearance: appearanceWithoutLighting,
            child: RawGlass(
              shape: const LiquidRoundedSuperellipse(radius: 20),
              appearance: look,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ],
    ),
  );
}

const _black = Color(0xFF000000);

// What the screen shows of [pixels]: it has nothing under the app.
Uint8List _onScreen(Uint8List pixels) {
  final shown = Uint8List.fromList(pixels);
  for (var i = 3; i < shown.length; i += 4) {
    shown[i] = 255;
  }
  return shown;
}

void main() {
  Future<Uint8List> shown(
    WidgetTester tester,
    Widget page,
    double pixelRatio,
  ) async {
    final view = CapturingView(
      tester,
      physicalSize: _view * pixelRatio,
      devicePixelRatio: pixelRatio,
    );
    await tester.pumpWidget(View(view: view, child: page), wrapWithView: false);
    final pixels = _onScreen(await view.bytes(tester));
    await tester.pumpWidget(const SizedBox());
    return pixels;
  }

  Future<void> expectHidden(
    WidgetTester tester,
    double pixelRatio, {
    GlassAppearance? look,
  }) async {
    await tester.runAsync(precacheLiquidGlass);
    final [bare, black] = [
      for (final ground in [null, _black])
        await shown(tester, _Page(ground: ground, look: look), pixelRatio),
    ];
    expect(largestDifference(bare, black), lessThanOrEqualTo(2));
  }

  for (final pixelRatio in [1.0, 2.625]) {
    testWidgets('fake glass over the backdrop at $pixelRatio', (tester) async {
      await expectHidden(tester, pixelRatio);
    }, skip: skipProperGlassTests);

    testWidgets('a shape with a filter of its own at $pixelRatio', (
      tester,
    ) async {
      await expectHidden(tester, pixelRatio, look: _ownLook);
    }, skip: skipProperGlassTests);
  }
}
