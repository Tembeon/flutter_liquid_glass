@Tags(['composer'])
library;

import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/rendering.dart';
import 'package:liquid_glass_renderer/src/composer/glass_composer.dart';
import 'package:liquid_glass_renderer/src/rendering/full_glass.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_frames.dart';
import 'package:liquid_glass_renderer/src/rendering/opacity_pass_seed.dart';

const _glass = LiquidGlassLayer(
  child: LiquidGlass(
    shape: LiquidRoundedSuperellipse(radius: 20),
    child: SizedBox(width: 100, height: 60),
  ),
);

/// Glass over a [child] faded as a scroll view's edge fades its content.
Widget _page({required Widget child}) => LiquidGlassTheme(
  data: const LiquidGlassThemeData(
    fallback: LiquidGlassFallback.always,
    standIn: LiquidGlassStandIn.fake,
  ),
  child: Stack(
    textDirection: TextDirection.ltr,
    children: [
      _Masked(child: child),
      const Center(child: _glass),
    ],
  ),
);

class _Masked extends SingleChildRenderObjectWidget {
  const _Masked({super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMasked();
}

class _RenderMasked extends RenderProxyBox {
  final _layer = LayerHandle<LiquidGlassSeededMaskLayer>();

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    final bounds = offset & size;
    final layer = (_layer.layer ??= LiquidGlassSeededMaskLayer())
      ..fades = [
        LiquidGlassMaskFade(
          rect: bounds.topLeft & Size(size.width, 40),
          shader: ui.Gradient.linear(Offset.zero, const Offset(0, 40), const [
            Color(0xFF000000),
            Color(0x00000000),
          ]),
        ),
      ]
      ..seedClip = bounds;
    context.pushLayer(layer, super.paint, offset);
  }

  @override
  void dispose() {
    _layer.layer = null;
    super.dispose();
  }
}

class _EngineLayer extends Fake
    implements
        ui.ClipRectEngineLayer,
        ui.ShaderMaskEngineLayer,
        ui.BackdropFilterEngineLayer {
  @override
  void dispose() {}
}

/// Notes how a mask layer fades: by a seed of its backdrop, or by a mask.
class _Scene extends Fake implements ui.SceneBuilder {
  final passes = <String>[];

  @override
  ui.ClipRectEngineLayer pushClipRect(
    Rect rect, {
    Clip clipBehavior = Clip.antiAlias,
    ui.ClipRectEngineLayer? oldLayer,
  }) => _EngineLayer();

  @override
  ui.ShaderMaskEngineLayer pushShaderMask(
    Shader shader,
    Rect maskRect,
    BlendMode blendMode, {
    ui.ShaderMaskEngineLayer? oldLayer,
    FilterQuality filterQuality = FilterQuality.low,
  }) {
    passes.add('mask');
    return _EngineLayer();
  }

  @override
  ui.BackdropFilterEngineLayer pushBackdropFilter(
    ui.ImageFilter filter, {
    BlendMode blendMode = BlendMode.srcOver,
    ui.BackdropFilterEngineLayer? oldLayer,
    int? backdropId,
  }) {
    passes.add('seed');
    return _EngineLayer();
  }

  @override
  void addPicture(
    Offset offset,
    ui.Picture picture, {
    bool isComplexHint = false,
    bool willChangeHint = false,
  }) {}

  @override
  void addRetained(ui.EngineLayer retainedLayer) {}

  @override
  void pop() {}
}

List<String> _passes(WidgetTester tester) {
  final scene = _Scene();
  tester.layers.whereType<LiquidGlassSeededMaskLayer>().single.addToScene(
    scene,
  );
  return scene.passes;
}

GlassComposer _composer() =>
    GlassFrames.debugAllUnder(
          RendererBinding.instance.rootPipelineOwner,
        ).single.debugPlanner
        as GlassComposer;

void main() {
  final apart = debugReadsApart;
  final seeds = debugSeedsOpacities;
  setUp(() => debugReadsApart = debugSeedsOpacities = true);
  tearDown(() {
    debugReadsApart = apart;
    debugSeedsOpacities = seeds;
  });

  testWidgets('no frame is planned where a plan decides nothing', (
    tester,
  ) async {
    await tester.pumpWidget(_page(child: const SizedBox.expand()));
    expect(_composer().debugPlan, isNull);

    LiquidGlassFrameReport? report;
    void listen(LiquidGlassFrameReport next) => report = next;
    LiquidGlassFrameReports.addListener(listen);
    addTearDown(() => LiquidGlassFrameReports.removeListener(listen));
    await tester.pumpWidget(_page(child: const SizedBox(width: 10)));
    await tester.pump();
    expect(report, isNotNull);
    expect(_composer().debugPlan, isNotNull);
  });

  testWidgets('a frame is planned where reads share a backdrop', (
    tester,
  ) async {
    debugReadsApart = false;
    await tester.pumpWidget(_page(child: const SizedBox.expand()));
    expect(_composer().debugPlan, isNotNull);
  });

  testWidgets('a mask seeds with no plan only while it holds a read', (
    tester,
  ) async {
    await tester.pumpWidget(
      _page(child: const RepaintBoundary(child: SizedBox.expand())),
    );
    expect(_passes(tester), ['mask']);

    await tester.pumpWidget(
      _page(
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 4, sigmaY: 4),
          child: const SizedBox.expand(),
        ),
      ),
    );
    expect(_passes(tester).first, 'seed');

    await tester.pumpWidget(_page(child: const Center(child: _glass)));
    expect(_passes(tester).first, 'seed');

    await tester.pumpWidget(_page(child: const SizedBox.expand()));
    expect(_passes(tester), ['mask']);
  });
}
