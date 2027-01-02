import 'dart:async';

import 'package:liquid_glass_test/undrawn_frames.dart';

/// The tests of this folder read no frame off the screen: those that look at
/// pixels take a picture of their own.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  leaveFramesUndrawn();
  await testMain();
}
