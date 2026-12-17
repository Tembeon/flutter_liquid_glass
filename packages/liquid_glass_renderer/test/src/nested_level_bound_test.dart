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

// 1082 device rows, off the grid of a copy that holds 4 x 4 of them, as an
// iPhone 16 Pro's 2622.
const _physicalSize = Size(780, 1082);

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

// A bar from [top] down near the screen's bottom, blurring by [barFrost],
// and a sheet over it.
Widget _scene(
  CapturingView view,
  double top, {
  required double shift,
  required double barFrost,
}) => View(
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
        _glass(Rect.fromLTRB(0, top, 260, 352), barFrost),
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
    await _expectImageAsFrame(
      tester,
      barFrost: 4,
      barShare: 4,
      tops: [for (var top = 252.0; top <= 259; top += 0.5) top],
    );
  }, skip: skipProperGlassTests);

  // The bar blurs by 2 points from a copy of 2 x 2 device pixels a pixel,
  // finer than the sheet's, and is drawn at those pixels and halved into
  // the sheet's copy. As wide as that copy, it reaches twice as far before
  // it is halved: an image of the copy no larger than the copy cut it
  // there, and the bar read half of what it held, 78 levels off.
  testWidgets('glass held at finer pixels than a coarse copy draws the same '
      'from an image of the copy as in the frame', (tester) async {
    await _expectImageAsFrame(
      tester,
      barFrost: 2,
      barShare: 2,
      tops: const [252, 254, 256],
    );
  }, skip: skipProperGlassTests);
}

// Expects the bar from each of [tops] to look the same whether the sheet
// reads an image of its copy or the copy in the frame.
Future<void> _expectImageAsFrame(
  WidgetTester tester, {
  required double barFrost,
  required int barShare,
  required List<double> tops,
}) async {
  final view = CapturingView(
    tester,
    physicalSize: _physicalSize,
    devicePixelRatio: 3,
  );
  GlassPlan? plan;
  GlassComposer.debugOnPlan = (_, next) => plan = next;

  Future<Uint8List> drawn(double top, {required bool image}) async {
    debugGlassPolicy = PlanPolicy(maxPasses: image ? 6 : 64);
    await tester.pumpWidget(
      View(view: view, child: const SizedBox()),
      wrapWithView: false,
    );
    await tester.pumpWidget(
      _scene(view, top, shift: 0.3, barFrost: barFrost),
      wrapWithView: false,
    );
    await tester.pumpWidget(
      _scene(view, top, shift: 0, barFrost: barFrost),
      wrapWithView: false,
    );
    final sheet = plan!.reads.singleWhere((read) => read.nested.isNotEmpty);
    final bar = sheet.nested.single;
    expect(sheet.layout.share, 4);
    expect(bar.layout.share, barShare);
    expect(bar.source, isA<SceneRead>());
    expect(sheet.source, image ? isA<ImageRead>() : isA<SceneRead>());
    return view.bytes(tester);
  }

  for (final top in tops) {
    final image = await drawn(top, image: true);
    final inFrame = await drawn(top, image: false);
    expect(
      largestDifference(image, inFrame),
      lessThanOrEqualTo(2),
      reason: 'bar from $top',
    );
  }
}
