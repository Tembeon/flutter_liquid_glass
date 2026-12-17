@Tags(['composer', 'macos_pixels'])
library;

import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/composer/glass_plan_site.dart';
import 'package:liquid_glass_renderer/src/ios27/ios27_looks.dart';
import 'package:liquid_glass_renderer/src/painting/glass_appearance.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

import 'shared.dart';

const _glass = Rect.fromLTWH(10, 10, 180, 180);
const _pixelRatio = 3.0;

// Rows of short white strokes, the marks of text, moved down by [shift]
// device pixels.
class _Text extends CustomPainter {
  const _Text(this.shift);

  final int shift;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF000000),
    );
    final random = Random(3);
    final paint = Paint()..color = const Color(0xCCFFFFFF);
    final down = shift / _pixelRatio;
    for (var y = -20.0; y < size.height; y += 9) {
      var x = random.nextDouble() * 6;
      while (x < size.width) {
        final width = 4 + random.nextDouble() * 26;
        canvas.drawRect(
          Rect.fromLTWH(
            x,
            y + down + random.nextDouble() * 2,
            width,
            2 + random.nextDouble() * 4,
          ),
          paint,
        );
        x += width + 3 + random.nextDouble() * 8;
      }
    }
  }

  @override
  bool shouldRepaint(_Text oldDelegate) => oldDelegate.shift != shift;
}

const _key = ValueKey('screen');

Widget _scene(int shift) => Directionality(
  textDirection: TextDirection.ltr,
  child: RepaintBoundary(
    key: _key,
    child: Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(child: CustomPaint(painter: _Text(shift))),
        ),
        Positioned.fill(
          child: RepaintBoundary(
            child: RawGlassLayer(
              settings: const GlassOptics.ios27Regular(),
              child: Stack(
                children: [
                  Positioned.fromRect(
                    rect: _glass,
                    child: const RawGlass(
                      shape: LiquidRoundedSuperellipse(radius: 34),
                      appearance: GlassAppearance(
                        colorModel: Ios27RegularLook(
                          brightness: Brightness.dark,
                        ),
                      ),
                      child: SizedBox.expand(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  ),
);

Future<RgbaImage> _shot(WidgetTester tester, int shift) async {
  await tester.pumpWidget(_scene(shift));
  await tester.pump();
  return boundaryImage(tester, find.byKey(_key), pixelRatio: _pixelRatio);
}

void main() {
  // NEAR: a level's cells lie on the screen's grid, so a page moving by parts
  // of a cell under the glass moves its blur along only as far as the tent
  // each cell averages by smooths the cells' grid. Over these rows of strokes
  // under a dark panel read from a copy at a quarter of its pixels, the face
  // after each of 24 steps of a device pixel lies from the first face moved
  // as far 0.6 channel levels on average, 3 at the 99th percentile and at
  // most 5; with tents of one stride it lay 1.8, 8 and 15 off, in a grid of
  // the coarse levels' cells.
  testWidgets(
    'text moving under a panel of glass by parts of a level cell moves '
    'its blur along',
    (tester) async {
      useView(
        tester,
        _glass.inflate(10).size * _pixelRatio,
        pixelRatio: _pixelRatio,
      );
      debugLiquidGlassReadsCopies = true;
      copyIntoImages();
      final still = await _shot(tester, 0);
      final place = glassLayerOf(tester).debugImageCopy!.place;
      expect(place.share, 4);
      expect(place.levels, isNotNull);
      const steps = 24;
      final inside = _glass.deflate(24);
      final left = (inside.left * _pixelRatio).round();
      final right = (inside.right * _pixelRatio).round();
      final top = (inside.top * _pixelRatio).round() + steps;
      final bottom = (inside.bottom * _pixelRatio).round();
      final apart = <int>[];
      for (var shift = 1; shift <= steps; shift++) {
        final moved = await _shot(tester, shift);
        for (var y = top; y < bottom; y++) {
          for (var x = left; x < right; x++) {
            apart.add(
              (moved.rgbaAt(x, y).r - still.rgbaAt(x, y - shift).r).abs(),
            );
          }
        }
      }
      apart.sort();
      expect(apart[(apart.length * 0.99).floor()], lessThanOrEqualTo(4));
      expect(apart.last, lessThanOrEqualTo(8));
    },
    skip: skipProperGlassTests,
  );
}
