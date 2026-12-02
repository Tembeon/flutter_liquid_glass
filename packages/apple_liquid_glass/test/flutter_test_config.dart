import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/composer.dart';
import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';
import 'package:liquid_glass_renderer/widgets.dart';

/// Installs the renderer's composer, as this package's glass does, for the
/// tests that draw the renderer's own widgets too, and loads full glass
/// once, outside any test's fake clock: a load a layer starts inside one
/// never settles there, and a later test awaiting it would wait forever. A
/// test turns the renderer's copies on or sets its policy freely: after it
/// they are what they were before any test ran.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  installLiquidGlassComposer();
  await precacheLiquidGlass();
  final copies = debugLiquidGlassReadsCopies;
  final policy = debugGlassPolicy;
  tearDown(() {
    debugLiquidGlassReadsCopies = copies;
    debugGlassPolicy = policy;
  });
  await testMain();
}
