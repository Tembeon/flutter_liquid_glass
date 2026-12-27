// The scenes of the accessibility matrix, left as they stand and with the app
// going a few frames after their page: neither leaves an object that was to be
// disposed. The controls are held to the same by the conformance suite.
@Tags(['alone'])
library;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';

import 'support/accessibility_scenes.dart';

void main() {
  // Leaks are tracked in every test of the process from here on, and collected
  // once the last has run: a leak fails the file then.
  LeakTesting.enable();
  LeakTracking.warnForUnsupportedPlatforms = false;
  final tracked = LeakTesting.settings.withTrackedAll();

  for (final MapEntry(key: name, value: scene) in accessibilityScenes.entries) {
    for (final cut in [false, true]) {
      testWidgets('$name leaves nothing behind'
          '${cut ? ' as its page and then the app go' : ''}', (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        await tester.pumpWidget(
          GlassTestApp(home: Builder(builder: (context) => scene.page())),
        );
        await tester.settleMotion();
        await scene.enter?.call(tester);
        if (cut) {
          await tester.pumpWidget(const GlassTestApp(home: SizedBox()));
          await tester.pumpMotionFrames(3);
          await tester.pumpWidget(const SizedBox());
        }
        await scene.leave?.call(tester);
        await tester.pumpWidget(const SizedBox());
        await tester.settleMotion();
        expect(MotionClock.instance.isIdle, isTrue);
      }, experimentalLeakTesting: tracked);
    }
  }
}
