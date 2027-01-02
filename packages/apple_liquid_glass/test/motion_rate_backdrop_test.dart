import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

import 'support/capturing_view.dart';

const _size = Size(300, 200);
const _band = 70.0;

class _Stripes(final double offset) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFFFFFFF),
    );
    for (var x = offset % 40 - 40; x < size.width; x += 40) {
      canvas.drawRect(
        Rect.fromLTWH(x, 0, 20, size.height),
        Paint()..color = const Color(0xFF2040FF),
      );
    }
  }

  @override
  bool shouldRepaint(_Stripes old) => old.offset != offset;
}

Widget _scene(
  CapturingView view, {
  required Widget stripes,
  required Widget Function(Widget glass) place,
}) => View(
  view: view,
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: Stack(
      children: [
        Positioned.fill(child: stripes),
        place(
          const SizedBox(
            width: 120,
            height: 60,
            child: LiquidGlassLayer(
              child: LiquidGlass(
                shape: LiquidRoundedSuperellipse(radius: 20),
                child: SizedBox.expand(),
              ),
            ),
          ),
        ),
      ],
    ),
  ),
);

int _furthest(RgbaPixels a, RgbaPixels b) {
  var most = 0;
  for (var y = _band; y < _band + 60; y++) {
    for (var x = 0.0; x < _size.width; x++) {
      final off = (a.at(Offset(x, y)).r - b.at(Offset(x, y)).r).abs();
      if (off > most) most = off;
    }
  }
  return most;
}

void main() {
  for (final copies in [false, true]) {
    testWidgets(
      'glass that moves at 60 over a page that moves at 120 shows '
      'the page of each frame, ${copies ? 'from copies' : 'as it reads it'}',
      (
        tester,
      ) async {
        debugLiquidGlassReadsCopies = copies;
        addTearDown(() => debugLiquidGlassReadsCopies = false);
        final display =
            TestWidgetsFlutterBinding.instance.platformDispatcher.displays.first
              ..refreshRate = 120;
        addTearDown(display.resetRefreshRate);
        final view = CapturingView(tester, logicalSize: _size, pixelRatio: 1);
        final page = ValueNotifier<double>(0);
        addTearDown(page.dispose);
        final glass = MotionValue<double>(0);
        var shown = 0.0;
        await tester.pumpWidget(
          FrameCadenceScope(
            maxMotionFrameRate: 60,
            child: _scene(
              view,
              stripes: ValueListenableBuilder(
                valueListenable: page,
                builder: (context, at, _) => CustomPaint(painter: _Stripes(at)),
              ),
              place: (child) => ListenableBuilder(
                listenable: glass,
                builder: (context, child) => Positioned(
                  left: 10 + (shown = glass.value),
                  top: _band,
                  child: child!,
                ),
                child: child,
              ),
            ),
          ),
          wrapWithView: false,
        );
        await loadGlass(tester);
        withSpring(const Spring.response(0.6), () => glass.target = 150);
        final frames = <(double, double, RgbaPixels)>[];
        for (var i = 1; i <= 19; i++) {
          page.value = i * 7.0;
          await tester.pump(const Duration(microseconds: 8333));
          if (i < 16) continue;
          frames.add((page.value, shown, await view.pixels()));
        }
        glass.snap(MotionClock.instance.now, 0);
        expect({
          for (final (_, left, _) in frames) left,
        }, hasLength(lessThan(frames.length)));

        Future<RgbaPixels> still(double at, double left) async {
          await view.empty();
          await tester.pumpWidget(
            _scene(
              view,
              stripes: CustomPaint(painter: _Stripes(at)),
              place: (child) =>
                  Positioned(left: 10 + left, top: _band, child: child),
            ),
            wrapWithView: false,
          );
          await loadGlass(tester);
          await tester.pump(glassPumpStep);
          return await view.pixels();
        }

        for (final (at, left, pixels) in frames) {
          expect(_furthest(pixels, await still(at, left)), 0);
          expect(
            _furthest(pixels, await still(at - 7, left)),
            greaterThan(100),
            reason: 'a page of the frame before is told apart',
          );
        }
        await view.empty();
      },
    );
  }
}
