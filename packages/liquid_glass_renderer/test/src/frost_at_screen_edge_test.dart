// Run with `flutter test --enable-impeller --enable-flutter-gpu`: the copies
// are drawn as Impeller draws them.
@Tags(['composer'])
library;

import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/rendering.dart';
import 'package:liquid_glass_renderer/src/composer/glass_composer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';
import 'package:liquid_glass_renderer/src/plan/read_layout.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

import 'hosted_band.dart';
import 'shared.dart';

// How far the frost reaches in from the screen's edge, in logical pixels.
const _deep = 60.0;

// Stripes across the way to the screen's edge, light and dark: a frost blurs
// them to one color, and shows them where it does not cover the page.
class _Stripes extends CustomPainter {
  const _Stripes(this.along);

  final Axis along;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFD0C0A0),
    );
    final dark = Paint()..color = const Color(0xFF502838);
    final length = along == Axis.vertical ? size.height : size.width;
    for (var at = 0.0; at < length; at += 12) {
      canvas.drawRect(
        along == Axis.vertical
            ? Rect.fromLTWH(0, at, size.width, 5)
            : Rect.fromLTWH(at, 0, 5, size.height),
        dark,
      );
    }
  }

  @override
  bool shouldRepaint(_Stripes old) => old.along != along;
}

// A scroll edge along the top, whose rows blur from the levels beside its
// copy.
const _band = LiquidGlassFrostBand.hard(
  sigma: 4,
  edge: AxisDirection.up,
  fadeColor: Color(0x20FFFFFF),
  lineColor: Color(0x1A000000),
  saturation: 1.25,
  lighten: 0.03,
  frostStart: 0.6,
  frostFloor: 0.3,
);

