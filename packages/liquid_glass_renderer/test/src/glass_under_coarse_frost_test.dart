// Run with `flutter test --enable-impeller --enable-flutter-gpu`: the copies
// are drawn as Impeller draws them.
@Tags(['composer'])
library;

import 'dart:typed_data';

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

const _view = Size(160, 200);

class _Rows extends CustomPainter {
  const _Rows();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFD0C0A0),
    );
    for (var y = 0.0; y < size.height; y += 12) {
      canvas.drawRect(
        Rect.fromLTWH(0, y, size.width, 5),
        Paint()..color = const Color(0xFF502838),
      );
    }
  }

  @override
  bool shouldRepaint(_Rows old) => false;
}

// [glass] that blurs from its levels under [frost], which holds it in a copy
// of 8 x 8 device pixels a pixel.
Widget _scene(Rect glass, Rect frost) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      const Positioned.fill(
        child: RepaintBoundary(child: CustomPaint(painter: _Rows())),
      ),
      Positioned.fromRect(
        rect: glass,
        child: RepaintBoundary(
          child: RawGlassLayer(
            settings: const GlassOptics.ios27Regular().copyWith(blur: 3),
            child: const RawGlass(
              shape: LiquidRoundedSuperellipse(radius: 14),
              child: SizedBox.expand(),
            ),
          ),
        ),
      ),
      Positioned.fromRect(
        rect: frost,
        child: const LiquidGlassBackdropFilter(
          effect: LiquidGlassFilterEffect.frost(sigma: 7),
          child: SizedBox.expand(),
        ),
      ),
    ],
  ),
);

const _narrow = Rect.fromLTRB(40, 160, 100, 200);
const _wide = Rect.fromLTRB(0, 160, 160, 200);

void main() {
  setUp(() => debugLiquidGlassReadsCopies = true);
  tearDown(() => GlassComposer.debugOnPlan = null);

  // The glass is drawn at its own pixels, 2 x 2 of the screen's, and halved
  // twice into the frost's copy. The layers that halved it ended at the
  // screen's bottom and cut off the rows of its levels, which lie past it:
  // the glass showed as another color under all of the frost.
  for (final (name, glass, frost) in const [
    ('past the screen', Rect.fromLTRB(-40, 110, 200, 240), _narrow),
    ('past the screen under a bar', Rect.fromLTRB(-40, 110, 200, 240), _wide),
    ('that ends above it', Rect.fromLTRB(-40, 110, 200, 180), _narrow),
    ('that ends in it', Rect.fromLTRB(20, 140, 140, 190), _narrow),
    // Its rim lies in the copy's last pixels, which the frost repeats: shaded
    // once for each of them, the image stood up to 22 levels off.
    ('that ends with it', Rect.fromLTRB(20, 140, 140, 200), _narrow),
    ('that ends with it under a bar', Rect.fromLTRB(-40, 110, 200, 200), _wide),
    ('that ends a point short', Rect.fromLTRB(20, 140, 140, 199), _narrow),
  ]) {
    testWidgets('glass $name shows through a coarse frost along the bottom of '
        'the screen in the frame as in an image', (tester) async {
      final view = CapturingView(
        tester,
        physicalSize: _view * 3,
        devicePixelRatio: 3,
      );
      late GlassPlan plan;
      GlassComposer.debugOnPlan = (_, next) => plan = next;

      Future<Uint8List> drawn(ReadForce source) async {
        debugGlassPolicy = PlanPolicy(forceSource: (_, _) => source);
        await tester.pumpWidget(
          View(
            key: ValueKey(source),
            view: view,
            child: _scene(glass, frost),
          ),
          wrapWithView: false,
        );
        expect(plan.reads, hasLength(2));
        expect(plan.reads.first.layout.levels, isNotNull);
        expect(plan.reads.last.layout.share, 8);
        return await view.bytes(tester);
      }

      final inFrame = await drawn(ReadForce.scene);
      final image = await drawn(ReadForce.image);
      expect(largestDifference(inFrame, image), lessThan(6));
    }, skip: skipProperGlassTests);
  }
}
