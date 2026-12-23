import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/painting/glass_appearance.dart';
import 'package:liquid_glass_renderer/src/painting/glass_color_model.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_shadow.dart';
import 'package:liquid_glass_renderer/src/rendering/liquid_glass.dart';
import 'package:liquid_glass_renderer/src/rendering/liquid_glass_render_object.dart';
import 'package:liquid_glass_renderer/src/rendering/render_liquid_glass_geometry.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

void main() {
  const shape = LiquidRoundedSuperellipse(radius: 20);
  final frame = ValueNotifier(
    const LiquidGlassShapeFrame(
      shape: shape,
      rect: Rect.fromLTWH(0, 0, 100, 60),
    ),
  );
  tearDownAll(frame.dispose);

  RawGlass fixed(Widget child) => RawGlass(shape: shape, child: child);
  RawGlass live(Widget child) => RawGlass.live(frame: frame, child: child);

  for (final fake in [false, true]) {
    testWidgets(
      'a shape that turns live and back keeps its child and render object '
      '(fake: $fake)',
      (tester) async {
        Future<void> pump(RawGlass Function(Widget child) build) =>
            tester.pumpWidget(
              Directionality(
                textDirection: TextDirection.ltr,
                child: Center(
                  child: RawGlassLayer(
                    fake: fake,
                    child: LiquidGlassBlendGroup(
                      child: SizedBox(
                        width: 100,
                        height: 60,
                        child: build(const _Counter()),
                      ),
                    ),
                  ),
                ),
              ),
            );

        RenderLiquidGlass raw() => tester.allRenderObjects
            .whereType<RenderLiquidGlass>()
            .toSet()
            .single;

        await pump(fixed);
        final child = tester.state(find.byType(_Counter));
        final glass = raw();

        for (final (name, build) in [('live', live), ('fixed', fixed)]) {
          await pump(build);
          expect(
            tester.state(find.byType(_Counter)),
            same(child),
            reason: 'child state after $name',
          );
          expect(raw(), same(glass), reason: 'render object after $name');
        }
      },
    );
  }

  for (final fake in [false, true]) {
    for (final grouped in [false, true]) {
      testWidgets(
        'glass that turns ${fake ? 'fake' : 'real'} with another look and '
        'shadow wears them (grouped: $grouped)',
        (tester) async {
          final glass = fixed(const SizedBox(width: 100, height: 60));
          Future<void> pump({
            required bool fake,
            required Color tint,
            required ShapeShadow shadow,
          }) => tester.pumpWidget(
            Directionality(
              textDirection: TextDirection.ltr,
              child: Center(
                child: RawGlassLayer(
                  fake: fake,
                  defaultAppearance: GlassAppearance(
                    colorModel: const GlassColorModel.direct(
                      brightness: Brightness.light,
                    ),
                    tint: tint,
                  ),
                  shadows: [shadow],
                  child: grouped ? LiquidGlassBlendGroup(child: glass) : glass,
                ),
              ),
            ),
          );
          ShapeGeometry drawn() => tester.allRenderObjects
              .whereType<LiquidGlassRenderObject>()
              .toSet()
              .single
              .frameShapes
              .geometries
              .single
              .cache
              .shapes
              .single;

          const red = Color(0x40FF0000);
          const blue = Color(0x400000FF);
          const near = ShapeShadow(blurRadius: 4);
          const far = ShapeShadow(blurRadius: 8);
          await pump(fake: !fake, tint: red, shadow: near);
          expect(drawn().appearance.tint, red);
          await pump(fake: fake, tint: blue, shadow: far);
          expect(drawn().appearance.tint, blue);
          expect(drawn().shadows.single.blurRadius, 8);
        },
      );
    }
  }
}

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
