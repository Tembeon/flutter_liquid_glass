import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:apple_liquid_glass_test/apple_liquid_glass_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

enum _Look() {
  danger,
  quiet,
}

const _red = GlassDynamicColor.withBrightnessAndContrast(
  color: Color(0xFF9C3B1B),
  darkColor: Color(0xFFFFD0C0),
  highContrastColor: Color(0xFF6B2109),
  darkHighContrastColor: Color(0xFFFFE9E1),
);

// What reads on it: the filled button's label is white on every fill until a
// style says otherwise.
const _onRed = GlassDynamicColor.withBrightness(
  color: Color(0xFFFFFFFF),
  darkColor: Color(0xFF2B0A00),
);

GlassThemeData _theme({Color danger = _red}) => GlassThemeData(
  styles: [
    GlassButton.styleFrom(textStyle: const TextStyle(letterSpacing: 2)),
  ],
  variants: {
    _Look.danger: [
      GlassButton.styleFrom(backgroundColor: danger, foregroundColor: _onRed),
      GlassListSection.styleFrom(foregroundColor: danger),
    ],
    _Look.quiet: [GlassListSection.styleFrom(minRowHeight: 30)],
  },
);

TextStyle _drawn(WidgetTester tester, String text) => tester
    .widgetList<RichText>(find.byType(RichText))
    .firstWhere((rich) => rich.text.toPlainText() == text)
    .text
    .style!;

void main() {
  for (final (dark, highContrast, fill, onFill) in [
    (false, false, _red.color, _onRed.color),
    (true, false, _red.darkColor, _onRed.darkColor),
    (false, true, _red.highContrastColor, _onRed.color),
    (true, true, _red.darkHighContrastColor, _onRed.darkColor),
  ]) {
    testWidgets('a button and a row wear one look by its name, over the '
        "theme's style, dark: $dark, Increase Contrast: $highContrast", (
      tester,
    ) async {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            highContrast: highContrast,
            textScaler: const TextScaler.linear(2),
          ),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: GlassScope(
              theme: _theme(),
              traits: GlassTraitsOverrideData(
                brightness: dark ? Brightness.dark : Brightness.light,
              ),
              child: Builder(
                builder: (context) => Column(
                  children: [
                    GlassButton.filled(
                      onPressed: () {},
                      style: GlassTheme.variantOf(context, _Look.danger),
                      child: const Text('Delete'),
                    ),
                    GlassListSection(
                      children: [
                        GlassListRow(
                          title: const Text('Leave'),
                          style: GlassTheme.variantOf(context, _Look.danger),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      final label = _drawn(tester, 'Delete');
      expect(label.letterSpacing, 2);
      expect(_drawn(tester, 'Leave').color, isSameColorAs(fill));
      expect(label.color, isSameColorAs(onFill));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a name the theme does not have draws the plain look', (
    tester,
  ) async {
    late GlassButtonStyle? style;
    late GlassButtonStyle? other;
    await tester.pumpWidget(
      GlassTheme(
        data: _theme(),
        child: Builder(
          builder: (context) {
            style = GlassTheme.variantOf(context, 'unknown');
            other = GlassTheme.variantOf(context, _Look.quiet);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(style, isNull);
    expect(other, isNull);
  });

  testWidgets('a nested theme adds to a look, and only the readers of the '
      'style that changed rebuild', (tester) async {
    var buttons = 0;
    var rows = 0;
    GlassButtonStyle? button;
    final buttonReader = Builder(
      builder: (context) {
        buttons++;
        button = GlassTheme.variantOf(context, _Look.danger);
        return const SizedBox();
      },
    );
    final rowReader = Builder(
      builder: (context) {
        rows++;
        GlassTheme.variantOf<GlassListStyle>(context, _Look.quiet);
        return const SizedBox();
      },
    );
    final child = Column(children: [buttonReader, rowReader]);
    Widget app(double iconSize) => GlassTheme(
      data: _theme(),
      child: GlassTheme(
        data: GlassThemeData(
          variants: {
            _Look.danger: [GlassButton.styleFrom(iconSize: iconSize)],
          },
        ),
        child: child,
      ),
    );
    await tester.pumpWidget(app(10));
    expect(button!.backgroundColor!.resolve({}), _red);
    expect(button!.iconSize!.resolve({}), 10);
    await tester.pumpWidget(app(10));
    expect((buttons, rows), (1, 1));
    await tester.pumpWidget(app(12));
    expect((buttons, rows), (2, 1));
    expect(button!.iconSize!.resolve({}), 12);
  });

  testWidgets('a look moves with the theme on its spring', (tester) async {
    final seen = <double>[];
    Widget app(Color danger) => GlassTestScope(
      child: GlassScope(
        theme: _theme(danger: danger),
        child: Builder(
          builder: (context) {
            final style = GlassTheme.variantOf<GlassButtonStyle>(
              context,
              _Look.danger,
            )!;
            seen.add(style.backgroundColor!.resolve({})!.r);
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pumpWidget(app(const Color(0xFF000000)));
    await tester.pumpWidget(app(const Color(0xFFFF0000)));
    await tester.settleMotion();
    expect(seen.first, 0);
    expect(seen.last, 1);
    expect(seen.where((r) => r > 0.1 && r < 0.9), isNotEmpty);
  });

  test('looks compare, merge and lerp by their name and type', () {
    expect(_theme(), _theme());
    expect(_theme().hashCode, _theme().hashCode);
    expect(_theme(), isNot(_theme(danger: const Color(0xFF000000))));
    expect(_theme(), isNot(_theme().copyWith(variants: const {})));
    final fewer = GlassThemeData(
      styles: _theme().styles,
      variants: {_Look.quiet: _theme().variants[_Look.quiet]!},
    );
    expect(fewer, isNot(_theme()));
    expect(_theme(), isNot(fewer));
    expect(const GlassThemeData().merge(_theme()), _theme());
    expect(_theme().merge(const GlassThemeData()), _theme());
    final half = GlassThemeData.lerp(const GlassThemeData(), _theme(), 0.6);
    expect(half.variant<GlassListStyle>(_Look.quiet)!.minRowHeight, 30);
    final before = GlassThemeData.lerp(const GlassThemeData(), _theme(), 0.4);
    expect(before.variant<GlassListStyle>(_Look.quiet), isNull);
  });
}
