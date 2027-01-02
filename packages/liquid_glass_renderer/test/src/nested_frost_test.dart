// Run with `flutter test --enable-impeller --enable-flutter-gpu`: a frost over
// a copy is drawn by a runtime effect, which only Impeller draws. Without them
// the drawing tests are skipped.
@Tags(['composer'])
library;

import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/rendering.dart';
import 'package:liquid_glass_renderer/src/composer/glass_composer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';
import 'package:liquid_glass_renderer/src/plan/plan_result.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

import 'hosted_band.dart';
import 'shared.dart';

const _view = Size(200, 160);

// The frost what lies over it holds: its left edge lies inside the outer's
// copy, a frost away from the copy's start.
const _inner = Rect.fromLTRB(80, 40, 150, 130);
const _outer = Rect.fromLTRB(30, 20, 180, 150);

class _Columns extends CustomPainter {
  const _Columns();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFFFFFFF),
    );
    for (var x = 0.0; x < size.width; x += 24) {
      canvas.drawRect(
        Rect.fromLTWH(x, 0, 12, size.height),
        Paint()..color = const Color(0xFF103080),
      );
    }
  }

  @override
  bool shouldRepaint(_Columns old) => false;
}

Widget _scene(Widget inner, Widget outer) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      const Positioned.fill(
        child: RepaintBoundary(child: CustomPaint(painter: _Columns())),
      ),
      Positioned.fromRect(rect: _inner, child: inner),
      Positioned.fromRect(rect: _outer, child: outer),
    ],
  ),
);

// A light page, dark from [from] on.
class _TurnsDark extends CustomPainter {
  const _TurnsDark(this.from);

  final double from;

  @override
  void paint(Canvas canvas, Size size) => canvas
    ..drawRect(Offset.zero & size, Paint()..color = const Color(0xFFFFFFFF))
    ..drawRect(
      Rect.fromLTRB(from, 0, size.width, size.height),
      Paint()..color = const Color(0xFF103080),
    );

  @override
  bool shouldRepaint(_TurnsDark old) => old.from != from;
}

Widget _frost(double sigma) => LiquidGlassBackdropFilter(
  effect: LiquidGlassFilterEffect.frost(sigma: sigma),
  child: const SizedBox.expand(),
);

Widget _glass(double blur) => RawGlassLayer(
  settings: GlassOptics(blur: blur),
  child: const RawGlass(
    shape: LiquidRoundedSuperellipse(radius: 12),
    child: SizedBox.expand(),
  ),
);

// A scroll edge that fills, which glass that blurs as wide does not stand in
// for.
const _band = LiquidGlassFrostBand.hard(
  sigma: 4,
  edge: AxisDirection.up,
  fadeColor: Color(0x20FFFFFF),
  lineColor: Color(0x1A000000),
  saturation: 1.25,
  lighten: 0.03,
  frostStart: 0.3,
  fill: LiquidGlassFrostFill(
    sigma: 20,
    lighten: 0.6,
    darken: 0.4,
    cover: 0.25,
  ),
);

void main() {
  setUp(() => debugLiquidGlassReadsCopies = true);
  tearDown(() => GlassComposer.debugOnPlan = null);

  // The frost and the band took the screen's pixels they cover for those of
  // the coarser copy they are drawn in: they began as far again from the
  // copy's edge as they lie from it, and the frost was two or four times as
  // wide.
  for (final (name, dpr, share, inner, outer) in [
    ('a frost under a frost', 1.5, 2, _frost(6), _frost(4)),
    ('a frost under a frost', 3.0, 4, _frost(6), _frost(4)),
    ('a frost under glass', 3.0, 4, _frost(6), _glass(6)),
    (
      'a scroll edge under glass',
      3.0,
      4,
      const HostedBand(_band, paintsOverAt: 3),
      _glass(6),
    ),
  ]) {
    testWidgets('$name drawn at $share x $share device pixels a pixel shows '
        'there in the frame as in an image', (tester) async {
      final view = CapturingView(
        tester,
        physicalSize: _view * dpr,
        devicePixelRatio: dpr,
      );
      GlassPlan? plan;
      GlassComposer.debugOnPlan = (_, next) => plan = next;

      Future<Uint8List> drawn(Widget inner, ReadForce force) async {
        debugGlassPolicy = PlanPolicy(forceSource: (_, _) => force);
        await tester.pumpWidget(
          View(key: UniqueKey(), view: view, child: _scene(inner, outer)),
          wrapWithView: false,
        );
        return await view.bytes(tester);
      }

      final image = await drawn(inner, ReadForce.image);
      expect(plan!.reads.last.source, isA<ImageRead>());
      final inFrame = await drawn(inner, ReadForce.scene);
      expect(plan!.reads.last.source, isA<SceneRead>());
      expect(plan!.reads.last.nested, hasLength(1));
      expect(plan!.reads.last.layout.share, share);
      final without = await drawn(const SizedBox(), ReadForce.scene);
      expect(largestDifference(inFrame, without), greaterThan(20));
      // The copy in the frame leaves the frost to sparse taps, 11 levels from
      // the image's at 4 x 4 device pixels a pixel.
      expect(largestDifference(image, inFrame), lessThanOrEqualTo(12));
    }, skip: skipProperGlassTests);
  }

  // A coarse copy holds the page past the clip its frost lies under, and a
  // frost drawn into it reads it there. Glass over it holds it frosted by
  // taps, which stopped at the clip: the frost lost the dark past it.
  for (final (sigma, share, right, from) in [
    (8.0, 8, 109.0, 109.0),
    (14.0, 16, 111.0, 113.0),
  ]) {
    testWidgets('a frost of $sigma under a clip and glass reads the page past '
        'the clip in the frame as in an image', (tester) async {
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
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: CustomPaint(painter: _TurnsDark(from)),
                    ),
                  ),
                  Positioned.fromRect(
                    rect: Rect.fromLTRB(50, 40, right, 130),
                    child: ClipRect(child: _frost(sigma)),
                  ),
                  Positioned.fromRect(rect: _outer, child: _glass(2)),
                ],
              ),
            ),
          ),
          wrapWithView: false,
        );
        expect(plan.reads.first.layout.share, share);
        return await view.bytes(tester);
      }

      final image = await drawn(ReadForce.image);
      final inFrame = await drawn(ReadForce.scene);
      expect(plan.reads.last.nested, hasLength(1));
      expect(largestDifference(image, inFrame), lessThanOrEqualTo(12));
    }, skip: skipProperGlassTests);
  }
}
