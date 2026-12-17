// Run with `flutter test --enable-impeller --enable-flutter-gpu`: glass over a
// copy is drawn by a runtime effect, which only Impeller draws. Without them
// the drawing test returns early.
@Tags(['composer'])
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/composer/glass_composer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';
import 'package:liquid_glass_renderer/src/plan/plan_result.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

import 'shared.dart';
import 'submitted_scene_binding.dart';

const _physicalSize = Size(780, 1082);

// The sheet's glass, and the clip it is drawn under.
const _sheet = Rect.fromLTRB(8, 150, 252, 352);

// A white page with a blue band just above the sheet and rows of text, the
// sheet's glass blurring by 20 under a clip of its own bounds.
Widget _scene() => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      const Positioned.fill(
        child: RepaintBoundary(child: ColoredBox(color: Color(0xFFFFFFFF))),
      ),
      const Positioned(
        left: 0,
        top: 100,
        right: 0,
        height: 46,
        child: RepaintBoundary(child: ColoredBox(color: Color(0xFF0050FF))),
      ),
      for (var row = 0; row < 7; row++)
        Positioned(
          left: 12,
          top: 160.0 + row * 28,
          child: const Text(
            'WWWW iiii MMMM',
            style: TextStyle(fontSize: 18, color: Color(0xFF111111)),
          ),
        ),
      Positioned.fromRect(
        rect: _sheet,
        child: RepaintBoundary(
          child: ClipRect(
            child: RawGlassLayer(
              settings: const GlassOptics.ios27Regular().copyWith(blur: 20),
              child: const RawGlass(
                shape: LiquidRoundedSuperellipse(radius: 24),
                child: SizedBox.expand(),
              ),
            ),
          ),
        ),
      ),
    ],
  ),
);

void main() => runClippedImageReadTests(SubmittedSceneBinding());

/// Shared host/device workload.
void runClippedImageReadTests(SubmittedSceneCapture binding) {
  setUp(() => debugLiquidGlassReadsCopies = true);
  tearDown(() {
    GlassComposer.debugOnPlan = null;
    debugGlassPolicy = const PlanPolicy();
  });

  // The sheet's copy at 4 x 4 device pixels a pixel starts inside the clip in
  // the frame, and its glass reads what lies past the clip mirrored at it.
  // An image of the copy held the blue band past the clip, and the sheet
  // showed it at its top from the image alone.
  testWidgets('glass under a clip tighter than what it reads draws the same '
      'from an image of its copy as in the frame', (tester) async {
    binding.captureView(tester, _physicalSize, devicePixelRatio: 3);
    GlassPlan? plan;
    GlassComposer.debugOnPlan = (_, next) => plan = next;

    Future<Uint8List> drawn(ReadForce force) async {
      debugGlassPolicy = PlanPolicy(forceSource: (_, _) => force);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_scene());
      final bytes = await binding.bytesOf(tester, () async {
        binding.scheduleFrame();
        await tester.pump();
      });
      final read = plan!.reads.single;
      expect(read.layout.share, 4);
      expect(read.footprint.top, lessThan(_sheet.top - 20));
      expect(read.layout.layerRect.top, greaterThan(_sheet.top - 1));
      expect(
        read.source,
        force == ReadForce.image ? isA<ImageRead>() : isA<SceneRead>(),
      );
      return bytes;
    }

    final image = await drawn(ReadForce.image);
    final inFrame = await drawn(ReadForce.scene);
    expect(largestDifference(image, inFrame), lessThanOrEqualTo(2));
  }, skip: skipProperGlassTests);
}
