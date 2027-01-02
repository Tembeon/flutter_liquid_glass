// Run with `flutter test --enable-impeller --enable-flutter-gpu`: glass and
// frosts are drawn as on a device. Without them the tests are skipped.
//
// A container that moves by a clip and a transform of its own, as a page that
// zooms: what reads its backdrop in it is cut where the clip is in this frame.

import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

import 'shared.dart';

const _view = Size(160, 240);
const _content = Size(120, 60);

class const _Stripes() extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    for (var y = 0.0; y < size.height; y += 24) {
      canvas
        ..drawRect(
          Rect.fromLTWH(0, y, size.width, 12),
          Paint()..color = const Color(0xFFD02020),
        )
        ..drawRect(
          Rect.fromLTWH(0, y + 12, size.width, 12),
          Paint()..color = const Color(0xFF2040D0),
        );
    }
  }

  @override
  bool shouldRepaint(_Stripes oldDelegate) => false;
}

class const _Container({
  required final double top,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderContainer createRenderObject(BuildContext context) =>
      _RenderContainer(top);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderContainer renderObject,
  ) => renderObject.moveTo(top);
}

class _RenderContainer(var double _top) extends RenderProxyBox {
  final _clip = LayerHandle<ClipRRectLayer>();
  final _place = LayerHandle<TransformLayer>();

  void moveTo(double top) {
    if (top == _top) return;
    _top = top;
    markNeedsPaint();
  }

  Rect get _rect => Offset(20, _top) & _content;

  Matrix4 get _placed => Matrix4.translationValues(_rect.left, _rect.top, 0);

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void performLayout() {
    child!.layout(BoxConstraints.tight(_content));
    size = constraints.biggest;
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.multiply(_placed);

  @override
  void paint(PaintingContext context, Offset offset) {
    _clip.layer = context.pushClipRRect(
      true,
      offset,
      _rect,
      RRect.fromRectAndRadius(_rect, const Radius.circular(20)),
      (context, offset) => _place.layer = context.pushTransform(
        true,
        offset,
        _placed,
        super.paint,
        oldLayer: _place.layer,
      ),
      oldLayer: _clip.layer,
    );
  }

  @override
  void dispose() {
    _clip.layer = null;
    _place.layer = null;
    super.dispose();
  }
}

void main() {
  const readers = <String, Widget>{
    'glass': LiquidGlassLayer(
      child: LiquidGlass(
        shape: LiquidRoundedRectangle(radius: 0),
        child: SizedBox.expand(),
      ),
    ),
    'a frost': LiquidGlassBackdropFilter(
      effect: LiquidGlassFilterEffect.frost(sigma: 4),
      child: SizedBox.expand(),
    ),
    'fake glass': LiquidGlassTheme(
      data: LiquidGlassThemeData(
        fallback: LiquidGlassFallback.always,
        standIn: LiquidGlassStandIn.fake,
      ),
      child: LiquidGlassLayer(
        child: LiquidGlass(
          shape: LiquidRoundedRectangle(radius: 0),
          child: SizedBox.expand(),
        ),
      ),
    ),
  };
  for (final copies in [false, true]) {
    for (final MapEntry(key: name, value: reader) in readers.entries) {
      testWidgets(
        '$name in a rounded container shows in the frame its transform moves '
        'what it shows at rest there (copies=$copies)',
        (tester) async {
          debugLiquidGlassReadsCopies = copies;
          await tester.runAsync(precacheLiquidGlass);
          final view = CapturingView(
            tester,
            physicalSize: _view,
            devicePixelRatio: 1,
          );
          Future<Uint8List> drawn(double top) async {
            await tester.pumpWidget(
              View(
                view: view,
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const CustomPaint(painter: _Stripes()),
                      _Container(
                        top: top,
                        child: RepaintBoundary(child: reader),
                      ),
                    ],
                  ),
                ),
              ),
              wrapWithView: false,
            );
            return await view.bytes(tester);
          }

          await drawn(20);
          final moved = {
            for (final top in [50.0, 90.0, 60.0]) top: await drawn(top),
          };
          for (final MapEntry(key: top, value: moved) in moved.entries) {
            await tester.pumpWidget(
              View(view: view, child: const SizedBox()),
              wrapWithView: false,
            );
            final still = await drawn(top);
            var most = 0;
            for (var i = 0; i < still.length; i++) {
              most = max(most, (moved[i] - still[i]).abs());
            }
            expect(most, lessThanOrEqualTo(3), reason: 'at $top');
          }
        },
        skip: skipProperGlassTests,
        tags: copies ? 'composer' : null,
      );
    }
  }
}
