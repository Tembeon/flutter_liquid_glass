import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/raw_layer_frame.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

import 'shared.dart';

void main() {
  testWidgets('live glass taken out of the tree hears no frame before it '
      'goes', (tester) async {
    final frame = ValueNotifier(
      const LiquidGlassShapeFrame(shape: LiquidOval()),
    );
    addTearDown(frame.dispose);
    Widget scene({required bool glass, VoidCallback? onLayout}) =>
        Directionality(
          textDirection: TextDirection.ltr,
          child: RawGlassLayer(
            settings: settingsWithoutLighting,
            child: Stack(
              children: [
                if (glass)
                  RawGlass.live(
                    frame: frame,
                    child: const SizedBox(width: 100, height: 60),
                  ),
                LayoutBuilder(
                  builder: (context, constraints) {
                    onLayout?.call();
                    return const SizedBox.shrink();
                  },
                ),
              ],
            ),
          ),
        );
    await tester.pumpWidget(scene(glass: true));
    await tester.pumpWidget(
      scene(
        glass: false,
        onLayout: () => frame.value = const LiquidGlassShapeFrame(
          shape: LiquidOval(),
          visibility: 0.5,
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a live layer taken out of the tree hears no frame before it '
      'goes', (tester) async {
    final frame = ValueNotifier(
      const RawLayerFrame(settings: settingsWithoutLighting),
    );
    addTearDown(frame.dispose);
    Widget scene({required bool glass, VoidCallback? onLayout}) =>
        Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(
            children: [
              if (glass)
                RawGlassLayer.live(frame: frame, child: const SizedBox()),
              LayoutBuilder(
                builder: (context, constraints) {
                  onLayout?.call();
                  return const SizedBox.shrink();
                },
              ),
            ],
          ),
        );
    await tester.pumpWidget(scene(glass: true));
    await tester.pumpWidget(
      scene(
        glass: false,
        onLayout: () => frame.value = const RawLayerFrame(
          settings: settingsWithoutLighting,
          blur: 1,
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
