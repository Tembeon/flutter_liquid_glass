import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/kinesis/widgets.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar.dart'
    show glassBarLayerHandles;
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _app(List<String> labels) => MediaQuery(
  data: MediaQueryData(
    size: GlassTestWindows.iPhone.size,
    devicePixelRatio: GlassTestWindows.iPhone.devicePixelRatio,
    padding: GlassTestWindows.iPhone.padding,
  ),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: GlassTestScope(
      child: GlassPageScaffold(
        toolbar: GlassToolbar(
          items: [
            for (final label in labels)
              GlassBarItem(
                key: ValueKey(label),
                label: Text(label),
                onPressed: () {},
              ),
          ],
        ),
        child: const SizedBox.expand(),
      ),
    ),
  ),
);

int _handles(WidgetTester tester) => tester.allRenderObjects
    .map(glassBarLayerHandles)
    .firstWhere((count) => count >= 0);

void main() {
  testWidgets('an item that left no longer holds a layer handle', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(_app(['A', 'B', 'C']));
    await tester.pump(const Duration(seconds: 1));
    expect(_handles(tester), 3);
    for (var round = 0; round < 4; round++) {
      await tester.pumpWidget(_app(['A', 'N$round']));
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      expect(_handles(tester), 2);
    }
  });

  // On a Pixel 6a a blurred item's own layer cost four passes, so a toolbar
  // whose items all changed drew at half the frame rate.
  testWidgets('items that come or go together fade and blur on one layer', (
    tester,
  ) async {
    GlassTestWindows.iPhone.apply(tester);
    await tester.pumpWidget(_app(['A', 'B', 'C']));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(_app(['A', 'D', 'E', 'F']));
    for (var frame = 0; frame < 8; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final blurred = [
      for (final layer in tester.layers.whereType<MotionTransitionLayer>())
        if (layer.blur > 0) layer,
    ];
    int items(ContainerLayer layer) {
      var count = 0;
      for (
        var child = layer.firstChild;
        child != null;
        child = child.nextSibling
      ) {
        count++;
      }
      return count;
    }

    expect([for (final layer in blurred) items(layer)]..sort(), [2, 3]);
  });
}
