import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets("a style's color resolves in the states and in the traits", (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      GlassTestApp(
        traits: const GlassTraitsOverrideData(brightness: Brightness.dark),
        home: Builder(
          builder: (inner) {
            context = inner;
            return const SizedBox();
          },
        ),
      ),
    );
    const fill = WidgetStateMapper<Color?>({
      WidgetState.pressed: GlassDynamicColor.withBrightness(
        color: Color(0xFF010101),
        darkColor: Color(0xFF020202),
      ),
    });
    expect(
      GlassDynamicColor.resolveStates(fill, {
        WidgetState.pressed,
      }, context)!.toARGB32(),
      0xFF020202,
    );
    expect(GlassDynamicColor.resolveStates(fill, {}, context), isNull);
    expect(GlassDynamicColor.resolveStates(null, {}, context), isNull);
  });
}
