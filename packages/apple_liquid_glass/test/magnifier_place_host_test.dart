import 'dart:ui' as ui;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/capturing_view.dart';

const _size = Size(400, 600);
const _dpr = 2.0;
const _zoom = 1.5;

/// Red grows with x across the view and green with y down it, so a pixel
/// tells where in the view it was drawn from.
class const _Coded() extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    void ramp(Offset to, Color color, BlendMode blend) => canvas.drawRect(
      Offset.zero & _size,
      Paint()
        ..blendMode = blend
        ..shader = ui.Gradient.linear(Offset.zero, to, [
          const Color(0xFF000000),
          color,
        ]),
    );
    ramp(Offset(_size.width, 0), const Color(0xFFFF0000), BlendMode.srcOver);
    ramp(Offset(0, _size.height), const Color(0xFF00FF00), BlendMode.plus);
  }

  @override
  bool shouldRepaint(_Coded oldDelegate) => false;
}

/// Magnifies the spot 70 points below its middle, in a box laid out at
/// [origin] of the view.
class const _Glass({required final Offset origin}) extends StatelessWidget {
  static const size = Size(160, 90);

  @override
  Widget build(BuildContext context) {
    final middle = origin + size.center(Offset.zero);
    final spot = middle + const Offset(0, 70);
    final lens = Matrix4.translationValues(middle.dx, middle.dy, 0)
      ..scaleByDouble(_zoom, _zoom, 1, 1)
      ..translateByDouble(-spot.dx, -spot.dy, 0, 1);
    return SizedBox.fromSize(
      size: size,
      child: GlassMagnifier(
        origin: origin,
        frame: MotionSelection(
          () => GlassFrame(rect: Offset.zero & size, lift: 1),
        ),
        lens: MotionSelection(() => lens),
      ),
    );
  }
}

void main() {
  Future<void> holds(
    WidgetTester tester,
    CapturingView view,
    Offset origin,
  ) async {
    final pixels = await view.pixels();
    Offset drawnFrom(Offset q) {
      final (:r, :g, b: _, a: _) = pixels.rgbaAt(
        (q.dx * _dpr).round(),
        (q.dy * _dpr).round(),
      );
      return Offset(r / 255 * _size.width, g / 255 * _size.height);
    }

    final middle = origin + _Glass.size.center(Offset.zero);
    for (final d in const [Offset(-40, -20), Offset(40, 20), Offset(0, 25)]) {
      final shown = drawnFrom(middle + d);
      final spot = middle + const Offset(0, 70) + d / _zoom;
      expect(shown.dx, closeTo(spot.dx, 3), reason: 'x at $d');
      expect(shown.dy, closeTo(spot.dy, 4), reason: 'y at $d');
    }
  }

  Widget scene(CapturingView view, GlassRenderer renderer, Widget child) =>
      View(
        view: view,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: _size, devicePixelRatio: _dpr),
            child: GlassScope(
              renderer: renderer,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const CustomPaint(painter: _Coded()),
                  child,
                ],
              ),
            ),
          ),
        ),
      );

  for (final renderer in const <GlassRenderer>[
    FlatGlassRenderer(),
    FakeGlassRenderer(),
  ]) {
    group('${renderer.runtimeType}:', () {
      for (final (name, origin, wrap)
          in <(String, Offset, Widget Function(Widget))>[
            ('at the corner of the view', Offset.zero, (child) => child),
            ('off the corner', const Offset(90, 140), (child) => child),
            (
              'in a layer that lies off the corner',
              const Offset(90, 140),
              (child) => RepaintBoundary(child: child),
            ),
            (
              'in a layer inside another',
              const Offset(90, 140),
              (child) => RepaintBoundary(
                child: Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Transform.translate(
                    offset: const Offset(0, -1),
                    child: RepaintBoundary(child: child),
                  ),
                ),
              ),
            ),
          ]) {
        testWidgets('a magnifier $name shows the spot its lens says', (
          tester,
        ) async {
          final view = CapturingView(
            tester,
            logicalSize: _size,
            pixelRatio: _dpr,
          );
          await tester.pumpWidget(
            scene(
              view,
              renderer,
              Stack(
                children: [
                  Positioned(
                    left: origin.dx,
                    top: origin.dy,
                    child: wrap(_Glass(origin: origin)),
                  ),
                ],
              ),
            ),
            wrapWithView: false,
          );
          await pacedFrame(tester);
          await pacedFrame(tester);
          await holds(tester, view, origin);
        });
      }

      testWidgets('a magnifier in a row of a list that scrolled under it '
          'without a paint shows the spot its lens says', (tester) async {
        final view = CapturingView(
          tester,
          logicalSize: _size,
          pixelRatio: _dpr,
        );
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        // Once scrolled, the row lies where the lens counts from.
        const origin = Offset(0, 140);
        await tester.pumpWidget(
          scene(
            view,
            renderer,
            ListView(
              controller: scroll,
              children: const [
                SizedBox(height: 200),
                Align(
                  alignment: Alignment.topLeft,
                  child: _Glass(origin: origin),
                ),
                SizedBox(height: 900),
              ],
            ),
          ),
          wrapWithView: false,
        );
        await pacedFrame(tester);
        scroll.jumpTo(60);
        await pacedFrame(tester);
        await pacedFrame(tester);
        await holds(tester, view, origin);
      });
    });
  }
}
