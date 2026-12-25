import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/motion.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/capturing_view.dart';

void main() {
  testWidgets(
    'a tab whose glyph and badge answer a count plays one haptic, and '
    'its badge is read as it moves',
    (tester) async {
      final semantics = tester.ensureSemantics();
      for (final selected in [0, 1]) {
        final haptics = MotionHapticRecorder();
        final count = ValueNotifier(1);
        addTearDown(count.dispose);
        await tester.pumpWidget(
          MotionHapticScope(
            key: ValueKey(selected),
            player: haptics,
            child: GlassTestApp(
              home: ValueListenableBuilder(
                valueListenable: count,
                builder: (context, count, _) => GlassTabBar(
                  selectedIndex: selected,
                  onDestinationSelected: (_) {},
                  destinations: [
                    const GlassTabDestination(
                      icon: SizedBox.square(dimension: 24),
                      label: Text('Shop'),
                    ),
                    GlassTabDestination(
                      icon: MotionReaction(
                        trigger: count,
                        effect: const BounceSymbolEffect(),
                        haptic: MotionHaptic.lightImpact,
                        child: const SizedBox.square(dimension: 24),
                      ),
                      label: const Text('Bag'),
                      badge: MotionReaction(
                        trigger: count,
                        effect: const BounceSymbolEffect(),
                        child: GlassBadge.count(count),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.settleMotion();
        haptics.clear();
        count.value++;
        await tester.settleMotion();
        expect(haptics.played, [MotionHaptic.lightImpact]);
        expect(
          find.semantics.byLabel('Bag').evaluate().single.value,
          '2',
          reason: 'tab $selected selected',
        );
      }
      semantics.dispose();
    },
  );

  testWidgets('a badge past the end of its tab in a wide bar shows whole, on '
      'the selected tab as on another', (tester) async {
    GlassTestWindows.iPhoneLandscape.apply(tester);
    const boundary = Key('boundary');
    for (final direction in TextDirection.values) {
      for (final selected in [0, 1, 2]) {
        await tester.pumpWidget(
          GlassTestApp(
            textDirection: direction,
            home: RepaintBoundary(
              key: boundary,
              child: GlassFloatingTabBar(
                tabBar: GlassTabBar(
                  selectedIndex: selected,
                  onDestinationSelected: (_) {},
                  destinations: const [
                    GlassTabDestination(
                      icon: SizedBox.square(dimension: 24),
                      label: Text('A'),
                    ),
                    GlassTabDestination(
                      icon: SizedBox.square(dimension: 24),
                      label: Text('B'),
                      badge: ColoredBox(
                        color: Color(0xFFFF0000),
                        child: SizedBox(width: 30, height: 18),
                      ),
                    ),
                    GlassTabDestination(
                      icon: SizedBox.square(dimension: 24),
                      label: Text('C'),
                    ),
                  ],
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        );
        await tester.settleMotion();

        final pixels = await boundaryPixels(tester, find.byKey(boundary));
        var red = 0;
        // The selected tab's fill tints what of a neighbor's badge it covers.
        for (var i = 0; i < pixels.bytes.length; i += 4) {
          if (pixels.bytes[i] > 200 && pixels.bytes[i + 1] < 40) red++;
        }
        expect(
          red,
          greaterThan(29 * 17),
          reason: 'tab $selected selected, $direction',
        );
      }
    }
  });
}
