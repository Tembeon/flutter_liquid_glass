// Run with `flutter test --enable-impeller --enable-flutter-gpu`: glass and
// frosts are drawn as on a device, and fake glass otherwise.
//
// A clipper that cuts nothing may keep all there is, and what is painted in
// its clip has bounds without end. Impeller drops a clip with one side that
// does not end, the sides that do included, so only one that keeps all is drawn
// as asked, whatever lies in it.

import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

import 'shared.dart';

const _view = Size(160, 200);
const double _far = double.infinity;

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

class const _Keeps(final Rect rect) extends CustomClipper<Rect> {
  @override
  Rect getClip(Size size) => rect;

  @override
  bool shouldReclip(_Keeps oldClipper) => oldClipper.rect != rect;
}

Widget _page(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      const Positioned.fill(
        child: RepaintBoundary(child: CustomPaint(painter: _Tiles())),
      ),
      Positioned(left: 30, top: 60, width: 100, height: 100, child: child),
    ],
  ),
);

Widget _boxed(Widget child) => Align(
  alignment: Alignment.topLeft,
  child: SizedBox(width: 90, height: 60, child: child),
);

const Widget _shape = RawGlass(
  shape: LiquidRoundedSuperellipse(radius: 20),
  child: SizedBox.expand(),
);

Widget _glass(Widget child) => RawGlassLayer(
  settings: const GlassOptics.ios27Regular().copyWith(blur: 3),
  child: child,
);

void main() {
  final scenes = <String, Widget Function(Widget Function(Widget) clip)>{
    'glass': (clip) => clip(_boxed(_glass(_shape))),
    'the shape of glass': (clip) => _glass(clip(_boxed(_shape))),
    'a frost': (clip) => clip(
      _boxed(
        const LiquidGlassBackdropFilter(
          effect: LiquidGlassFilterEffect.frost(sigma: 4),
          child: SizedBox.expand(),
        ),
      ),
    ),
    'what lies under glass': (clip) => Stack(
      children: [
        clip(const ColoredBox(color: Color(0xFF2060C0))),
        _boxed(_glass(_shape)),
      ],
    ),
  };
  for (final copies in [true, false]) {
    for (final MapEntry(key: name, value: scene) in scenes.entries) {
      testWidgets('a clip without end around $name shows as one that ends past '
          'the screen, ${copies ? 'over copies' : 'over the backdrop'}', (
        tester,
      ) async {
        debugLiquidGlassReadsCopies = copies;
        final view = CapturingView(
          tester,
          physicalSize: _view * 2,
          devicePixelRatio: 2,
        );
        Future<Uint8List> drawn(Rect keeps) async {
          await tester.pumpWidget(
            View(
              key: ValueKey(keeps),
              view: view,
              child: _page(
                scene(
                  (child) => ClipRect(clipper: _Keeps(keeps), child: child),
                ),
              ),
            ),
            wrapWithView: false,
          );
          return view.bytes(tester);
        }

        expect(
          largestDifference(
            await drawn(const Rect.fromLTRB(-_far, -_far, _far, _far)),
            await drawn(const Rect.fromLTRB(-900, -900, 900, 900)),
          ),
          lessThanOrEqualTo(1),
        );
      }, skip: skipProperGlassTests);
    }
  }
}
