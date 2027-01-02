// Run with `flutter test --enable-impeller --enable-flutter-gpu`: the frost
// reads copies, which only Impeller draws.
//
// A frost of which a clip leaves a sliver, as the last of a row that scrolls
// out of a list, held at 4 x 4 or 8 x 8 device pixels a pixel: the pixels the
// clip's edges split reach past it by much of what shows.
@Tags(['composer'])
library;

import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/composer/glass_composer.dart';
import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';
import 'package:liquid_glass_renderer/src/plan/plan_result.dart';

import 'shared.dart';

const _view = Size(160, 200);

class const _Lines() extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final random = Random(0);
    Paint next() =>
        Paint()..color = Color(0xFF000000 | random.nextInt(0xFFFFFF));
    canvas.drawRect(Offset.zero & size, next());
    for (var y = 3.0; y < size.height; y += 11) {
      canvas.drawRect(Rect.fromLTWH(2, y, size.width - 4, 5), next());
    }
  }

  @override
  bool shouldRepaint(_Lines oldDelegate) => false;
}

Widget _scene(Rect clip, Rect frost) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      const Positioned.fill(
        child: RepaintBoundary(child: CustomPaint(painter: _Lines())),
      ),
      Positioned.fromRect(
        rect: clip,
        child: ClipRect(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fromRect(
                rect: frost.shift(-clip.topLeft),
                child: const LiquidGlassBackdropFilter(
                  effect: LiquidGlassFilterEffect.frost(sigma: 6),
                  child: SizedBox.expand(),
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
  setUp(() => debugLiquidGlassReadsCopies = true);
  tearDown(() {
    GlassComposer.debugOnPlan = null;
    debugGlassPolicy = const PlanPolicy();
  });

  for (final (name, dpr, share, clip, frost) in const [
    (
      'narrow',
      3.0,
      8,
      Rect.fromLTRB(59.7, 25.9, 69.4, 43.9),
      Rect.fromLTRB(50.4, 20.9, 78.7, 50.6),
    ),
    (
      'low',
      1.5,
      4,
      Rect.fromLTRB(25.5, 62.7, 119.1, 68.2),
      Rect.fromLTRB(47.5, 26, 94.1, 78),
    ),
  ]) {
    testWidgets(
      'a frost under a $name clip draws in the frame what its image holds',
      (
        tester,
      ) async {
        final view = CapturingView(
          tester,
          physicalSize: _view * dpr,
          devicePixelRatio: dpr,
        );
        GlassPlan? plan;
        GlassComposer.debugOnPlan = (_, next) => plan = next;
        Future<Uint8List> drawn(ReadForce source) async {
          debugGlassPolicy = PlanPolicy(forceSource: (_, _) => source);
          await tester.pumpWidget(
            View(
              key: ValueKey(source),
              view: view,
              child: _scene(clip, frost),
            ),
            wrapWithView: false,
          );
          return await view.bytes(tester);
        }

        final inFrame = await drawn(ReadForce.scene);
        expect(plan!.reads.single.layout.share, share);
        expect(
          largestDifference(inFrame, await drawn(ReadForce.image)),
          lessThanOrEqualTo(2),
        );
      },
      skip: skipProperGlassTests,
    );
  }
}
