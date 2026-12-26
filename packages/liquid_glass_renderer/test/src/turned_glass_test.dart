import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';
import 'package:material_ui/material_ui.dart';

import 'shared.dart';

const _box = Rect.fromLTWH(60, 50, 160, 90);
const _page = Color(0xFF808890);

Widget _scene(Matrix4 turn, {required bool glass, Rect box = _box}) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: _page)),
          if (glass)
            Positioned.fromRect(
              rect: box,
              child: Transform(
                alignment: Alignment.center,
                transform: turn,
                child: const RawGlassLayer(
                  settings: GlassOptics.ios27Regular(),
                  child: RawGlass(
                    shape: LiquidRoundedSuperellipse(radius: 24),
                    child: SizedBox.expand(),
                  ),
                ),
              ),
            ),
        ],
      ),
    );

void main() {
  // Glass turned out of the screen's plane was mapped by an inverse that took
  // the screen's points at depth 0, and in perspective by one worked out at
  // the screen's corner: it came out up to 1.7 times as wide as its box, cut
  // off at one side.
  // Its sides stay parallel, so in perspective the far side is as tall as
  // the near one: here 16 device pixels in all, half of them at the top.
  for (final (name, turn, slant) in [
    ('about its y axis', Matrix4.rotationY(0.7), 0),
    ('about its x axis', Matrix4.rotationX(-0.8), 0),
    (
      'in perspective',
      Matrix4.identity()
        ..setEntry(3, 2, 0.002)
        ..rotateY(0.7),
      8,
    ),
  ]) {
    testWidgets('glass turned $name lies in its box on the screen', (
      tester,
    ) async {
      useView(tester, const Size(600, 400), pixelRatio: 2);
      final page = await pumpViewImage(tester, _scene(turn, glass: false));
      final image = await pumpViewImage(tester, _scene(turn, glass: true));
      Rect? drawn;
      for (var y = 0; y < image.height; y++) {
        for (var x = 0; x < image.width; x++) {
          final (now, before) = (image.rgbaAt(x, y), page.rgbaAt(x, y));
          if ((now.g - before.g).abs() < 8) continue;
          final pixel = Offset(x.toDouble(), y.toDouble()) & const Size(1, 1);
          drawn = drawn?.expandToInclude(pixel) ?? pixel;
        }
      }
      final center = _box.center;
      final box = MatrixUtils.transformRect(
        Matrix4.diagonal3Values(2, 2, 1)
          ..translateByDouble(center.dx, center.dy, 0, 1)
          ..multiply(turn)
          ..translateByDouble(-center.dx, -center.dy, 0, 1),
        _box,
      );
      expect(drawn!.left, closeTo(box.left, 2));
      expect(drawn.right, closeTo(box.right, 2));
      expect(drawn.top, closeTo(box.top, 2.0 + slant));
      expect(drawn.bottom, closeTo(box.bottom, 2.0 + slant));
    }, skip: skipProperGlassTests);
  }

  // A bar as wide as an iPad's window on a page that flips: its near end lies
  // behind the eye, where the four corners say nothing of where it is seen,
  // and the glass drew nowhere.
  testWidgets('glass with an end behind the eye shows around its middle', (
    tester,
  ) async {
    const bar = Rect.fromLTWH(-298, 60, 1194, 80);
    final center = bar.center;
    useView(tester, const Size(600, 200));
    for (final angle in [1.1, -1.1]) {
      final turn = Matrix4.identity()
        ..setEntry(3, 2, 0.002)
        ..rotateY(angle);
      final page = await pumpViewImage(
        tester,
        _scene(turn, box: bar, glass: false),
      );
      final image = await pumpViewImage(
        tester,
        _scene(turn, box: bar, glass: true),
      );
      for (final x in [-60, 0, 60]) {
        final (px, py) = (center.dx.round() + x, center.dy.round());
        expect(
          (image.rgbaAt(px, py).g - page.rgbaAt(px, py).g).abs(),
          greaterThan(8),
          reason: 'turned by $angle, $x beside the middle',
        );
        // Above the bar nothing is drawn: it is no taller there.
        expect(
          (image.rgbaAt(px, 10).g - page.rgbaAt(px, 10).g).abs(),
          lessThan(8),
          reason: 'turned by $angle, over the bar $x beside the middle',
        );
      }
    }
  }, skip: skipProperGlassTests);
}
