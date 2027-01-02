// Run with `flutter test --enable-impeller --enable-flutter-gpu`: the glass
// reads copies, which only Impeller draws.
//
// Glass most of whose shape lies past an edge of the screen bends what lies
// past it into view. There is nothing there: a copy ends at the screen and the
// glass mirrors what lies before the edge, and so does glass that reads its
// backdrop.
@Tags(['composer'])
library;

import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/composer/glass_composer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_shape.dart';
import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';
import 'package:liquid_glass_renderer/src/plan/plan_result.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

import 'shared.dart';

const _view = Size(160, 200);
const _dpr = 2.625;

class const _Tiles() extends CustomPainter {
  static const _side = 7.0;

  @override
  void paint(Canvas canvas, Size size) {
    for (var y = 0; y * _side < size.height; y++) {
      for (var x = 0; x * _side < size.width; x++) {
        canvas.drawRect(
          Rect.fromLTWH(x * _side, y * _side, _side, _side),
          Paint()
            ..color = Color(
              0xFF000000 | ((x * 7919 + y * 104729) * 2654435) & 0xFFFFFF,
            ),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Tiles oldDelegate) => false;
}

Widget _scene(Rect glass, {double scale = 1, double? blur = 0}) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          const Positioned.fill(
            child: RepaintBoundary(child: CustomPaint(painter: _Tiles())),
          ),
          Positioned.fromRect(
            rect: glass,
            child: Transform.scale(
              scale: scale,
              child: RawGlassLayer(
                settings: GlassOptics.ios27Regular(blur: blur),
                child: const RawGlass(
                  shape: LiquidRoundedSuperellipse(radius: 20),
                  child: SizedBox.expand(),
                ),
              ),
            ),
          ),
        ],
      ),
    );

void main() {
  for (final (name, glass, scale) in const [
    ('the right edge', Rect.fromLTWH(140, 60, 90, 60), 1.0),
    ('the left edge', Rect.fromLTWH(-70, 60, 90, 60), 1.0),
    ('the top', Rect.fromLTWH(30, -45, 90, 60), 1.0),
    ('the bottom', Rect.fromLTWH(30, 185, 90, 60), 1.0),
    ('the bottom, scaled', Rect.fromLTWH(30, 185, 90, 60), 1.2),
  ]) {
    testWidgets('unblurred glass past $name shows the same over a copy as over '
        'its backdrop', (tester) async {
      final view = CapturingView(
        tester,
        physicalSize: _view * _dpr,
        devicePixelRatio: _dpr,
      );
      Future<Uint8List> drawn({required bool copies}) async {
        debugLiquidGlassReadsCopies = copies;
        await tester.pumpWidget(
          View(
            key: ValueKey(copies),
            view: view,
            child: _scene(glass, scale: scale),
          ),
          wrapWithView: false,
        );
        return await view.bytes(tester);
      }

      expect(
        largestDifference(
          await drawn(copies: true),
          await drawn(copies: false),
        ),
        lessThanOrEqualTo(3),
      );
    }, skip: skipProperGlassTests);
  }

  // Wide enough of the screen's pixels that its copy holds 2 x 2 of them a
  // pixel, half of one of which the last column reads past.
  for (final (name, glass) in const [
    ('past the right edge', Rect.fromLTWH(100, 60, 90, 60)),
    ('up to the right edge', Rect.fromLTWH(70, 60, 90, 60)),
    ('past the bottom', Rect.fromLTWH(30, 170, 90, 60)),
  ]) {
    testWidgets('glass $name shows the same in the frame as from an image, to '
        'the last pixel of the screen', (tester) async {
      debugLiquidGlassReadsCopies = true;
      late GlassPlan plan;
      GlassComposer.debugOnPlan = (_, next) => plan = next;
      addTearDown(() => GlassComposer.debugOnPlan = null);
      final view = CapturingView(
        tester,
        physicalSize: _view * 3,
        devicePixelRatio: 3,
      );
      Future<Uint8List> drawn(ReadForce source) async {
        debugGlassPolicy = PlanPolicy(forceSource: (_, _) => source);
        await tester.pumpWidget(
          View(
            key: ValueKey(source),
            view: view,
            child: _scene(glass, blur: null),
          ),
          wrapWithView: false,
        );
        expect(plan.reads.single.layout.share, 2);
        return await view.bytes(tester);
      }

      expect(
        largestDifference(
          await drawn(ReadForce.scene),
          await drawn(ReadForce.image),
        ),
        lessThanOrEqualTo(4),
      );
    }, skip: skipProperGlassTests);
  }
}
