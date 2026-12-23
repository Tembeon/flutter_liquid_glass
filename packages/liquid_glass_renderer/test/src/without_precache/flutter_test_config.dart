import 'dart:async';

import 'package:liquid_glass_renderer/src/rendering/shaders.dart';

/// Runs the tests of this folder as an app's run that loads full glass in no
/// `flutter_test_config.dart`: the first glass on screen starts the load.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  isLocalTest = true;
  await testMain();
}
