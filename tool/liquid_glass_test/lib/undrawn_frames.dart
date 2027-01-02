/// Keeps flutter_tester from drawing the frames no test looks at
/// (`leaveFramesUndrawn`).
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

/// Leaves the frames of the tests it is called for undrawn, from a
/// `flutter_test_config.dart`.
///
/// flutter_tester draws every frame on the processor, on up to 16 threads,
/// into a surface nothing can read: the pixels a test reads are drawn apart
/// from it, by `toImage` or `toImageSync`. A page of glass takes most of a
/// test's time so. All that comes before the drawing stays: the frame is
/// built, laid out, painted and composed, and the Flutter GPU passes it
/// submits run.
///
/// With DRAW_FRAMES=true in the environment the frames are drawn, as the
/// engine draws them for an app: a run now and then holds that it can.
void leaveFramesUndrawn() {
  if (Platform.environment['DRAW_FRAMES'] == 'true') return;
  // In a setUpAll, for a test file that has a binding of its own to set it up
  // first.
  setUpAll(() {
    final dispatcher =
        TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher;
    dispatcher.addTestView(
      _UndrawnView(
        view: ui.PlatformDispatcher.instance.implicitView!,
        platformDispatcher: dispatcher,
        display: dispatcher.implicitView!.display,
      ),
    );
  });
}

class _UndrawnView({
  required super.view,
  required super.platformDispatcher,
  required super.display,
}) extends TestFlutterView {
  @override
  void render(ui.Scene scene, {ui.Size? size}) {}
}
