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

import 'package:flutter/rendering.dart';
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

  // The pass began at the first thing drawn in it, as the clip cut off what the
  // glass draws at the pass's corner to have it begin there.
  final passes = <String, Widget Function(Widget child)>{
    'a blur': (child) => ImageFiltered(
      imageFilter: ui.ImageFilter.blur(sigmaX: 3, sigmaY: 3),
      child: child,
    ),
    'a color filter': (child) => ColorFiltered(
      colorFilter: const ColorFilter.mode(Color(0x40FF0000), BlendMode.srcATop),
      child: child,
    ),
    'a shader mask': (child) => ShaderMask(
      shaderCallback: const LinearGradient(
        colors: [Color(0xFFFFFFFF), Color(0xC0FFFFFF)],
      ).createShader,
      child: child,
    ),
  };
  for (final MapEntry(key: name, value: pass) in passes.entries) {
    testWidgets('glass that reads its backdrop in a clip under $name shows '
        'what it does with no clip', (tester) async {
      debugLiquidGlassReadsCopies = false;
      const dpr = 2.0;
      final view = CapturingView(
        tester,
        physicalSize: _view * dpr,
        devicePixelRatio: dpr,
      );
      Widget scene(Widget? child, {double shift = 0, double box = 0}) => View(
        view: view,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(
            children: [
              const Positioned.fill(child: CustomPaint(painter: _Rows())),
              Positioned.fromRect(
                rect: _glass.inflate(16).translate(shift, 0),
                child: pass(
                  Stack(
                    children: [
                      const Positioned.fill(
                        child: CustomPaint(painter: _Rows()),
                      ),
                      if (child != null)
                        Positioned.fill(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: RepaintBoundary(child: child),
                          ),
                        ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        width: box,
                        height: 4,
                        child: const ColoredBox(color: Color(0xFF00FF00)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      Future<Uint8List> drawn(
        Widget? child, {
        double shift = 0,
        double box = 0,
      }) async {
        await tester.pumpWidget(
          scene(child, shift: shift, box: box),
          wrapWithView: false,
        );
        return view.bytes(tester);
      }

      int most(Uint8List a, Uint8List b, Rect inside) {
        var most = 0;
        for (var y = (inside.top * dpr).ceil(); y < inside.bottom * dpr; y++) {
          for (
            var x = (inside.left * dpr).ceil();
            x < inside.right * dpr;
            x++
          ) {
            final at = (y * _view.width * dpr).round() * 4 + x * 4;
            for (var i = at; i < at + 4; i++) {
              most = max(most, (a[i] - b[i]).abs());
            }
          }
        }
        return most;
      }

      const keeps = Rect.fromLTWH(20, 25, 80, 65);
      final glass = scenes['glass']!;
      final clipped = ClipRect(clipper: const _Keeps(keeps), child: glass);
      final empty = await drawn(null);
      // The pass is painted again around glass that is not.
      for (final shift in [0.0, 7.0, 0.0]) {
        final whole = await drawn(glass, shift: shift);
        final cut = await drawn(clipped, shift: shift);
        final inside = keeps
            .shift(_glass.topLeft.translate(shift, 0))
            .deflate(10);
        expect(most(whole, cut, inside), lessThanOrEqualTo(3));
      }

      // Nor does the glass move as the pass is painted again.
      final inside = keeps.shift(_glass.topLeft).deflate(10);
      final whole = await drawn(glass);
      final standing = RepaintBoundary(child: glass);
      for (final (:keeps, :box) in [
        (keeps: keeps, box: 0.0),
        (keeps: keeps, box: 5.0),
        (keeps: keeps, box: 9.0),
        (keeps: Offset.zero & _glass.size, box: 9.0),
        (keeps: keeps, box: 9.0),
      ]) {
        final cut = await drawn(
          ClipRect(clipper: _Keeps(keeps), child: standing),
          box: box,
        );
        expect(
          most(whole, cut, inside),
          lessThanOrEqualTo(3),
          reason: 'in a clip of $keeps, a box of $box beside it',
        );
      }

      // What pinned the pass goes with the glass.
      expect(await drawn(null), empty);
      await tester.pump();
      expect(
        tester.layers.whereType<PictureLayer>().where(
          (layer) => layer.canvasBounds.size == const Size.square(1),
        ),
        isEmpty,
      );
    }, skip: skipProperGlassTests);
  }
}
