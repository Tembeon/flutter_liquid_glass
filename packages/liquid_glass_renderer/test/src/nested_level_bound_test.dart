// Run with `flutter test --enable-impeller --enable-flutter-gpu`: glass over a
// copy is drawn by a runtime effect, which only Impeller draws. Without them
// the drawing test returns early.
@Tags(['composer'])
library;

import 'dart:ui' as ui;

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

// 1082 device rows, off the grid of a copy that holds 4 x 4 of them, as an
// iPhone 16 Pro's 2622.
const _physicalSize = Size(780, 1082);

// Keeps the image of every scene the view is given.
class _CapturingView extends TestFlutterView {
  _CapturingView(WidgetTester tester)
    : super(
        view: tester.view,
        platformDispatcher: tester.platformDispatcher,
        display: tester.view.display,
      ) {
    physicalSize = _physicalSize;
    devicePixelRatio = 3;
  }

  ui.Image? last;

  @override
  void render(ui.Scene scene, {Size? size}) {
    last?.dispose();
    last = scene.toImageSync(
      _physicalSize.width.toInt(),
      _physicalSize.height.toInt(),
    );
  }

  Future<Uint8List> bytes(WidgetTester tester) async {
    final data = (await tester.runAsync(last!.toByteData))!;
    return data.buffer.asUint8List();
  }
}

Widget _glass(Rect rect, double frost) => Positioned.fill(
  child: RepaintBoundary(
    child: RawGlassLayer(
      settings: const GlassOptics.ios27Regular().copyWith(blur: frost),
      child: Stack(
        children: [
          Positioned.fromRect(
            rect: rect,
            child: const RawGlass(
              shape: LiquidRoundedSuperellipse(radius: 24),
              child: SizedBox.expand(),
            ),
          ),
        ],
      ),
    ),
  ),
);

// A bar from [top] down near the screen's bottom, and a sheet over it.
Widget _scene(_CapturingView view, double top, {required double shift}) => View(
  view: view,
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: const [Color(0xFF1E3A8A), Color(0xFFF59E0B)],
                  begin: Alignment(-1 + shift, -1),
                  end: Alignment.bottomRight,
                ),
              ),
            ),
          ),
        ),
        for (var row = 0; row < 13; row++)
          Positioned(
            left: 12,
            top: 10.0 + row * 28,
            child: const Text(
              'WWWW iiii MMMM',
              style: TextStyle(fontSize: 18, color: Color(0xFFFFFFFF)),
            ),
          ),
        _glass(Rect.fromLTRB(0, top, 260, 352), 4),
        _glass(const Rect.fromLTRB(8, 150, 252, 352), 20),
      ],
    ),
  ),
);

void main() {
  setUp(() => debugLiquidGlassReadsCopies = true);
  tearDown(() {
    GlassComposer.debugOnPlan = null;
    debugGlassPolicy = const PlanPolicy();
  });

  // The sheet's copy holds 4 x 4 device pixels a pixel and ends at the
  // screen's bottom, half a pixel of it off its grid. The bar's levels hang
  // past it by 29.6 % to 30 % of what it keeps of the bar, as the bar moves
  // up: just under Impeller's bound, a hair over it as Impeller weighs the
  // copy drawn in the frame, and under it in an image of the copy. Over a
  // budget of six passes the sheet reads an image and the bar stays in its
  // copy, as at rest in a gallery's sheet over a tab bar.
  testWidgets('glass whose levels hang past a coarse copy draws the same from '
      'an image of the copy as in the frame', (tester) async {
    final view = _CapturingView(tester);
    GlassPlan? plan;
    GlassComposer.debugOnPlan = (_, next) => plan = next;

    Future<Uint8List> drawn(double top, {required bool image}) async {
      debugGlassPolicy = PlanPolicy(maxPasses: image ? 6 : 64);
      await tester.pumpWidget(
        View(view: view, child: const SizedBox()),
        wrapWithView: false,
      );
      await tester.pumpWidget(
        _scene(view, top, shift: 0.3),
        wrapWithView: false,
      );
      await tester.pumpWidget(_scene(view, top, shift: 0), wrapWithView: false);
      final sheet = plan!.reads.singleWhere((read) => read.nested.isNotEmpty);
      final bar = sheet.nested.single;
      expect(sheet.layout.share, 4);
      expect(bar.layout.share, 4);
      expect(bar.source, isA<SceneRead>());
      expect(sheet.source, image ? isA<ImageRead>() : isA<SceneRead>());
      return view.bytes(tester);
    }

    for (var top = 252.0; top <= 259; top += 0.5) {
      final image = await drawn(top, image: true);
      final inFrame = await drawn(top, image: false);
      expect(
        largestDifference(image, inFrame),
        lessThanOrEqualTo(2),
        reason: 'bar from $top',
      );
    }
  }, skip: skipProperGlassTests);
}
