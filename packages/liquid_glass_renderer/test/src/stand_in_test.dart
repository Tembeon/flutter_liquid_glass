// What stands in for full glass where it does not draw. Fake glass costs the
// most of all glass, so the renderer never takes it by itself: it draws flat
// glass, which reads nothing, and fake glass where an app asks for it.
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/rendering/opacity_pass_seed.dart';
import 'package:liquid_glass_renderer/src/widgets/consolidated_fake_glass_layer.dart';
import 'package:liquid_glass_renderer/src/widgets/flat_glass_layer.dart';

import 'shared.dart';

const _unavailable = LiquidGlassSupport.unavailable('For the test.');

Widget _scene({LiquidGlassThemeData theme = const LiquidGlassThemeData()}) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: LiquidGlassTheme(
        data: theme,
        child: const Stack(
          children: [
            Positioned.fill(
              child: ColoredBox(color: Color(0xFF3060C0)),
            ),
            Center(
              child: LiquidGlassLayer(
                child: LiquidGlass(
                  shape: LiquidRoundedSuperellipse(radius: 20),
                  child: SizedBox.square(dimension: 100),
                ),
              ),
            ),
          ],
        ),
      ),
    );

int _reads(WidgetTester tester) => tester.layers
    .whereType<BackdropFilterLayer>()
    .where((layer) => layer is! OpacitySeedLayer || layer.seeded)
    .length;

void main() {
  tearDown(() => debugOverrideLiquidGlassSupport(null));

  for (final (name, support, theme) in [
    ('while full glass loads', const LiquidGlassSupport.pending(), null),
    ('where full glass does not draw', _unavailable, null),
    (
      'where the app keeps full glass off',
      null,
      const LiquidGlassThemeData(fallback: LiquidGlassFallback.always),
    ),
    (
      'while the system asks for less work',
      null,
      const LiquidGlassThemeData(prefersReducedResourceUsage: true),
    ),
  ]) {
    testWidgets('$name glass reads no backdrop', (tester) async {
      debugOverrideLiquidGlassSupport(support);
      await tester.pumpWidget(
        _scene(theme: theme ?? const LiquidGlassThemeData()),
      );
      expect(_reads(tester), 0);
      expect(find.byType(FlatGlassLayer), findsOneWidget);
    }, skip: skipProperGlassTests);

    testWidgets('$name glass is fake where the app asks for it', (
      tester,
    ) async {
      debugOverrideLiquidGlassSupport(support);
      await tester.pumpWidget(
        _scene(
          theme: (theme ?? const LiquidGlassThemeData()).copyWith(
            standIn: LiquidGlassStandIn.fake,
          ),
        ),
      );
      expect(find.byType(ConsolidatedFakeGlassLayer), findsOneWidget);
      expect(find.byType(FlatGlassLayer), findsNothing);
    }, skip: skipProperGlassTests);
  }

  testWidgets('what stands in is asked of the nearest theme that says it', (
    tester,
  ) async {
    await tester.pumpWidget(
      LiquidGlassTheme.merge(
        fallback: LiquidGlassFallback.always,
        standIn: LiquidGlassStandIn.fake,
        child: LiquidGlassTheme.merge(
          sliderPosition: 0.7,
          child: const LiquidGlassLayer(
            child: LiquidGlass(
              shape: LiquidOval(),
              child: SizedBox.square(dimension: 50),
            ),
          ),
        ),
      ),
    );
    expect(find.byType(ConsolidatedFakeGlassLayer), findsOneWidget);
    expect(
      LiquidGlassTheme.of(
        tester.element(find.byType(LiquidGlassLayer)),
      ).standIn,
      LiquidGlassStandIn.fake,
    );
  });

  testWidgets('content keeps its state as full glass and what stands in for it '
      'change over', (tester) async {
    final marks = <Object>[];
    Widget page(LiquidGlassThemeData theme) => Directionality(
      textDirection: TextDirection.ltr,
      child: LiquidGlassTheme(
        data: theme,
        child: LiquidGlassLayer(
          child: LiquidGlass(
            shape: const LiquidOval(),
            child: _Marked(marks),
          ),
        ),
      ),
    );
    for (final theme in const [
      LiquidGlassThemeData(),
      LiquidGlassThemeData(prefersReducedResourceUsage: true),
      LiquidGlassThemeData(
        prefersReducedResourceUsage: true,
        standIn: LiquidGlassStandIn.fake,
      ),
      LiquidGlassThemeData(),
    ]) {
      await tester.pumpWidget(page(theme));
    }
    expect(marks, hasLength(1));
  }, skip: skipProperGlassTests);
}

class _Marked extends StatefulWidget {
  const _Marked(this.marks);

  final List<Object> marks;

  @override
  State<_Marked> createState() => _MarkedState();
}

class _MarkedState extends State<_Marked> {
  @override
  void initState() {
    super.initState();
    widget.marks.add(this);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.square(dimension: 50);
}
