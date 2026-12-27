// The renderer loads what fused glass draws with soon after the first frame, on
// a page that moves too: a menu opened then waits for no shader.
// ignore_for_file: invalid_use_of_internal_member

@Tags(['alone'])
library;

import 'dart:async';

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/rendering/flutter_gpu_geometry_renderer_native.dart';
import 'package:liquid_glass_renderer/src/rendering/full_glass.dart';
import 'package:liquid_glass_renderer/src/rendering/shader_programs.dart';

Set<String> _loaded() => {
  for (final program in FullGlass.programs)
    if (GlassShaderPrograms.cached(program) != null) program,
};

void main() {
  testWidgets('a menu opened two seconds after the launch loads nothing', (
    tester,
  ) async {
    await tester.pumpWidget(
      GlassTestApp(
        renderer: const LiquidGlassRenderer(),
        home: Center(
          child: GlassMenuAnchor(
            menuChildren: [
              for (final title in ['Copy', 'Move', 'Share'])
                GlassMenuItem(title: title, onPressed: () {}),
            ],
            builder: (context, controller, child) => GlassButton(
              onPressed: controller.open,
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    var done = false;
    unawaited(
      (FullGlass.state.value as FullGlassReady).loadOthersAtRest().whenComplete(
        () => done = true,
      ),
    );
    Future<void> frame() async {
      tester.binding.scheduleFrame();
      await tester.pump(const Duration(microseconds: 16667));
      tester.binding.scheduleFrame();
    }

    for (var i = 0; i < 2 * 60; i++) {
      await frame();
    }
    final programs = _loaded();
    final pipelines = FlutterGpuGeometryRenderer.debugPipelineCount;
    expect(programs.length, lessThan(FullGlass.programs.length ~/ 3));
    expect(pipelines, lessThan(3));

    await tester.tap(find.text('Open'));
    for (var i = 0; i < 60; i++) {
      await frame();
    }
    expect(find.text('Copy').hitTestable(), findsOneWidget);
    expect(_loaded(), programs);
    expect(FlutterGpuGeometryRenderer.debugPipelineCount, pipelines);

    while (!done) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  });
}
