import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Puts Flutter's debug variables back after every test: one that fails
/// between setting a variable and putting it back fails alone. With the
/// platform or `debugPrint` of a failed test left on, flutter_test fails every
/// test after it in the file, "The value of a foundation debug variable was
/// changed by the test", and the log hides the one that broke.
///
/// A test that passes puts back what it sets itself, as flutter_test checks at
/// the end of its body, before any tear down.
void restoreDebugState() => setUp(() {
  final print = debugPrint;
  final platform = debugDefaultTargetPlatformOverride;
  final rebuilt = debugOnRebuildDirtyWidget;
  final painted = debugOnProfilePaint;
  final shadows = debugDisableShadows;
  addTearDown(() {
    debugPrint = print;
    debugDefaultTargetPlatformOverride = platform;
    debugOnRebuildDirtyWidget = rebuilt;
    debugOnProfilePaint = painted;
    debugDisableShadows = shadows;
  });
});
