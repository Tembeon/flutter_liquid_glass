import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/composer/composer_install.dart';
import 'package:liquid_glass_renderer/src/rendering/backdrop_filter_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_frames.dart';

import 'app_shader.dart';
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
  setUpAll(loadAppShader);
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
    return await boundaryImage(
      tester,
      find.byKey(_boundary),
      pixelRatio: ratio,
    );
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

  for (final fake in [false, true]) {
    final glass = fake ? 'fake glass' : 'glass';
    testWidgets(
      'an image of $glass beside other such glass holds its body',
      (
        tester,
      ) async {
        useView(tester, _view * 2, pixelRatio: 2);
        late LiquidGlassFrameReport report;
        void hear(LiquidGlassFrameReport heard) => report = heard;
        LiquidGlassFrameReports.addListener(hear);
        addTearDown(() => LiquidGlassFrameReports.removeListener(hear));
        Future<Uint8List> image({required bool beside}) async {
          await tester.pumpWidget(
            Directionality(
              textDirection: TextDirection.ltr,
              child: _page(
                height: _view.height,
                glass: [
                  if (beside) glassButton(20, 60, fake: fake),
                  Positioned.fill(
                    child: RepaintBoundary(
                      key: _boundary,
                      child: Stack(
                        children: [glassButton(120, 60, fake: fake)],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
          if (beside) expect(report.reads.single.glassCount, 2);
          return await boundaryPixels(
            tester,
            find.byKey(_boundary),
            pixelRatio: 2,
          );
        }

        final alone = await image(beside: false);
        final beside = await image(beside: true);
        expect(
          largestDifference(beside, alone),
          lessThanOrEqualTo(1),
        );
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
        'keeps a fill to the corners of its card, $how',
        (tester) async {
          if (!composer) {
            debugUninstallGlassComposer();
            addTearDown(installLiquidGlassComposer);
          }
          useView(tester, _view * 2, pixelRatio: 2);
          final controller = SnapshotController(allowSnapshotting: true);
          addTearDown(controller.dispose);
          const card = Rect.fromLTWH(20, 20, 200, 120);
          Future<RgbaImage> draw({required bool filled}) async {
            await tester.pumpWidget(
              snapshot(
                controller,
                glass: [
                  Positioned.fromRect(
                    rect: card,
                    child: ClipRRect(
                      borderRadius: const BorderRadius.all(Radius.circular(30)),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          const ClipRect(
                            child: ColoredBox(color: Color(0xFF4060A0)),
                          ),
                          if (filled)
                            const LiquidGlassBackdropFilter(
                              effect: LiquidGlassFilterEffect.colorMatrix([
                                1, 0, 0, 0, 40, //
                                0, 1, 0, 0, 40, //
                                0, 0, 1, 0, 40, //
                                0, 0, 0, 1, 0, //
                              ]),
                              child: SizedBox.expand(),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
            final image = await boundaryImage(
              tester,
              find.byKey(_boundary),
              pixelRatio: 2,
            );
            await tester.pumpWidget(const SizedBox());
            return image;
          }

          final bare = await draw(filled: false);
          final filled = await draw(filled: true);
          // The page begins 30 points in and 10 down.
          int lighter(Offset at) {
            final (x, y) = ((at.dx * 2).round(), (at.dy * 2).round());
            return filled.rgbaAt(x, y).b - bare.rgbaAt(x, y).b;
          }

          final inImage = card.shift(const Offset(30, 10));
          expect(lighter(inImage.center), closeTo(40, 1));
          for (final corner in [
            inImage.topLeft + const Offset(2, 2),
            inImage.topRight + const Offset(-2, 2),
            inImage.bottomLeft + const Offset(2, -2),
            inImage.bottomRight + const Offset(-2, -2),
          ]) {
            expect(lighter(corner), 0, reason: 'at $corner');
          }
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
                      appShader,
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

    Widget filter(LiquidGlassFilterEffect effect) => LiquidGlassBackdropFilter(
      effect: effect,
      child: const SizedBox.expand(),
    );
    const glass = LiquidGlassLayer(
      child: LiquidGlass(
        shape: LiquidRoundedSuperellipse(radius: 20),
        child: SizedBox.expand(),
      ),
    );
    final readers = <String, Widget Function()>{
      'glass': () => glass,
      'fake glass': () => const LiquidGlassTheme(
        data: LiquidGlassThemeData(
          fallback: LiquidGlassFallback.always,
          standIn: LiquidGlassStandIn.fake,
        ),
        child: glass,
      ),
      'a fill that lightens': () => filter(
        const LiquidGlassFilterEffect.colorMatrix([
          1, 0, 0, 0, 40, //
          0, 1, 0, 0, 40, //
          0, 0, 1, 0, 40, //
          0, 0, 0, 1, 0, //
        ]),
      ),
      'a frost': () => filter(const LiquidGlassFilterEffect.frost(sigma: 4)),
      "an app's shader": () => filter(
        LiquidGlassFilterEffect.shader(
          appShader,
          reach: 6,
          uniforms: const {
            'uShift': [4],
            'uTint': [0.1, 0, 0, 0],
          },
        ),
      ),
    };
    final places = <String, Widget Function(Widget reader)>{
      'a rounded clip': (reader) => ClipRRect(
        borderRadius: BorderRadius.circular(40),
        child: Stack(
          children: [
            // The clip that cuts nothing has the engine lose the one around it.
            const Positioned.fill(
              child: ClipRect(child: ColoredBox(color: Color(0xFFC04040))),
            ),
            Positioned.fill(child: reader),
          ],
        ),
      ),
      'a clip that saves a layer': (reader) => ClipRRect(
        borderRadius: BorderRadius.circular(40),
        clipBehavior: Clip.antiAliasWithSaveLayer,
        child: reader,
      ),
      'a fade': (reader) => Opacity(opacity: 0.6, child: reader),
    };

    for (final MapEntry(key: name, value: reader) in readers.entries) {
      for (final MapEntry(key: placeName, value: place) in places.entries) {
        testWidgets(
          'draws $name in $placeName as the page does',
          (tester) async {
            useView(tester, _view * 2, pixelRatio: 2);
            final controller = SnapshotController();
            addTearDown(controller.dispose);
            Future<List<int>> shown() async {
              await tester.pumpWidget(
                snapshot(
                  controller,
                  glass: [
                    Positioned(
                      left: 40,
                      top: 30,
                      width: 200,
                      height: 140,
                      child: place(
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 10, 0, 0),
                          child: reader(),
                        ),
                      ),
                    ),
                  ],
                ),
              );
              return await boundaryPixels(
                tester,
                find.byKey(_boundary),
                pixelRatio: 2,
              );
            }

            debugLiquidGlassReadsCopies = false;
            final page = await shown();

            await tester.pumpWidget(const SizedBox());
            debugLiquidGlassReadsCopies = true;
            controller.allowSnapshotting = true;
            final atOnce = await shown();
            expect(largestDifference(atOnce, page), lessThanOrEqualTo(3));

            await tester.pumpWidget(const SizedBox());
            controller.allowSnapshotting = false;
            final copies = await shown();
            controller.allowSnapshotting = true;
            final afterCopies = await shown();
            expect(largestDifference(afterCopies, page), lessThanOrEqualTo(3));

            controller.allowSnapshotting = false;
            final back = await shown();
            expect(largestDifference(back, copies), lessThanOrEqualTo(1));
          },
          skip: skipProperGlassTests,
          tags: 'composer',
        );
      }
    }
  });
}
