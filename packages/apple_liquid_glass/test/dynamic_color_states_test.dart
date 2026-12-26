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

  for (final (name, read) in [
    (
      'a dynamic color',
      (BuildContext context) =>
          GlassDynamicColor.resolve(GlassColors.label, context),
    ),
    (
      "a theme's color",
      (BuildContext context) => GlassTheme.colorsOf(context).label,
    ),
    (
      'the content on a fill',
      (BuildContext context) =>
          GlassTheme.contentColorOf(context)(GlassColors.systemBackground),
    ),
  ]) {
    testWidgets('$name follows the appearance of its place, and no other '
        'setting', (tester) async {
      final shown = <int>[];
      final reader = Builder(
        builder: (context) {
          shown.add(read(context).toARGB32());
          return const SizedBox();
        },
      );
      final media = MediaQueryData.fromView(tester.view);
      Future<int> buildsIn(MediaQueryData data) async {
        shown.clear();
        await tester.pumpWidget(MediaQuery(data: data, child: reader));
        return shown.length;
      }

      expect(await buildsIn(media), 1);
      final light = shown.single;
      expect(
        await buildsIn(
          media.copyWith(
            disableAnimations: true,
            boldText: true,
            onOffSwitchLabels: true,
            devicePixelRatio: 2,
          ),
        ),
        0,
      );
      expect(
        await buildsIn(media.copyWith(platformBrightness: Brightness.dark)),
        1,
      );
      expect(shown.single, isNot(light));
      expect(await buildsIn(media.copyWith(highContrast: true)), 1);
    });
  }
}
