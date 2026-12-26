// Run with `flutter test --enable-impeller --enable-flutter-gpu`: glass over a
// copy is drawn by a runtime effect, which only Impeller draws. Without them
// the test skips.
@Tags(['composer'])
library;

import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/composer/glass_composer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/plan/plan_result.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

import 'shared.dart';
import 'submitted_scene_binding.dart';

Widget _glass(Rect rect, {bool fake = false, int shapes = 1}) =>
    Positioned.fromRect(
      rect: rect,
      child: RawGlassLayer(
        settings: const GlassOptics.ios27Regular(sliderPosition: 0),
        fake: fake,
        child: Row(
          spacing: 10,
          children: [
            for (var i = 0; i < shapes; i++)
              const Expanded(
                child: RawGlass(
                  shape: LiquidRoundedSuperellipse(radius: 14),
                  child: SizedBox.expand(),
                ),
              ),
          ],
        ),
      ),
    );

class _Rows extends CustomPainter {
  const _Rows();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(const Color(0xFF70F010), BlendMode.src);
    for (var row = 0; row < size.height / 11; row++) {
      canvas.drawRect(
        Rect.fromLTWH(0, row * 11.0, size.width, 5),
        Paint()..color = Color(0xFF000000 | (row * 0x3A7F51 & 0xFFFFFF)),
      );
    }
  }

  @override
  bool shouldRepaint(_Rows oldDelegate) => false;
}

// Two pills under round glass, and a bar over a video beside them.
Widget _scene({required double shift}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      const Positioned.fill(
        child: RepaintBoundary(child: CustomPaint(painter: _Rows())),
      ),
      const Positioned(
        left: 70,
        top: 5,
        width: 60,
        height: 72,
        child: Texture(textureId: 3),
      ),
      _glass(Rect.fromLTWH(3 + shift, 12 - shift, 30, 63), shapes: 2),
      _glass(const Rect.fromLTWH(49, 87, 100, 27)),
      _glass(const Rect.fromLTWH(10, 5, 34, 30), fake: true),
    ],
  ),
);

void main() {
  final binding = SubmittedSceneBinding();
  setUp(() => debugLiquidGlassReadsCopies = true);
  tearDown(() => GlassComposer.debugOnPlan = null);

  testWidgets('glass that shares a read with glass over a texture keeps its '
      'fill under other glass', (tester) async {
    binding.captureView(tester, const Size(420, 330), devicePixelRatio: 2.625);
    GlassPlan? plan;
    GlassComposer.debugOnPlan = (_, next) => plan = next;
    Future<Uint8List> shot() =>
        binding.bytesOf(tester, () => tester.pumpWidget(_scene(shift: 0)));

    final anew = await shot();
    await tester.pumpWidget(const SizedBox());

    // Both change in step as they come, and may share.
    await tester.pumpWidget(_scene(shift: 3));
    final moved = await shot();
    expect(largestDifference(anew, moved), lessThanOrEqualTo(8));

    // The round glass holds the pills from their image.
    final top = plan!.reads.singleWhere((read) => read.nested.isNotEmpty);
    expect(top.nested.single.source, isA<ImageRead>());
    expect(top.nested.single.overTexture, isEmpty);
  }, skip: skipProperGlassTests);
}
