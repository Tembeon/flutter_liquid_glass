// Run with `flutter test --enable-impeller --enable-flutter-gpu`: the frost
// reads copies, which only Impeller draws.
//
// A narrow frost over a copy at the screen's pixels reads a few taps, mirrored
// from pixel to pixel. A frost that moves holds an image of more than it
// shows, which starts elsewhere than the copy the frame draws: both mirror
// the taps over the same cells of the screen.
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
const _dpr = 1.5;

class const _Tiles() extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final random = Random(3);
    for (var y = 0.0; y < size.height; y += 7) {
      for (var x = 0.0; x < size.width; x += 7) {
        canvas.drawRect(
          Rect.fromLTWH(x, y, 7, 7),
          Paint()..color = Color(0xFF000000 | random.nextInt(0xFFFFFF)),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Tiles oldDelegate) => false;
}

Widget _scene(Offset device) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      const Positioned.fill(
        child: RepaintBoundary(child: CustomPaint(painter: _Tiles())),
      ),
      Positioned(
        left: device.dx / _dpr,
        top: device.dy / _dpr,
        width: 60,
        height: 40,
        child: const LiquidGlassBackdropFilter(
          effect: LiquidGlassFilterEffect.frost(sigma: 2),
          child: SizedBox.expand(),
        ),
      ),
    ],
  ),
);

void main() {
  setUp(() => debugLiquidGlassReadsCopies = true);
  tearDown(() => GlassComposer.debugOnPlan = null);

  testWidgets('a frost that moves shows the same from its image as in the '
      'frame', (tester) async {
    final view = CapturingView(
      tester,
      physicalSize: _view * _dpr,
      devicePixelRatio: _dpr,
    );
    late GlassPlan plan;
    GlassComposer.debugOnPlan = (_, next) => plan = next;
    Offset at(int frame) => Offset(60.0 + frame, 90.0 - frame * 2 - frame ~/ 2);

    // The pixels of each frame where [source] serves them all.
    Future<List<Uint8List>> drawn(ReadForce source) async {
      debugGlassPolicy = PlanPolicy(
        imagePasses: 0.5,
        forceSource: (_, _) => source,
      );
      final frames = <Uint8List>[];
      for (var frame = 0; frame < 12; frame++) {
        await tester.pumpWidget(
          View(key: ValueKey(source), view: view, child: _scene(at(frame))),
          duration: const Duration(milliseconds: 16),
          wrapWithView: false,
        );
        final layout = plan.reads.single.layout;
        expect(layout.share, 1);
        expect(layout.bakedFrost, 0);
        frames.add(await view.bytes(tester));
      }
      return frames;
    }

    final images = await drawn(ReadForce.image);
    final scenes = await drawn(ReadForce.scene);
    expect(
      [
        for (final (frame, image) in images.indexed)
          largestDifference(image, scenes[frame]),
      ],
      everyElement(lessThanOrEqualTo(1)),
    );
  }, skip: skipProperGlassTests);
}
