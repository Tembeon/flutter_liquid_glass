import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';

const _glass = LiquidGlass(
  shape: LiquidOval(),
  child: SizedBox(width: 40, height: 40),
);

Widget _dark(Widget child) =>
    LiquidGlassTheme.merge(brightness: Brightness.dark, child: child);

Widget _light(Widget child) =>
    LiquidGlassTheme.merge(brightness: Brightness.light, child: child);

// What is printed of a theme as [child] is built, and built again.
Future<List<String>> _printed(WidgetTester tester, Widget child) async {
  final printed = <String>[];
  final print = debugPrint;
  debugPrint = (message, {wrapWidth}) => printed.add(message ?? '');
  // Back before the test ends: Flutter 3.47 checks debugPrint before it
  // runs the tear-downs.
  try {
    for (var i = 0; i < 2; i++) {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(child: KeyedSubtree(child: child)),
        ),
      );
    }
  } finally {
    debugPrint = print;
  }
  return [...printed.where((message) => message.contains('LiquidGlassTheme'))];
}

void main() {
  testWidgets('a theme between a layer and its glass is named once, with what '
      'it asks for in vain', (tester) async {
    final printed = await _printed(
      tester,
      _light(
        LiquidGlassLayer(
          child: LiquidGlassTheme.merge(
            brightness: Brightness.dark,
            sliderPosition: 0.5,
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [_glass, _glass],
            ),
          ),
        ),
      ),
    );
    expect(printed, hasLength(1));
    expect(
      printed.single,
      allOf(
        contains('brightness dark, not light, sliderPosition 0.5, not 0.0'),
        contains('Put the theme above the layer'),
        isNot(contains('fallback')),
      ),
    );
  });

  testWidgets('a theme that replaces the one above the layer is named', (
    tester,
  ) async {
    final printed = await _printed(
      tester,
      LiquidGlassTheme.merge(
        sliderPosition: 0.5,
        child: const LiquidGlassLayer(
          child: LiquidGlassTheme(data: LiquidGlassThemeData(), child: _glass),
        ),
      ),
    );
    expect(printed.single, contains('asks for sliderPosition 0.0, not 0.5.'));
  });

  testWidgets('glass drawn at the place of an outer layer is named by a theme '
      'below that layer', (tester) async {
    final printed = await _printed(
      tester,
      _light(
        LiquidGlassLayer(
          child: Builder(
            builder: (context) {
              final outer = LiquidGlassPlace.maybeOf(context)!;
              return _dark(LiquidGlassLayer(child: outer.wrap(_glass)));
            },
          ),
        ),
      ),
    );
    expect(printed.single, contains('brightness dark, not light'));
  });

  for (final MapEntry(key: name, value: child) in {
    'above the layer': _dark(const LiquidGlassLayer(child: _glass)),
    'that asks for what the layer draws': _light(
      LiquidGlassLayer(child: _light(_glass)),
    ),
    "that asks for the platform's appearance, as the layer has it":
        LiquidGlassLayer(child: _light(_glass)),
    'above a layer inside another': _light(
      LiquidGlassLayer(child: _dark(const LiquidGlassLayer(child: _glass))),
    ),
    'inside the glass': _light(
      LiquidGlassLayer(
        child: LiquidGlass(
          shape: const LiquidOval(),
          child: _dark(const SizedBox(width: 40, height: 40)),
        ),
      ),
    ),
  }.entries) {
    testWidgets('a theme $name is left unnamed', (tester) async {
      expect(await _printed(tester, child), isEmpty);
    });
  }
}
