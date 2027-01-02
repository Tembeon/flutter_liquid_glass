import 'dart:async';

import 'package:apple_liquid_glass/motion.dart' show MotionClock;
import 'package:apple_liquid_glass/src/surfaces/island.dart'
    show debugCheckIslandRecords;
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/rendering.dart';
import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';
import 'package:liquid_glass_renderer/src/rendering/flutter_gpu_geometry_renderer.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_frames.dart';
import 'package:liquid_glass_renderer/widgets.dart';
import 'package:liquid_glass_test/undrawn_frames.dart';

import 'support/debug_state.dart';

/// Installs the renderer's composer, as this package's glass does, for the
/// tests that draw the renderer's own widgets too, and loads full glass
/// once, outside any test's fake clock: a load a layer starts inside one
/// never settles there, and a later test awaiting it would wait forever. A
/// test turns the renderer's copies on or sets its policy freely: after it
/// they are what they were before any test ran. An image a test takes shows the
/// frame as the screen does. Glass containers check, after
/// every frame, that a frame that marked no change moved no island. Every
/// test starts on a fresh motion clock, so values still moving and actions
/// scheduled in one test never carry over to the next, and on glass that draws
/// the same to the bit whatever the tests before it drew.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  debugCheckIslandRecords = true;
  installLiquidGlassComposer();
  await precacheLiquidGlass();
  await FlutterGpuGeometryRenderer.debugLearnPassOrder();
  debugPlansImagesAsFrames = true;
  final copies = debugLiquidGlassReadsCopies;
  final policy = debugGlassPolicy;
  leaveFramesUndrawn();
  setUp(MotionClock.debugReset);
  setUp(debugResetLiquidGlass);
  restoreDebugState();
  tearDown(() {
    debugLiquidGlassReadsCopies = copies;
    debugGlassPolicy = policy;
  });
  await testMain();
}
