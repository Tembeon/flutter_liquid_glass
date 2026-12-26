// A bar's item that changes in the first frames of another change: the page
// that comes back changes it while the bar has hardly begun to show it.
import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

GlassBarItem _icon(String name) => GlassBarItem(
  key: ValueKey(name),
  icon: const SizedBox.square(
    dimension: 20,
    child: ColoredBox(color: Color(0xFF112233)),
  ),
  semanticLabel: name,
  onPressed: () {},
);

void main() {
  for (final (reduced, how) in [(false, ''), (true, ' under Reduce Motion')]) {
    testWidgets(
      'an item that another takes the place of as its page has just '
      'begun to come back never flashes$how',
      (tester) async {
        GlassTestWindows.iPhone.apply(tester);
        if (reduced) {
          tester.platformDispatcher.accessibilityFeaturesTestValue =
              const FakeAccessibilityFeatures(
                disableAnimations: true,
                reduceMotion: true,
              );
          addTearDown(
            tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
          );
        }
        final navigator = GlobalKey<NavigatorState>();
        final editing = ValueNotifier(true);
        addTearDown(editing.dispose);
        await tester.pumpWidget(
          GlassTestApp(
            navigatorKey: navigator,
            home: ValueListenableBuilder(
              valueListenable: editing,
              builder: (context, on, _) => GlassPageScaffold(
                navigationBar: GlassNavigationBar(
                  title: const Text('Letters'),
                  trailing: [
                    if (on)
                      GlassBarItem.prominent(
                        key: const ValueKey('Done'),
                        label: const Text('Done'),
                        onPressed: () {},
                      )
                    else
                      _icon('Add'),
                    _icon('More'),
                  ],
                ),
                child: const SizedBox(),
              ),
            ),
          ),
        );

        for (var after = 1; after < 9; after++) {
          editing.value = true;
          navigator.currentState!.push(
            GlassPageRoute<void>(
              builder: (_) => GlassPageScaffold(
                navigationBar: GlassNavigationBar(
                  title: const Text('Letter'),
                  trailing: [
                    GlassBarItem(label: const Text('Send'), onPressed: () {}),
                  ],
                ),
                child: const SizedBox(),
              ),
            ),
          );
          await tester.settleMotion();

          navigator.currentState!.pop();
          final probe = GlassContinuityProbe(tester);
          var last = 0.0;
          for (var frame = 0; frame < 60; frame++) {
            await tester.pump(glassPumpStep);
            if (frame == after) editing.value = false;
            probe.sample();
            final shown =
                [
                  for (final line in probe.drawn)
                    if (line.startsWith('"Done"'))
                      double.parse(
                        RegExp(r'opacity ([\d.]+)').firstMatch(line)!.group(1)!,
                      ),
                ].fold<double>(
                  0,
                  (most, opacity) => most > opacity ? most : opacity,
                );
            expect(
              (shown - last).abs(),
              lessThan(0.25),
              reason: 'changed after $after, frame $frame: $last to $shown',
            );
            last = shown;
          }
          expect(last, lessThan(0.05), reason: 'changed after $after');
          await tester.settleMotion();
        }
      },
    );
  }
}
