import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/rendering/liquid_glass_layer.dart';

void main() {
  testWidgets('glass in the child of glass on a lens layer is that lens', (
    tester,
  ) async {
    await tester.runAsync(precacheLiquidGlass);
    for (final lift in [0.0, 1.0]) {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: LiquidGlassLayer(
            settings: LiquidGlassSettings.ios27Lens(lift: lift),
            child: const Center(
              child: LiquidGlass(
                shape: LiquidOval(),
                child: LiquidGlass(
                  shape: LiquidOval(),
                  child: SizedBox.square(dimension: 200),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final layers = tester.allRenderObjects
          .whereType<RenderLiquidGlassLayer>()
          .toSet();
      expect(layers, hasLength(2));
      expect(
        {for (final layer in layers) layer.settings},
        hasLength(1),
        reason: 'lift $lift',
      );
    }
  });
}
