// Run with `flutter test --enable-impeller --enable-flutter-gpu`: glass and
// frosts are drawn as on a device. Without them the tests are skipped.
//
// Glass in a scroll view on a page that blurs: a clip under an image filter.
// Away from the clip's edge, farther than the blur reaches, it shows what the
// same glass shows there with no clip.
@Tags(['composer'])
library;

import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

import 'shared.dart';

const _view = Size(160, 200);
const _glass = Rect.fromLTWH(30, 60, 100, 90);

class const _Rows() extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final random = Random(3);
    for (var y = 0.0; y < size.height; y += 11) {
      canvas.drawRect(
        Rect.fromLTWH(0, y, size.width, 11),
        Paint()..color = Color(0xFF000000 | random.nextInt(0xFFFFFF)),
      );
    }
  }

  @override
  bool shouldRepaint(_Rows oldDelegate) => false;
}

class const _Keeps(final Rect rect) extends CustomClipper<Rect> {
  @override
  Rect getClip(Size size) => rect;

  @override
  bool shouldReclip(_Keeps oldClipper) => oldClipper.rect != rect;
}

void main() {
  final scenes = <String, Widget>{
    'glass': RawGlassLayer(
      settings: const GlassOptics.ios27Regular().copyWith(blur: 3),
      child: const RawGlass(
        shape: LiquidRoundedSuperellipse(radius: 14),
        child: SizedBox.expand(),
      ),
    ),
    'a frost': const LiquidGlassBackdropFilter(
      effect: LiquidGlassFilterEffect.frost(sigma: 4),
      child: SizedBox.expand(),
    ),
  };
  for (final dpr in [2.0, 3.0]) {
    for (final keeps in const [
      Rect.fromLTWH(0, 0, 100, 90),
      Rect.fromLTWH(0, 0, 80, 60),
      Rect.fromLTWH(20, 25, 80, 65),
    ]) {
      for (final MapEntry(key: name, value: child) in scenes.entries) {
        testWidgets('$name in a clip of $keeps under a blur shows what it does '
            'with no clip, at $dpr', (tester) async {
          debugLiquidGlassReadsCopies = true;
          final view = CapturingView(
            tester,
            physicalSize: _view * dpr,
            devicePixelRatio: dpr,
          );
          Future<Uint8List> drawn(Widget child) async {
            await tester.pumpWidget(
              View(
                key: UniqueKey(),
                view: view,
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Stack(
                    children: [
                      const Positioned.fill(
                        child: RepaintBoundary(
                          child: CustomPaint(painter: _Rows()),
                        ),
                      ),
                      Positioned.fromRect(
                        rect: _glass,
                        child: ImageFiltered(
                          imageFilter: ui.ImageFilter.blur(
                            sigmaX: 3,
                            sigmaY: 3,
                          ),
                          child: child,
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

          final whole = await drawn(child);
          final clipped = await drawn(
            ClipRect(clipper: _Keeps(keeps), child: child),
          );
          final inside = keeps.shift(_glass.topLeft).deflate(12);
          var most = 0;
          for (
            var y = (inside.top * dpr).ceil();
            y < inside.bottom * dpr;
            y++
          ) {
            for (
              var x = (inside.left * dpr).ceil();
              x < inside.right * dpr;
              x++
            ) {
              final at = (y * _view.width * dpr).round() * 4 + x * 4;
              for (var i = at; i < at + 4; i++) {
                most = max(most, (whole[i] - clipped[i]).abs());
              }
            }
          }
          expect(most, lessThanOrEqualTo(3));
        }, skip: skipProperGlassTests);
      }
    }
  }
}
