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

// How many listings of a page's layers ([_listMicroseconds]) a plan of it may
// take.
const _budget = 6;

// The fewest microseconds the view's planner takes a frame over a page of
// [boundaries], the filter moving each frame, after frames that warm it up,
// and the fewest a listing of the same layers takes, one after each of those
// frames: every frame plans the same work, the fastest is the one no other
// process on the machine slowed down, and a listing taken between the same
// frames meets the same machine. Two hundred frames, as a busy machine slowed
// each of forty in a row, while the compiler still worked on the plan's code,
// and up to two thousand while the plan is over its [_budget], as a CI runner
// had not compiled it by the end of two hundred: a plan that costs too much
// stays over it however long it runs.
Future<({int plan, int listing})> _planMicroseconds(
  WidgetTester tester,
  int boundaries,
) async {
  final at = ValueNotifier<double>(0);
  addTearDown(at.dispose);
  await tester.pumpWidget(_page(boundaries, at));
  final census = GlassFrames.debugAllUnder(
    tester.binding.rootPipelineOwner,
  ).single.census;
  final root = tester.binding.renderViews.single.debugLayer!;
  final plans = <int>[];
  final listings = <int>[];
  bool over() => plans.reduce(min) >= _budget * listings.reduce(min);
  for (var frame = 0; frame < 210 || (frame < 2010 && over()); frame++) {
    final before = census.planMicroseconds;
    at.value = (frame % 7) * 0.5;
    await tester.pump();
    if (frame >= 10) {
      plans.add(census.planMicroseconds - before);
      listings.add(_listMicroseconds(root));
    }
  }
  await tester.pumpWidget(const SizedBox());
  return (plan: plans.reduce(min), listing: listings.reduce(min));
}

// A layer as a listing notes it.
class _Node(final Layer layer, final Offset at) {
  final List<_Node> children = [];
}

// The microseconds it takes to list every layer under [root] by where it is
// and by what is in it, as whatever plans a frame has to.
int _listMicroseconds(Layer root) {
  final watch = Stopwatch()..start();
  final nodes = Map<Layer, _Node>.identity();
  _Node list(Layer layer, Offset at) {
    final node = nodes[layer] = _Node(layer, at);
    if (layer is ContainerLayer) {
      final to = layer is OffsetLayer ? at + layer.offset : at;
      for (var child = layer.firstChild; child != null;) {
        node.children.add(list(child, to));
        child = child.nextSibling;
      }
    }
    return node;
  }

  list(root, Offset.zero);
  watch.stop();
  assert(nodes.length > 1, 'The page has no layers.');
  return watch.elapsedMicroseconds;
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

  // The budget is a multiple of the same work a layer on the same machine, not
  // a number of microseconds, as a shared CI runner slows both alike. The work
  // takes memory as a plan does: against a bare walk of the layers a plan took
  // 7 of them on an M-series Mac, 11 to 20 on four x86 cores and up to 29 on a
  // busy runner, where the walk ran in 46 us or in 134 us by how the compiler
  // had left it. A plan takes 1.7 to 3.1 listings on those cores, alone and
  // beside three busy processes (2026-12-26).
  testWidgets('the composer plans a frame of 6000 layers in under $_budget '
      'listings of them', (tester) async {
    await _planMicroseconds(tester, 3000);
    final (:plan, :listing) = await _planMicroseconds(tester, 3000);
    expect(
      plan,
      lessThan(_budget * max(listing, 1)),
      reason: 'planned in $plan us, listed in $listing us',
    );
  }, tags: 'composer');
}
