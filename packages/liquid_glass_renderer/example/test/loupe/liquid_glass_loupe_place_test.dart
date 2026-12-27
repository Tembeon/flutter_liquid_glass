// What a loupe shows is the screen around its focal point, magnified, however
// its source lies there.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer_example/loupe/liquid_glass_loupe.dart';
import 'package:material_ui/material_ui.dart';

const _view = Size(300, 300);
const _lens = Rect.fromLTWH(100, 40, 100, 60);
const _focus = Offset(0, 140);
const _magnification = 2.0;

// Every point of the page has a color of its own.
class _Gradients extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas
      ..drawRect(
        box,
        Paint()
          ..shader = ui.Gradient.linear(box.topLeft, box.topRight, const [
            Color(0xFF000000),
            Color(0xFFFF0000),
          ]),
      )
      ..drawRect(
        box,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.linear(box.topLeft, box.bottomLeft, const [
            Color(0xFF000000),
            Color(0xFF00FF00),
          ]),
      );
  }

  @override
  bool shouldRepaint(_Gradients oldDelegate) => false;
}

Widget _source(LiquidGlassLoupeLink link) => LiquidGlassLoupeSource(
  link: link,
  child: CustomPaint(size: _view, painter: _Gradients()),
);

Future<void> _show(
  WidgetTester tester,
  Widget Function(LiquidGlassLoupeLink link) page, {
  Widget Function(Widget loupe)? around,
}) async {
  tester.view
    ..physicalSize = _view
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final link = LiquidGlassLoupeLink();
  final loupe = LiquidGlassLoupe(
    link: link,
    size: _lens.size,
    magnification: _magnification,
    focalPointOffset: _focus,
    settings: const LiquidGlassSettings.custom(
      colorModel: LiquidGlassColorModel.ios27Lens(),
      refractionHeight: 8,
      refractionAmount: 0,
      blur: 0,
    ),
  );
  await tester.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          key: _shot,
          child: Stack(
            children: [
              Positioned.fill(child: page(link)),
              Positioned.fromRect(
                rect: _lens,
                child: around?.call(loupe) ?? loupe,
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

const _shot = Key('shot');

// How far each point of the lens is from the point of the screen it shows, by
// their colors: the most of all of them. The loupe itself is drawn [scale]
// times its size, around its middle.
Future<int> _off(WidgetTester tester, {double scale = 1}) async {
  final (data, width) = (await tester.runAsync(() async {
    final image = tester
        .renderObject<RenderRepaintBoundary>(find.byKey(_shot))
        .toImageSync();
    final data = await image.toByteData();
    final width = image.width;
    image.dispose();
    return (data!, width);
  }))!;
  // Over one tile of the dither a gradient is drawn with.
  int channel(Offset at, int channel) {
    var sum = 0;
    for (var y = at.dy.floor() - 4; y < at.dy.floor() + 4; y++) {
      for (var x = at.dx.floor() - 4; x < at.dx.floor() + 4; x++) {
        sum += data.getUint8((y * width + x) * 4 + channel);
      }
    }
    return (sum / 64).round();
  }

  var off = 0;
  for (final from in const [
    Offset.zero,
    Offset(-20, 0),
    Offset(20, 0),
    Offset(0, -10),
    Offset(0, 10),
  ]) {
    final shown = _lens.center + from;
    final there = _lens.center + _focus * scale + from / _magnification;
    for (final c in [0, 1]) {
      off = math.max(off, (channel(shown, c) - channel(there, c)).abs());
    }
  }
  return off;
}

void main() {
  final skip = !ui.ImageFilter.isShaderFilterSupported;

  for (final (name, transform) in [
    ('as it lies', Matrix4.identity()),
    ('moved', Matrix4.translationValues(-40, 25, 0)),
    (
      'scaled',
      Matrix4.translationValues(-90, -140, 0)..scaleByDouble(1.7, 1.7, 1, 1),
    ),
    (
      'stretched',
      Matrix4.translationValues(-60, 20, 0)..scaleByDouble(1.5, 0.9, 1, 1),
    ),
    ('turned', Matrix4.translationValues(60, -60, 0)..rotateZ(0.5)),
  ]) {
    testWidgets('a source $name shows in the loupe as on the screen', (
      tester,
    ) async {
      await _show(
        tester,
        (link) => Transform(transform: transform, child: _source(link)),
      );
      expect(await _off(tester), lessThanOrEqualTo(2));
    }, skip: skip);
  }

  testWidgets('a source zoomed by hand shows in the loupe as on the screen', (
    tester,
  ) async {
    final zoom = TransformationController();
    addTearDown(zoom.dispose);
    await _show(
      tester,
      (link) => RepaintBoundary(
        child: InteractiveViewer(
          transformationController: zoom,
          child: _source(link),
        ),
      ),
    );
    expect(await _off(tester), lessThanOrEqualTo(2));
    // The loupe has nothing to paint again in this frame.
    zoom.value = Matrix4.translationValues(-40, -230, 0)
      ..scaleByDouble(1.8, 1.8, 1, 1);
    await tester.pump();
    expect(await _off(tester), lessThanOrEqualTo(2));
  }, skip: skip);

  testWidgets('a loupe that grows shows what lies where it points', (
    tester,
  ) async {
    await _show(
      tester,
      (link) => Transform.scale(scale: 1.4, child: _source(link)),
      around: (loupe) => Transform.scale(scale: 0.6, child: loupe),
    );
    expect(await _off(tester, scale: 0.6), lessThanOrEqualTo(2));
  }, skip: skip);
}
