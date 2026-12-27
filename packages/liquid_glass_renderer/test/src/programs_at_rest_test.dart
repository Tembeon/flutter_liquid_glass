// What the first glass left unloaded follows once the app rests, so that no
// later glass waits for a shader. What glass draws with as it fuses comes first
// and does not wait for a page that never rests: a menu opens soon after the
// launch.
@Tags(['alone'])
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/rendering/final_shader_variant.dart';
import 'package:liquid_glass_renderer/src/rendering/flutter_gpu_geometry_renderer_native.dart';
import 'package:liquid_glass_renderer/src/rendering/full_glass.dart';
import 'package:liquid_glass_renderer/src/rendering/shader_programs.dart';

import 'shared.dart';

Set<String> _loaded() => {
  for (final program in FullGlass.programs)
    if (GlassShaderPrograms.cached(program) != null) program,
};

int get _pipelines => FlutterGpuGeometryRenderer.debugPipelineCount;

int _held() => _loaded().length + _pipelines;

void main() {
  testWidgets('what fused glass draws with loads while the page moves, the '
      'others one at a time once it rests', (tester) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            const Positioned.fill(child: ColoredBox(color: Color(0xFF3A6EA5))),
            glassButton(110, 80),
          ],
        ),
      ),
    );
    final first = _loaded();
    expect(_pipelines, 0);
    var done = false;
    unawaited(
      (FullGlass.state.value as FullGlassReady).loadOthersAtRest().whenComplete(
        () => done = true,
      ),
    );

    Future<void> move(Duration time) async {
      const frame = Duration(microseconds: 16667);
      for (var moved = Duration.zero; moved < time; moved += frame) {
        final held = _held();
        tester.binding.scheduleFrame();
        await tester.pump(frame);
        tester.binding.scheduleFrame();
        expect(_held() - held, lessThanOrEqualTo(1));
      }
    }

    await move(const Duration(milliseconds: 400));
    expect(_held(), first.length, reason: 'the page may rest soon');
    await move(const Duration(milliseconds: 1600));
    final fused = FinalShaderVariant
        .all[FinalShaderVariant.indexOf(
          FinalShaderKind.single,
          FinalShaderModels.all,
        )]
        .assetKey;
    expect(_loaded().difference(first), {fused});
    expect(_pipelines, 2, reason: 'the shapes and the field');
    await move(const Duration(seconds: 3));
    expect(_held(), first.length + 3);

    await tester.pump(const Duration(milliseconds: 100));
    while (!done) {
      final held = _held();
      await tester.pump(const Duration(milliseconds: 100));
      expect(_held() - held, lessThanOrEqualTo(1));
    }
    expect(_loaded(), FullGlass.programs.toSet());
    // Shapes, paths and fields, each without looks, with the tint and with the
    // whole look, or with one target alone.
    expect(
      _pipelines,
      FlutterGpuGeometryRenderer.debugBackend == 'openGLES' ? 3 + 3 * 4 : 3 * 3,
    );
  }, skip: skipProperGlassTests);
}
