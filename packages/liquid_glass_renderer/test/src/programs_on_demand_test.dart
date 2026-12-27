// An app starts with the programs and the geometry's pipelines its first glass
// draws with: the engine compiles each it loads, and the first frame waits for
// all of them.
@Tags(['alone'])
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/rendering/final_shader_variant.dart';
import 'package:liquid_glass_renderer/src/rendering/flutter_gpu_geometry_renderer_native.dart';
import 'package:liquid_glass_renderer/src/rendering/full_glass.dart';
import 'package:liquid_glass_renderer/src/rendering/liquid_glass_layer.dart';
import 'package:liquid_glass_renderer/src/rendering/shader_programs.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

import 'shared.dart';

Set<String> _loaded() => {
  for (final program in FullGlass.programs)
    if (GlassShaderPrograms.cached(program) != null) program,
};

int get _pipelines => FlutterGpuGeometryRenderer.debugPipelineCount;

Widget _scene([List<Widget> glass = const []]) => Directionality(
  textDirection: TextDirection.ltr,
  child: Stack(
    children: [
      const Positioned.fill(child: ColoredBox(color: Color(0xFF3A6EA5))),
      glassButton(110, 80),
      ...glass,
    ],
  ),
);

final Widget _fused = Positioned(
  left: 20,
  top: 200,
  width: 200,
  height: 60,
  child: RawGlassLayer(
    settings: const GlassOptics.ios27Regular(),
    child: LiquidGlassBlendGroup(
      child: Row(
        children: [
          for (var shape = 0; shape < 2; shape++)
            const Expanded(
              child: RawGlass(
                shape: LiquidRoundedSuperellipse(radius: 20),
                child: SizedBox.expand(),
              ),
            ),
        ],
      ),
    ),
  ),
);

void main() {
  // First: a program that loaded stays loaded.
  testWidgets('the first glass loads the programs it draws with and no '
      'other', (tester) async {
    expect(_loaded(), hasLength(1), reason: 'loading full glass asks for one');
    await tester.pumpWidget(_scene());
    await tester.pump();
    final drawn = FinalShaderVariant
        .all[glassLayerOf(tester).debugBackdropDraw.variant]
        .assetKey;
    expect(
      _loaded().where(FinalShaderVariant.assetKeys.contains),
      {drawn},
    );
    expect(_loaded().length, lessThan(FullGlass.programs.length ~/ 3));
  }, skip: skipProperGlassTests);

  testWidgets('the first atlas makes the pipeline it draws with and no '
      'other', (tester) async {
    await tester.pumpWidget(_scene());
    expect(_pipelines, 0, reason: 'glass of one shape draws no atlas');
    await tester.pumpWidget(_scene([_fused]));
    await tester.pump();
    expect(_pipelines, 1);
  }, skip: skipProperGlassTests);

  testWidgets('the others load one at a time while no frame is asked for', (
    tester,
  ) async {
    await tester.pumpWidget(_scene());
    unawaited((FullGlass.state.value as FullGlassReady).loadOthersAtRest());
    int held() => _loaded().length + _pipelines;
    var loaded = held();

    for (var frame = 0; frame < 5; frame++) {
      tester.binding.scheduleFrame();
      await tester.pump(const Duration(milliseconds: 100));
      expect(held(), loaded, reason: 'the page moves');
    }
    await tester.pump(const Duration(milliseconds: 100));
    expect(held(), loaded, reason: 'what the GPU blends is asked first');
    while (_loaded().length < FullGlass.programs.length) {
      await tester.pump(const Duration(milliseconds: 100));
      expect(held(), ++loaded);
    }
    // Shapes, paths and fields, each without looks, with the tint and with the
    // whole look, or with one target alone: the first was made by the atlas.
    final pipelines = FlutterGpuGeometryRenderer.debugBackend == 'openGLES'
        ? 3 + 3 * 4
        : 3 * 3;
    await tester.pump(const Duration(milliseconds: 100));
    while (_pipelines < pipelines) {
      await tester.pump(const Duration(milliseconds: 100));
      expect(held(), ++loaded);
    }
    await tester.pump(const Duration(milliseconds: 500));
    expect(held(), loaded);
  }, skip: skipProperGlassTests);
}