void main() {
  late ReadLayout layout;
  setUp(() {
    debugLiquidGlassReadsCopies = true;
    GlassComposer.debugOnPlan = (_, plan) => layout = plan.reads.single.layout;
  });
  tearDown(() => GlassComposer.debugOnPlan = null);

  Future<Uint8List> drawnFrom(
    ReadForce source,
    WidgetTester tester,
    CapturingView view, {
    required Axis stripes,
    required Rect at,
    required Widget filter,
  }) async {
    debugGlassPolicy = PlanPolicy(forceSource: (_, _) => source);
    await tester.pumpWidget(
      View(
        key: ValueKey(source),
        view: view,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(
            children: [
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(painter: _Stripes(stripes)),
                ),
              ),
              Positioned.fromRect(rect: at, child: filter),
            ],
          ),
        ),
      ),
      wrapWithView: false,
    );
    return await view.bytes(tester);
  }

  for (final (name, pixels, sigma, share) in const [
    ('whole pixels of a halved copy', Size(480, 600), 7.0, 8),
    ('half a pixel of a halved copy', Size(484, 604), 7.0, 8),
    ('part of a pixel of a halved copy', Size(483, 603), 7.0, 8),
    ('half a pixel of a copy halved twice', Size(472, 600), 14.0, 16),
    ('half a pixel of a copy', Size(482, 602), 5.0, 4),
    ('three quarters of a pixel of a copy', Size(483, 603), 5.0, 4),
  ]) {
    for (final along in Axis.values) {
      final edge = along == Axis.vertical ? 'bottom' : 'right';
      testWidgets('a frost at the $edge of a screen that ends on $name covers '
          'the page to its last pixel', (tester) async {
        final view = CapturingView(
          tester,
          physicalSize: pixels,
          devicePixelRatio: 3,
        );
        final screen = pixels / 3;
        final width = pixels.width.toInt();

        // The most red steps from a pixel to the next on the way to the edge.
        int steepest(Uint8List image) {
          final length = along == Axis.vertical ? pixels.height.toInt() : width;
          int red(int at) => along == Axis.vertical
              ? image[(at * width + 210) * 4]
              : image[(210 * width + at) * 4];
          var most = 0;
          for (var at = length - 60; at < length; at++) {
            most = max(most, (red(at) - red(at - 1)).abs());
          }
          return most;
        }

        final drawn = [
          for (final source in [ReadForce.scene, ReadForce.image])
            await drawnFrom(
              source,
              tester,
              view,
              stripes: along,
              at: along == Axis.vertical
                  ? Rect.fromLTRB(40, screen.height - _deep, 100, screen.height)
                  : Rect.fromLTRB(screen.width - _deep, 40, screen.width, 100),
              filter: LiquidGlassBackdropFilter(
                effect: LiquidGlassFilterEffect.frost(sigma: sigma),
                child: const SizedBox.expand(),
              ),
            ),
        ];
        expect(layout.share, share);
        for (final image in drawn) {
          expect(steepest(image), lessThan(6), reason: 'the page shows');
        }
        expect(largestDifference(drawn.first, drawn.last), lessThan(6));
      }, skip: skipProperGlassTests);
    }
  }

  // Impeller cuts a layer a clip leaves too little of, and with it the last
  // column of those that halve the copy.
  for (final (cut, clip) in const [
    ('above', Rect.fromLTRB(68, 113, 160, 163.5)),
    ('below', Rect.fromLTRB(68, 80, 160, 121)),
    ('on both sides', Rect.fromLTRB(68, 95, 160, 117)),
  ]) {
    testWidgets('a frost cut $cut covers the page to the last column of the '
        'screen', (tester) async {
      final view = CapturingView(
        tester,
        physicalSize: const Size(320, 400),
        devicePixelRatio: 2,
      );
      final drawn = [
        for (final source in [ReadForce.scene, ReadForce.image])
          await drawnFrom(
            source,
            tester,
            view,
            stripes: Axis.vertical,
            at: clip,
            filter: ClipRect(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fromRect(
                    rect: const Rect.fromLTRB(
                      120,
                      80,
                      160,
                      130,
                    ).shift(-clip.topLeft),
                    child: const LiquidGlassBackdropFilter(
                      effect: LiquidGlassFilterEffect.frost(sigma: 9),
                      child: SizedBox.expand(),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ];
      expect(layout.share, 8);
      expect(layout.halvings, 1);
      // The rest is the frost's own scatter, from pixel to pixel.
      expect(largestDifference(drawn.first, drawn.last), lessThan(10));
    }, skip: skipProperGlassTests);
  }

  // Along the stripes the page does not change, and nor does what blurs it:
  // each row ends at the screen's edge as it is halfway there.
  for (final (name, filter) in [
    ('a scroll edge', const HostedBand(_band)),
    (
      'glass',
      RawGlassLayer(
        settings: const GlassOptics.ios27Regular().copyWith(blur: 3),
        child: const RawGlass(
          shape: LiquidRoundedSuperellipse(radius: 14),
          child: SizedBox.expand(),
        ),
      ),
    ),
  ]) {
    testWidgets('$name that blurs from levels and reaches past the screen '
        "covers the page to the last pixel of one that ends on half a copy's", (
      tester,
    ) async {
      const pixels = Size(483, 603);
      final view = CapturingView(
        tester,
        physicalSize: pixels,
        devicePixelRatio: 3,
      );
      for (final source in [ReadForce.scene, ReadForce.image]) {
        final image = await drawnFrom(
          source,
          tester,
          view,
          stripes: Axis.vertical,
          at: Rect.fromLTRB(-40, 0, pixels.width / 3 + 40, 80),
          filter: filter,
        );
        expect(layout.levels, isNotNull);
        expect(layout.share, 2);
        final width = pixels.width.toInt();
        var most = 0;
        for (var y = 60; y < 180; y++) {
          for (var c = 0; c < 3; c++) {
            final half = (y * width + width ~/ 2) * 4 + c;
            final end = (y * width + width - 1) * 4 + c;
            most = max(most, (image[half] - image[end]).abs());
          }
        }
        expect(most, lessThan(4), reason: '$source');
      }
    }, skip: skipProperGlassTests);
  }
}
