// Run with `flutter test --enable-impeller --enable-flutter-gpu`: the copies
// are drawn as Impeller draws them.
@Tags(['composer'])
library;

import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/composer/glass_composer.dart';
import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';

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

void main() {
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
        debugLiquidGlassReadsCopies = true;
        var read = 0;
        GlassComposer.debugOnPlan = (_, plan) =>
            read = plan.reads.single.layout.share;
        addTearDown(() => GlassComposer.debugOnPlan = null);
        final view = CapturingView(
          tester,
          physicalSize: pixels,
          devicePixelRatio: 3,
        );
        final screen = pixels / 3;
        final frost = along == Axis.vertical
            ? Rect.fromLTRB(40, screen.height - _deep, 100, screen.height)
            : Rect.fromLTRB(screen.width - _deep, 40, screen.width, 100);

        Future<Uint8List> drawnFrom(ReadForce source) async {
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
                        child: CustomPaint(painter: _Stripes(along)),
                      ),
                    ),
                    Positioned.fromRect(
                      rect: frost,
                      child: LiquidGlassBackdropFilter(
                        effect: LiquidGlassFilterEffect.frost(sigma: sigma),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            wrapWithView: false,
          );
          return view.bytes(tester);
        }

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

        final frame = await drawnFrom(ReadForce.scene);
        expect(read, share);
        expect(steepest(frame), lessThan(6), reason: 'the page shows through');
        final image = await drawnFrom(ReadForce.image);
        expect(read, share);
        expect(steepest(image), lessThan(6), reason: 'the page shows through');
        expect(largestDifference(frame, image), lessThan(6));
      }, skip: skipProperGlassTests);
    }
  }
}
