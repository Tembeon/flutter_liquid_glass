import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/rendering/flutter_gpu_geometry_renderer_native.dart'
    as native;
import 'package:liquid_glass_renderer/src/rendering/flutter_gpu_geometry_renderer_web.dart'
    as web;

// Compiling this file on the host keeps the web stub compiling, and naming
// each member the library calls on both classes keeps their names in step.

/// Each member the library calls, on the web stub and on the native class.
final libraryCalls = <(Object, Object)>[
  (web.GeometryBundle.load, native.GeometryBundle.load),
  (() => web.GeometryBundle.hasContext, () => native.GeometryBundle.hasContext),
  (
    (web.GeometryBundle bundle) => bundle.deviceClass,
    (native.GeometryBundle bundle) => bundle.deviceClass,
  ),
  (
    (web.GeometryBundle bundle) => bundle.fusedPipelines,
    (native.GeometryBundle bundle) => bundle.fusedPipelines,
  ),
  (
    (web.GeometryBundle bundle) => bundle.pipelines,
    (native.GeometryBundle bundle) => bundle.pipelines,
  ),
  (
    web.FlutterGpuGeometryRenderer.new,
    native.FlutterGpuGeometryRenderer.new,
  ),
  (
    web.FlutterGpuGeometryRenderer.flush,
    native.FlutterGpuGeometryRenderer.flush,
  ),
  (
    ({bool? waits}) => web.FlutterGpuGeometryRenderer.debugPassesWait = waits,
    ({bool? waits}) =>
        native.FlutterGpuGeometryRenderer.debugPassesWait = waits,
  ),
  (
    web.FlutterGpuGeometryRenderer.rasterMayMove,
    native.FlutterGpuGeometryRenderer.rasterMayMove,
  ),
  (
    () => web.FlutterGpuGeometryRenderer.atlasTableFilter,
    () => native.FlutterGpuGeometryRenderer.atlasTableFilter,
  ),
  (
    (web.FlutterGpuGeometryRenderer r) => r.releaseAtlas,
    (native.FlutterGpuGeometryRenderer r) => r.releaseAtlas,
  ),
  (
    (web.FlutterGpuGeometryRenderer r) => r.dispose,
    (native.FlutterGpuGeometryRenderer r) => r.dispose,
  ),
  (
    (web.FlutterGpuGeometryRenderer r) => r.renderAtlas,
    (native.FlutterGpuGeometryRenderer r) => r.renderAtlas,
  ),
];

void main() {
  test('the web stub loads no bundle', () async {
    await expectLater(web.GeometryBundle.load(), throwsUnsupportedError);
  });
}
