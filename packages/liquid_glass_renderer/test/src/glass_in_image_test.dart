import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/composer/composer_install.dart';
import 'package:liquid_glass_renderer/src/rendering/backdrop_filter_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_frames.dart';
import 'package:liquid_glass_renderer/src/rendering/shader_programs.dart';
import 'package:liquid_glass_renderer/src/rendering/shaders.dart';

import 'shared.dart';

const _view = Size(300, 200);
const _boundary = Key('boundary');

Widget _page({required double height, List<Widget> glass = const []}) => Stack(
  children: [
    for (var row = 0; row * 20 < height; row++)
      Positioned(
        left: 0,
        right: 0,
        top: row * 20,
        height: 20,
        child: ColoredBox(
          color: row.isEven ? const Color(0xFF204080) : const Color(0xFFF0C040),
        ),
      ),
    ...glass,
  ],
);

void main() {
  setUp(() {
    debugLiquidGlassReadsCopies = true;
    // As an app takes one.
    debugPlansImagesAsFrames = false;
  });
  tearDown(() => debugPlansImagesAsFrames = true);

  // The page and its glass at [place] of a screen of [screenRatio], in an
  // image at [ratio].
  Future<RgbaImage> imageOf(
    WidgetTester tester, {
    required Offset place,
    required double screenRatio,
    required double ratio,
  }) async {
    useView(
      tester,
      const Size(400, 300) * screenRatio,
      pixelRatio: screenRatio,
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            Positioned(
              left: place.dx,
              top: place.dy,
              width: _view.width,
              height: _view.height,
              child: RepaintBoundary(
                key: _boundary,
                child: _page(
                  height: _view.height,
                  glass: [glassButton(50, 50), glassButton(150, 105)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pump();
    return boundaryImage(tester, find.byKey(_boundary), pixelRatio: ratio);
  }

  // Edges lie on other pixels in a scaled image, so a few part far.
  double farApart(RgbaImage a, RgbaImage b) {
    var far = 0;
    for (var i = 0; i < a.bytes.length; i++) {
      if ((a.bytes[i] - b.bytes[i]).abs() > 48) far++;
    }
    return far / a.bytes.length;
  }

  for (final (screenRatio, ratio) in [(3.0, 1.0), (1.0, 3.0), (2.0, 3.0)]) {
    testWidgets(
      'an image at $ratio of part of a screen at $screenRatio holds '
      'its glass where it lies',
      (tester) async {
        final right = await imageOf(
          tester,
          place: Offset.zero,
          screenRatio: ratio,
          ratio: ratio,
        );
        for (final place in const [Offset.zero, Offset(60, 40)]) {
          final image = await imageOf(
            tester,
            place: place,
            screenRatio: screenRatio,
            ratio: ratio,
          );
          expect(farApart(image, right), lessThan(0.002), reason: '$place');
        }
      },
      skip: skipProperGlassTests,
      tags: 'composer',
    );
  }

  testWidgets('an image of glass that reads its own backdrop says once that '
      'it lies elsewhere', (tester) async {
    debugLiquidGlassReadsCopies = false;
    // Another test may have had it said already.
    GlassFrames.debugWarnedImage = false;
    final said = <String?>[];
    final print = debugPrint;
    debugPrint = (message, {wrapWidth}) => said.add(message);
    addTearDown(() => debugPrint = print);
    for (var i = 0; i < 2; i++) {
      await imageOf(tester, place: Offset.zero, screenRatio: 1, ratio: 1);
    }
    debugPrint = print;
    expect(said, [contains('installLiquidGlassComposer')]);
  }, skip: skipProperGlassTests);

  group('a page drawn as a SnapshotWidget', () {
    Widget snapshot(
      SnapshotController controller, {
      required List<Widget> glass,
    }) => Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(
        key: _boundary,
        child: Padding(
          padding: const EdgeInsets.only(left: 30, top: 10),
          child: SnapshotWidget(
            controller: controller,
            mode: SnapshotMode.permissive,
            child: _page(height: _view.height, glass: glass),
          ),
        ),
      ),
    );

    for (final composer in [true, false]) {
      final how = composer ? 'with the composer' : 'without the composer';

      testWidgets(
        'holds its glass, $how',
        (tester) async {
          if (!composer) {
            debugUninstallGlassComposer();
            addTearDown(installLiquidGlassComposer);
          }
          useView(tester, _view * 2, pixelRatio: 2);
          final controller = SnapshotController(allowSnapshotting: true);
          addTearDown(controller.dispose);
          final glass = [glassButton(40, 30), glassButton(80, 60)];
          await tester.pumpWidget(snapshot(controller, glass: glass));
          final drawn = await boundaryPixels(
            tester,
            find.byKey(_boundary),
            pixelRatio: 2,
          );
          await tester.pumpWidget(const SizedBox());
          debugLiquidGlassReadsCopies = false;
          controller.allowSnapshotting = false;
          await tester.pumpWidget(snapshot(controller, glass: glass));
          final wanted = await boundaryPixels(
            tester,
            find.byKey(_boundary),
            pixelRatio: 2,
          );
          expect(largestDifference(drawn, wanted), lessThanOrEqualTo(2));
        },
        skip: skipProperGlassTests,
        tags: composer ? 'composer' : null,
      );

      testWidgets(
        "draws an app's shader filter where it lies in it, $how",
        (
          tester,
        ) async {
          if (!composer) {
            debugUninstallGlassComposer();
            addTearDown(installLiquidGlassComposer);
          }
          useView(tester, _view * 2, pixelRatio: 2);
          final controller = SnapshotController(allowSnapshotting: true);
          addTearDown(controller.dispose);
          await tester.pumpWidget(
            snapshot(
              controller,
              glass: [
                Positioned(
                  left: 40,
                  top: 30,
                  width: 80,
                  height: 40,
                  child: LiquidGlassBackdropFilter(
                    effect: LiquidGlassFilterEffect.shader(
                      GlassShaderPrograms.cached(
                        ShaderProgram.backdropFrost.key,
                      )!,
                      reach: 6,
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
              ],
            ),
          );
          expect(tester.takeException(), isNull);
          expect(
            tester.allRenderObjects
                .whereType<LiquidGlassBackdropFilterHost>()
                .toSet()
                .single
                .backdropFilterLayer!
                .shaderRect,
            const Rect.fromLTWH(80, 60, 160, 80),
          );
        },
        skip: skipProperGlassTests,
        tags: composer ? 'composer' : null,
      );
    }
  });
}
