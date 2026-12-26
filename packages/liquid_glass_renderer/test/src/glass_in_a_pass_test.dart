// Run with `flutter test --enable-impeller --enable-flutter-gpu`: glass over a
// copy is drawn by a runtime effect, which only Impeller draws. Without them
// the tests skip.
@Tags(['composer'])
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/composer/glass_composer.dart';
import 'package:liquid_glass_renderer/src/plan/plan_result.dart';

import 'shared.dart';
import 'submitted_scene_binding.dart';

const _matrix = <double>[
  0.5, 0.3, 0.2, 0, 20, //
  0.1, 0.6, 0.2, 0, -10, //
  0.3, 0.3, 0.3, 0, 5, //
  0, 0, 0, 1, 0, //
];

/// The layers that draw all they hold once, and how far a frost in one drawn
/// from a copy may lie from one that reads its backdrop.
///
/// NEAR: a frost drawn into a copy samples the steps of a hard edge apart from
/// a backdrop filter, as it does in no layer at all.
final _passes = <String, (Widget Function(Widget child), int most)>{
  'an opacity': ((child) => Opacity(opacity: 0.5, child: child), 24),
  'a color filter': (
    (child) => ColorFiltered(
      colorFilter: const ColorFilter.matrix(_matrix),
      child: child,
    ),
    16,
  ),
  'a blur': (
    (child) => ImageFiltered(
      imageFilter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
      child: child,
    ),
    8,
  ),
  'a filter that moves it': (
    (child) => ImageFiltered(
      imageFilter: ui.ImageFilter.matrix(
        Matrix4.translationValues(24, 10, 0).storage,
      ),
      child: child,
    ),
    48,
  ),
  'a shader mask': (
    (child) => ShaderMask(
      shaderCallback: const LinearGradient(
        colors: [Color(0xFFFFFFFF), Color(0x40FFFFFF)],
      ).createShader,
      child: child,
    ),
    40,
  ),
  "an app's layer that fades": (
    (child) => AppLayered(alpha: 128, child: child),
    24,
  ),
  "an app's layer that blurs": (
    (child) => AppLayered(blur: 8, child: child),
    8,
  ),
};

// A card with a frost over a square on it, in the layer, over a page of rows.
Widget _scene(Widget Function(Widget child) pass, double sigma) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: Color(0xFF70F010))),
          for (var row = 0; row < 12; row++)
            Positioned(
              left: 0,
              right: 0,
              top: row * 14.0,
              height: 6,
              child: ColoredBox(
                color: Color(0xFF000000 | (row * 0x3A7F51 & 0xFFFFFF)),
              ),
            ),
          Positioned(
            left: 20,
            top: 20,
            width: 150,
            height: 110,
            child: pass(
              Stack(
                children: [
                  const Positioned.fill(
                    child: ColoredBox(color: Color(0xFF3060C0)),
                  ),
                  const Positioned(
                    left: 10,
                    top: 10,
                    width: 60,
                    height: 60,
                    child: ColoredBox(color: Color(0xFFFF2020)),
                  ),
                  Positioned(
                    left: 40,
                    top: 30,
                    width: 80,
                    height: 60,
                    child: LiquidGlassBackdropFilter(
                      effect: LiquidGlassFilterEffect.frost(sigma: sigma),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

void main() {
  final binding = SubmittedSceneBinding();
  setUp(registerAppLayer);
  tearDown(() => GlassComposer.debugOnPlan = null);

  // The copy drew the layer around its own glass as well, so what the glass
  // showed went through it twice.
  for (final MapEntry(key: name, value: (pass, most)) in _passes.entries) {
    for (final sigma in const [1.0, 4.0]) {
      testWidgets('a frost of $sigma on a card in $name shows the card as its '
          'backdrop has it', (tester) async {
        binding.captureView(tester, const Size(400, 320), devicePixelRatio: 2);
        GlassPlan? plan;
        GlassComposer.debugOnPlan = (_, next) => plan = next;
        Future<Uint8List> shot({required bool copies}) async {
          debugLiquidGlassReadsCopies = copies;
          await tester.pumpWidget(const SizedBox());
          return binding.bytesOf(
            tester,
            () => tester.pumpWidget(_scene(pass, sigma)),
          );
        }

        final copied = await shot(copies: true);
        expect(plan!.reads.single.source, isNot(isA<BackdropRead>()));
        final backdrop = await shot(copies: false);
        expect(
          largestDifference(copied, backdrop),
          lessThanOrEqualTo(most),
        );
      }, skip: skipProperGlassTests);
    }
  }
}
