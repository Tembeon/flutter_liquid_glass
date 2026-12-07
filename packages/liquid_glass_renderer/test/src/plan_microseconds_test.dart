import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/composer/composer_install.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_frames.dart';

// A page of [boundaries] repaint boundaries, two layers each, under a filter
// that moves by [at] and a glass that holds still.
Widget _page(int boundaries, ValueNotifier<double> at) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      _Counted(
        child: Wrap(
          children: [
            for (var i = 0; i < boundaries; i++)
              RepaintBoundary(
                child: SizedBox.square(
                  dimension: 2,
                  child: ColoredBox(color: Color(0xFF000000 + i * 997)),
                ),
              ),
          ],
        ),
      ),
      ValueListenableBuilder(
        valueListenable: at,
        builder: (context, x, _) => Positioned(
          left: 20 + x,
          top: 40,
          child: const SizedBox(
            width: 120,
            height: 60,
            child: LiquidGlassBackdropFilter(
              effect: LiquidGlassFilterEffect.frost(sigma: 8),
              child: SizedBox.expand(),
            ),
          ),
        ),
      ),
      const Positioned(
        left: 200,
        top: 140,
        child: LiquidGlassLayer(
          child: LiquidGlass(
            shape: LiquidRoundedSuperellipse(radius: 20),
            child: SizedBox(width: 120, height: 60),
          ),
        ),
      ),
    ],
  ),
);

// The fewest microseconds the view's planner takes a frame over a page of
// [boundaries], the filter moving each frame, after frames that warm it up:
// every frame plans the same work, and the fastest is the one no other
// process on the machine slowed down.
Future<int> _planMicroseconds(WidgetTester tester, int boundaries) async {
  final at = ValueNotifier<double>(0);
  addTearDown(at.dispose);
  await tester.pumpWidget(_page(boundaries, at));
  final census = GlassFrames.debugAllUnder(
    tester.binding.rootPipelineOwner,
  ).single.census;
  final micros = <int>[];
  for (var frame = 0; frame < 50; frame++) {
    final before = census.planMicroseconds;
    at.value = (frame % 7) * 0.5;
    await tester.pump();
    if (frame >= 10) micros.add(census.planMicroseconds - before);
  }
  await tester.pumpWidget(const SizedBox());
  return micros.reduce(min);
}

// Counts the times a planner reads the page's layers.
final class _CountingLayer extends ContainerLayer {
  static int planned = 0;

  @override
  Layer? get firstChild {
    final frames = GlassFrames.debugAllUnder(
      RendererBinding.instance.rootPipelineOwner,
    );
    if (frames.any((frames) => frames.debugInPlan)) planned++;
    return super.firstChild;
  }
}

class _Counted extends SingleChildRenderObjectWidget {
  const _Counted({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderCounted();
}

class _RenderCounted extends RenderProxyBox {
  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    final layer = this.layer ??= _CountingLayer();
    context.pushLayer(layer, super.paint, offset);
  }
}

void main() {
  testWidgets('with no composer, a frame plans without reading the layers '
      'around its glass', (tester) async {
    if (debugGlassComposerInstalled) {
      debugUninstallGlassComposer();
      addTearDown(installLiquidGlassComposer);
    }
    _CountingLayer.planned = 0;
    await _planMicroseconds(tester, 3000);
    expect(_CountingLayer.planned, 0);
  });

  testWidgets('the composer plans a frame of 6000 layers in under a quarter '
      'of a microsecond a layer', (tester) async {
    await _planMicroseconds(tester, 3000);
    expect(await _planMicroseconds(tester, 3000), lessThan(6012 ~/ 4));
  }, tags: 'composer');
}
