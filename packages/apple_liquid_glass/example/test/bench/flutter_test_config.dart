import 'dart:async';

import 'package:liquid_glass_renderer/src/rendering/flutter_gpu_geometry_renderer.dart';

/// Has these tests count what a phone draws, where an image holds every pass
/// submitted before it. Whether one does in `flutter_tester` depends on the
/// version of Flutter, and until the renderer has learned that, which takes a
/// slow machine longer, it draws some images twice.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  FlutterGpuGeometryRenderer.debugPassesWait = false;
  await testMain();
}
