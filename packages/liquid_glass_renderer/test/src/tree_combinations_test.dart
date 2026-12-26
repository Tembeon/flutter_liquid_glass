// What a layer around glass, or under it, has the composer's glass read: a
// copy where the composer can draw one, and the backdrop where it cannot.
// Never nothing, and never an error. Where a type is new to the composer it
// reads the backdrop.
@Tags(['composer'])
library;

import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/src/rendering/liquid_glass_render_object.dart';

import 'shared.dart';

const _copy = SiteReads.copy;
const _backdrop = SiteReads.backdrop;

Shader _fade(Rect rect) => const LinearGradient(
  colors: [Color(0xFFFFFFFF), Color(0x40FFFFFF)],
).createShader(rect);

final _link = LayerLink();

/// Each widget round glass or content, with what glass inside it reads and
/// what glass painted over it reads.
final _around =
    <
      String,
      (
        Widget Function(Widget child), {
        SiteReads inside,
        SiteReads over,
      })
    >{
      'an Opacity': (
        (child) => Opacity(opacity: 0.5, child: child),
        inside: _copy,
        over: _copy,
      ),
      'a SliverOpacity': (
        (child) => CustomScrollView(
          slivers: [
            SliverOpacity(
              opacity: 0.5,
              sliver: SliverToBoxAdapter(
                child: SizedBox(height: 200, child: child),
              ),
            ),
          ],
        ),
        inside: _copy,
        over: _copy,
      ),
      'a scale': (
        (child) => Transform.scale(scale: 0.5, child: child),
        inside: _copy,
        over: _copy,
      ),
      'a turn': (
        (child) => Transform.rotate(angle: 0.1, child: child),
        inside: _backdrop,
        over: _copy,
      ),
      'a mirror': (
        (child) => Transform.flip(flipX: true, child: child),
        inside: _backdrop,
        over: _copy,
      ),
      'a perspective': (
        (child) => Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.002)
            ..rotateY(0.5),
          child: child,
        ),
        inside: _backdrop,
        over: _copy,
      ),
      'a color filter': (
        (child) => ColorFiltered(
          colorFilter: const ColorFilter.mode(
            Color(0xFFFF0000),
            BlendMode.modulate,
          ),
          child: child,
        ),
        inside: _copy,
        over: _copy,
      ),
      'an image filter': (
        (child) => ImageFiltered(
          imageFilter: ui.ImageFilter.blur(sigmaX: 2, sigmaY: 2),
          child: child,
        ),
        inside: _copy,
        over: _copy,
      ),
      'a shader mask': (
        (child) => ShaderMask(shaderCallback: _fade, child: child),
        inside: _copy,
        over: _copy,
      ),
      'a backdrop filter': (
        (child) => BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 3, sigmaY: 3),
          child: child,
        ),
        inside: _backdrop,
        over: _backdrop,
      ),
      'a clip that saves a layer': (
        (child) => ClipRRect(
          borderRadius: BorderRadius.circular(30),
          clipBehavior: Clip.antiAliasWithSaveLayer,
          child: child,
        ),
        inside: _copy,
        over: _copy,
      ),
      'a follower': (
        (child) => Stack(
          children: [
            Positioned(
              left: 7,
              top: 9,
              child: CompositedTransformTarget(
                link: _link,
                child: const SizedBox.square(dimension: 3),
              ),
            ),
            Positioned.fill(
              child: CompositedTransformFollower(link: _link, child: child),
            ),
          ],
        ),
        inside: _copy,
        over: _copy,
      ),
      'an annotated region': (
        (child) => AnnotatedRegion<int>(value: 1, child: child),
        inside: _copy,
        over: _copy,
      ),
      "a package's layer": (
        (child) => _Pushed(layer: _PackageLayer.new, child: child),
        inside: _backdrop,
        over: _backdrop,
      ),
    };

/// Each layer with no children under glass, with what the glass reads.
final _leaves = <String, (Layer Function(Rect rect), SiteReads)>{
  'a texture': ((rect) => TextureLayer(rect: rect, textureId: 1), _copy),
  'a platform view': (
    (rect) => PlatformViewLayer(rect: rect, viewId: 1),
    _backdrop,
  ),
  'the performance overlay': (
    (rect) => PerformanceOverlayLayer(overlayRect: rect, optionsMask: 0),
    _backdrop,
  ),
  "a package's picture": (_PackagePicture.new, _backdrop),
};

void main() {
  setUp(() => debugLiquidGlassReadsCopies = true);

  Future<void> show(WidgetTester tester, List<Widget> children) async {
    useView(tester, const Size(300, 200));
    final page = Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: Color(0xFF204080))),
          ...children,
        ],
      ),
    );
    // A package's type is learned in the first frame that shows it.
    await tester.pumpWidget(page);
    await tester.pump();
    expect(tester.takeException(), isNull);
  }

  for (final MapEntry(key: name, value: (wrap, :inside, :over))
      in _around.entries) {
    testWidgets('glass inside $name reads the ${inside.name}', (tester) async {
      await show(tester, [
        Positioned.fill(child: wrap(Stack(children: [glassButton(110, 80)]))),
      ]);
      expect(glassLayerOf(tester).planned, inside);
    }, skip: skipProperGlassTests);

    testWidgets('glass over $name reads the ${over.name}', (tester) async {
      await show(tester, [
        Positioned.fill(
          child: wrap(
            const Center(
              child: SizedBox(
                width: 160,
                height: 90,
                child: ColoredBox(color: Color(0xFFF0C040)),
              ),
            ),
          ),
        ),
        glassButton(110, 80),
      ]);
      expect(glassLayerOf(tester).planned, over);
    }, skip: skipProperGlassTests);
  }

  for (final MapEntry(key: name, value: (layer, reads)) in _leaves.entries) {
    testWidgets('glass over $name reads the ${reads.name}', (tester) async {
      await show(tester, [
        Positioned(
          left: 70,
          top: 60,
          width: 160,
          height: 90,
          child: _Added(layer: layer),
        ),
        glassButton(110, 80),
      ]);
      expect(glassLayerOf(tester).planned, reads);
    }, skip: skipProperGlassTests);
  }
}

class _PackageLayer extends OffsetLayer {}

// Draws other than its fields say.
class _PackagePicture extends PictureLayer {
  _PackagePicture(super.canvasBounds) {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(canvasBounds, Paint());
    picture = recorder.endRecording();
  }
}

class _Pushed extends SingleChildRenderObjectWidget {
  const _Pushed({required this.layer, super.child});

  final ContainerLayer Function() layer;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderPushed(layer);
}

class _RenderPushed extends RenderProxyBox {
  _RenderPushed(this._make);

  final ContainerLayer Function() _make;

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) =>
      context.pushLayer(layer ??= _make(), super.paint, offset);
}

class _Added extends LeafRenderObjectWidget {
  const _Added({required this.layer});

  final Layer Function(Rect rect) layer;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderAdded(layer);
}

class _RenderAdded extends RenderBox {
  _RenderAdded(this._make);

  final Layer Function(Rect rect) _make;

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) =>
      context.addLayer(_make(offset & size));
}
