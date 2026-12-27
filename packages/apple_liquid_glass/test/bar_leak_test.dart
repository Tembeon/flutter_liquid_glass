@Tags(['alone'])
library;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';

// Leaks are tracked in every test of a process that turns them on, and are
// collected once the last has run: a file and a process of its own.
void main() {
  LeakTesting.enable();
  LeakTracking.warnForUnsupportedPlatforms = false;

  testWidgets(
    'a bar taken off the screen leaks nothing',
    experimentalLeakTesting: LeakTesting.settings.withTrackedAll(),
    (tester) async {
      GlassTestWindows.iPhone.apply(tester);
      await tester.pumpWidget(
        GlassTestApp(
          home: GlassPageScaffold(
            navigationBar: GlassNavigationBar(
              title: const Text('Page'),
              leading: [
                GlassBarItem(
                  icon: const SizedBox.square(dimension: 22),
                  semanticLabel: 'Close',
                  onPressed: () {},
                ),
              ],
              trailing: [
                GlassBarItem(
                  icon: const SizedBox.square(dimension: 22),
                  semanticLabel: 'Look',
                  menuChildren: [
                    GlassMenuItem(title: 'First', onPressed: () {}),
                    const GlassMenuItem(title: 'Second'),
                  ],
                ),
                GlassBarButton(label: const Text('Edit'), onPressed: () {}),
              ],
            ),
            child: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpMotionFrames(12);
      expect(find.bySemanticsLabel('Look'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpMotionFrames(10);
    },
  );
}
