@Tags(['composer'])
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';
import 'package:liquid_glass_renderer/src/rendering/consolidated_fake_glass_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/opacity_pass_seed.dart';
import 'package:liquid_glass_renderer/src/widgets/consolidated_fake_glass_layer.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';
import 'package:material_ui/material_ui.dart';

import 'shared.dart';

const _key = ValueKey('screen');
const _glassRect = Rect.fromLTWH(40, 70, 180, 60);
const _radius = 30.0;

Widget _scene({
  double shift = 0,
  double opacity = 1,
  double scale = 1,
  Widget? text,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: RepaintBoundary(
    key: _key,
    child: Stack(
      children: [
        Positioned.fill(
          child: text == null
              ? underlayPage(shift: shift)
              : underlayPage(shift: shift, text: text),
        ),
        Positioned.fromRect(
          rect: _glassRect,
          child: Transform.scale(
            scale: scale,
            child: Opacity(
              opacity: opacity,
              child: RawGlassLayer(
                fake: true,
                settings: const GlassOptics.ios27Regular().copyWith(
                  blur: 6,
                ),
                child: const RawGlass(
                  shape: LiquidRoundedSuperellipse(radius: _radius),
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

const _words = 'Page under the glass';
const _wordsStyle = TextStyle(color: Color(0xFFFFFFFF), fontSize: 22);

// The page's words as the test font draws them, a white block a letter.
class const _Blocks() extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final words = TextPainter(
      text: const TextSpan(text: _words, style: _wordsStyle),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: size.width);
    final at = Alignment.center
        .inscribe(words.size, Offset.zero & size)
        .topLeft;
    for (var i = 0; i < _words.length; i++) {
      if (_words[i] == ' ') continue;
      final letter = TextSelection(baseOffset: i, extentOffset: i + 1);
      for (final box in words.getBoxesForSelection(letter)) {
        canvas.drawRect(
          box.toRect().shift(at),
          Paint()..color = _wordsStyle.color!,
        );
      }
    }
    words.dispose();
  }

  @override
  bool shouldRepaint(_Blocks old) => false;
}

RenderConsolidatedFakeGlassLayer _glass(WidgetTester tester) =>
    tester.renderObject<RenderConsolidatedFakeGlassLayer>(
      find.byType(ConsolidatedFakeGlassLayer),
    );

void main() {
  testWidgets(
    'grouped fake glass over a copy draws what reading the '
    'backdrop draws',
    (tester) async {
      useView(tester, const Size(260, 200));
      await tester.runAsync(precacheLiquidGlass);

      debugLiquidGlassReadsCopies = false;
      await tester.pumpWidget(_scene());
      await tester.pump();
      final reading = await boundaryPixels(tester, find.byKey(_key));
      expect(_glass(tester).debugDrewOverCopy, isFalse);

      debugLiquidGlassReadsCopies = true;
      debugGlassPolicy = const PlanPolicy(shaderBlurs: false);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_scene(shift: 0.3));
      await tester.pumpWidget(_scene());
      expect(_glass(tester).debugDrewOverCopy, isTrue);
      expect(
        tester.layers.whereType<BackdropFilterLayer>().where(
          (layer) => layer is! OpacitySeedLayer,
        ),
        isEmpty,
      );
      final copied = await boundaryPixels(tester, find.byKey(_key));
      // NEAR: a blur Impeller downsamples takes other taps over a copy than
      // over the whole backdrop; at 2 px of frost the two do not differ.
      expect(largestDifference(reading, copied), lessThanOrEqualTo(20));
    },
    skip: skipProperGlassTests,
    tags: 'macos_pixels',
  );

  testWidgets('fading grouped fake glass draws over a copy', (tester) async {
    debugLiquidGlassReadsCopies = true;
    await tester.pumpWidget(_scene(shift: 0.3, opacity: 0.5));
    await tester.pumpWidget(_scene(opacity: 0.5));
    expect(_glass(tester).debugDrewOverCopy, isTrue);
    expect(
      tester.layers.whereType<OpacitySeedLayer>().where(
        (layer) => layer.seeded,
      ),
      isEmpty,
    );
  });

  // A sheet at its middle detent stands a few percent smaller than its
  // layout, its glass with it.
  for (final scale in [0.964, 1.02]) {
    testWidgets('fake glass scaled by $scale draws over a copy', (
      tester,
    ) async {
      debugLiquidGlassReadsCopies = true;
      await tester.runAsync(precacheLiquidGlass);
      await tester.pumpWidget(_scene(shift: 0.3, scale: scale));
      await tester.pumpWidget(_scene(scale: scale));
      expect(_glass(tester).debugDrewOverCopy, isTrue);
    }, skip: skipProperGlassTests);
  }

  const dpr = 2.625;

  // How far the glass over a copy lies from the glass over the backdrop, with
  // [text] of the page at each of [places] device pixels to the right: the
  // largest difference, and the mean of the channels [within] that differ.
  Future<List<({int largest, double mean})>> apart(
    WidgetTester tester, {
    required double scale,
    required Widget text,
    required Iterable<double> places,
    bool Function(Offset pixel)? within,
  }) async {
    const view = Size(260 * dpr, 200 * dpr);
    useView(tester, view, pixelRatio: dpr);
    await tester.runAsync(precacheLiquidGlass);
    final found = <({int largest, double mean})>[];
    for (final place in places) {
      Widget scene({double shift = 0}) => _scene(
        shift: shift,
        scale: scale,
        text: Transform.translate(offset: Offset(place / dpr, 0), child: text),
      );
      Future<Uint8List> pixels() =>
          boundaryPixels(tester, find.byKey(_key), pixelRatio: dpr);

      debugLiquidGlassReadsCopies = false;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(scene());
      await tester.pump();
      final reading = await pixels();

      debugLiquidGlassReadsCopies = true;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(scene(shift: 0.3));
      await tester.pumpWidget(scene());
      expect(_glass(tester).debugDrewOverCopy, isTrue);
      final copied = await pixels();

      final width = view.width.ceil();
      var largest = 0;
      var sum = 0;
      var differing = 0;
      for (var i = 0; i < reading.length; i += 4) {
        final pixel = i ~/ 4;
        final at = Offset(pixel % width + 0.5, pixel ~/ width + 0.5);
        if (within != null && !within(at)) continue;
        for (var channel = i; channel < i + 3; channel++) {
          final difference = (reading[channel] - copied[channel]).abs();
          if (difference == 0) continue;
          largest = math.max(largest, difference);
          sum += difference;
          differing++;
        }
      }
      found.add((largest: largest, mean: sum / differing));
    }
    return found;
  }

  double averageOf(Iterable<num> values) =>
      values.fold<double>(0, (sum, value) => sum + value) / values.length;

  // Inside the glass: its outline mixes what it draws with the page.
  bool Function(Offset) inside(double scale) {
    final glass = Rect.fromCenter(
      center: _glassRect.center * dpr,
      width: _glassRect.width * scale * dpr,
      height: _glassRect.height * scale * dpr,
    );
    final shape = RRect.fromRectAndRadius(
      glass,
      Radius.circular(_radius * scale * dpr),
    ).deflate(3);
    return shape.contains;
  }

  // Blocks lie in a copy where they lie on the screen, so this holds the frost
  // itself, and Linux and Metal draw it alike. A frost 2 % wider is past the
  // limits at every scale, a copy a device pixel aside at one of them at least.
  for (final (scale, mean) in [(1.0, 3.8), (0.964, 3.63), (1.02, 3.18)]) {
    testWidgets(
      'frosted fake glass scaled by $scale over a quarter-size copy frosts '
      'blocks as reading the backdrop does',
      (tester) async {
        final found = await apart(
          tester,
          scale: scale,
          text: const SizedBox.expand(child: CustomPaint(painter: _Blocks())),
          places: [for (var i = 0; i < 8; i++) i / 2],
          within: inside(scale),
        );
        expect(
          found.map((place) => place.largest),
          everyElement(lessThanOrEqualTo(21)),
        );
        expect(
          averageOf(found.map((place) => place.mean)),
          lessThanOrEqualTo(mean),
        );
      },
      skip: skipProperGlassTests,
    );
  }

  // Impeller sets a letter on the quarter of a copy's pixel it falls on
  // ([CopyPlace.deviceToCopy]), so what one place of the letters shows hangs on
  // where they fall: 23 to 34 levels on Metal. Judged are places all over a
  // pixel of the copy, between the borders of its quarters, where the 32nd of
  // a pixel a copy in the frame lies aside ([ImpellerLayers.nestedOriginBias])
  // sends no letter to the next.
  for (final (scale, largest, mean) in [
    (1.0, 28, 4.6),
    (0.964, 30, 5.0),
    (1.02, 28, 4.5),
  ]) {
    testWidgets(
      'frosted fake glass scaled by $scale over a quarter-size copy stays near '
      'what reading the backdrop draws',
      (tester) async {
        final found = await apart(
          tester,
          scale: scale,
          text: const Center(child: Text(_words, style: _wordsStyle)),
          places: [for (var i = 0; i < 16; i++) (2 * i + 1) / 8],
        );
        expect(
          averageOf(found.map((place) => place.largest)),
          lessThanOrEqualTo(largest),
          reason:
              'NEAR: the shader frost (PlanPolicy.shaderFrost) of regular '
              "glass, inside it over the test font's white blocks, the "
              'hardest edges a frost meets; scaled down it is narrower, and '
              'meets them a level or two harder.',
        );
        expect(
          averageOf(found.map((place) => place.mean)),
          lessThanOrEqualTo(mean),
        );
      },
      skip: skipProperGlassTests,
      tags: 'macos_pixels',
    );
  }
}
