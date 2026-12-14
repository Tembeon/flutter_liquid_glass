import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar.dart'
    show glassBarLayerHandles;
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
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
}
