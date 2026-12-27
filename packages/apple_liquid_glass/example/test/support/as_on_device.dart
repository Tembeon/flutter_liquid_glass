import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/src/composer/frame_report.dart'
    show countAsOnDevice;

/// Has the glass of the running test be planned and counted as on a device,
/// where an image holds every pass submitted before it. Whether one does in
/// `flutter_tester` depends on the version of Flutter.
void countGlassAsOnDevice() => addTearDown(countAsOnDevice());
