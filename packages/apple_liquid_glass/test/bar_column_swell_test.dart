import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/bar_items.dart';
import 'support/duo_column.dart';

Widget _page(String item, {required String tool}) => GlassPageScaffold(
  navigationBar: GlassNavigationBar(
    title: const Text('Page'),
    trailing: [barIcon(item)],
  ),
  toolbar: GlassToolbar(items: [barIcon(tool)]),
  child: const SizedBox.expand(),
);

// The group's glass with its swell, the nearest one to [group].
Rect _glassAt(WidgetTester tester, Rect group) =>
    [
      for (final container in tester.probeGlassContainers())
        for (final body in container.bodies)
          if (body.isShown) body.scaledRect,
    ].reduce((a, b) {
      double away(Rect rect) => (rect.center - group.center).distance;
      return away(a) <= away(b) ? a : b;
    });

void main() {
  testWidgets('a push and a pop swell the groups whose items change and settle '
      'them within a second, as far as on iOS', (tester) async {
    duoCover.window.apply(tester);
    await tester.pumpWidget(duoApp(_page('add', tool: 'trash'), duoCover));
    await tester.settleMotion();
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    for (final turn in <VoidCallback>[
      () => navigator
          .push(
            GlassPageRoute<void>(
              builder: (_) => _page('share', tool: 'reply'),
            ),
          )
          .ignore(),
      navigator.pop,
    ]) {
      turn();
      for (final top in [174.0, 606.0]) {
        final group = Rect.fromLTWH(394, top, 48, 48);
        expect(_glassAt(tester, group), group);
      }
      final sizes = <double, List<Size>>{174: [], 606: []};
      for (var i = 0; i < 62; i++) {
        await tester.pump(glassPumpStep);
        for (final MapEntry(key: top, value: seen) in sizes.entries) {
          final group = Rect.fromLTWH(394, top, 48, 48);
          seen.add(_glassAt(tester, group).size / 48);
        }
      }
      for (final seen in sizes.values) {
        final widths = seen.map((size) => size.width);
        final heights = seen.map((size) => size.height);
        // Read off iOS 27.2: up to 1.22 x 1.19, then down to 0.965 x 0.977.
        expect(widths.reduce(math.max), moreOrLessEquals(1.22, epsilon: 0.02));
        expect(heights.reduce(math.max), moreOrLessEquals(1.2, epsilon: 0.015));
        expect(
          widths.reduce(math.min),
          moreOrLessEquals(0.965, epsilon: 0.005),
        );
        expect(
          heights.reduce(math.min),
          moreOrLessEquals(0.977, epsilon: 0.005),
        );
        expect(seen.last.width, moreOrLessEquals(1, epsilon: 0.001));
        expect(seen.last.height, moreOrLessEquals(1, epsilon: 0.001));
      }
      await tester.settleMotion();
    }
  });
}
