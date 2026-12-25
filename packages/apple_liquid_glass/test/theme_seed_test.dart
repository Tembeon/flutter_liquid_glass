import 'dart:math' as math;

import 'package:apple_liquid_glass/apple_liquid_glass.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

double _contrast(Color a, Color b) {
  final (la, lb) = (a.computeLuminance(), b.computeLuminance());
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

const _seeds = [
  Color(0xFF0E5C4F),
  Color(0xFFFFC933),
  Color(0xFFE8421F),
  Color(0xFF5B4BB7),
  Color(0xFF0000FF),
  Color(0xFF00FF00),
  Color(0xFFFFFFFF),
  Color(0xFF000000),
  Color(0xFF808080),
];

void main() {
  test('a system color is a seed, by the color it is in light', () {
    expect(
      GlassThemeData.fromSeed(
        seedColor: GlassColors.systemGreen,
        neutralColor: GlassColors.systemBrown,
      ),
      GlassThemeData.fromSeed(
        seedColor: GlassColors.systemGreen.color,
        neutralColor: GlassColors.systemBrown.color,
      ),
    );
  });

  for (final seed in _seeds) {
    for (final dark in [false, true]) {
      for (final highContrast in [false, true]) {
        test('$seed reads, dark: $dark, Increase Contrast: $highContrast', () {
          final theme = GlassThemeData.fromSeed(seedColor: seed);
          final traits = GlassTraits(
            brightness: dark ? Brightness.dark : Brightness.light,
            highContrast: highContrast,
          );
          Color at(Color? color) =>
              GlassDynamicColor.resolveWith(color!, traits);
          final scheme = theme.colorScheme!;
          final accent = at(theme.primaryColor);
          final grounds = [
            at(scheme.background),
            at(GlassColors.secondarySystemGroupedBackground),
            GlassDynamicColor.resolveWith(
              GlassColors.secondarySystemGroupedBackground,
              GlassTraits(
                brightness: traits.brightness,
                highContrast: highContrast,
                interfaceLevel: GlassInterfaceLevel.elevated,
              ),
            ),
          ];
          final least = highContrast ? 7 : 4.5;
          for (final ground in grounds) {
            final tinted = Color.alphaBlend(
              accent.withValues(alpha: dark ? 0.25 : 0.18),
              ground,
            );
            expect(_contrast(accent, ground), greaterThanOrEqualTo(least));
            expect(_contrast(accent, tinted), greaterThanOrEqualTo(3));
            expect(
              _contrast(at(scheme.secondaryLabel), ground),
              greaterThanOrEqualTo(least),
            );
            expect(
              _contrast(at(scheme.label), ground),
              greaterThanOrEqualTo(12),
            );
            expect(
              _contrast(at(scheme.tertiaryLabel), ground),
              greaterThanOrEqualTo(highContrast ? 4.5 : 3),
            );
          }
          final onAccent = _contrast(at(theme.primaryContrastingColor), accent);
          final white = _contrast(const Color(0xFFFFFFFF), accent);
          if (highContrast) {
            expect(onAccent, greaterThanOrEqualTo(4.5));
          } else {
            expect(onAccent, greaterThanOrEqualTo(3));
            if (white >= 3) {
              expect(onAccent, white, reason: 'white wherever it reads');
            }
          }
        });
      }
    }
  }

  test("a dark red's button keeps its white label in the dark, and changes it "
      'under Increase Contrast', () {
    final theme = GlassThemeData.fromSeed(seedColor: const Color(0xFF8B1E2D));
    Color label(GlassTraits traits) => GlassDynamicColor.resolveWith(
      theme.primaryContrastingColor!,
      traits,
    );
    expect(label(const GlassTraits()), isSameColorAs(const Color(0xFFFFFFFF)));
    expect(
      label(const GlassTraits(brightness: Brightness.dark)),
      isSameColorAs(const Color(0xFFFFFFFF)),
    );
    expect(
      label(
        const GlassTraits(brightness: Brightness.dark, highContrast: true),
      ),
      isSameColorAs(const Color(0xFF000000)),
    );
  });

  test('with a page of its own the colors read on that page', () {
    for (final page in const [
      Color(0xFFFFE28A),
      Color(0xFF24124F),
      Color(0xFFF1F3F0),
    ]) {
      final theme = GlassThemeData.fromSeed(
        seedColor: const Color(0xFFFFB020),
        colorScheme: GlassColorScheme(background: page),
      );
      for (final traits in const [
        GlassTraits(),
        GlassTraits(brightness: Brightness.dark),
      ]) {
        for (final color in [
          theme.primaryColor,
          theme.colorScheme!.label,
          theme.colorScheme!.secondaryLabel,
        ]) {
          expect(
            _contrast(GlassDynamicColor.resolveWith(color!, traits), page),
            greaterThanOrEqualTo(4.5),
            reason: '$page, $traits',
          );
        }
      }
    }
  });

  test('a page dark in light too leaves the accent its hue, which no color '
      'has that reads on a light card as well', () {
    const amber = Color(0xFFFFB020);
    final theme = GlassThemeData.fromSeed(
      seedColor: amber,
      colorScheme: const GlassColorScheme(background: Color(0xFF24124F)),
    );
    expect(
      GlassDynamicColor.resolveWith(
        theme.primaryColor!,
        const GlassTraits(),
      ).toARGB32(),
      amber.toARGB32(),
    );
  });

  test('a color that reads stays as it is until the contrast is increased', () {
    const teal = Color(0xFF0E7A6A);
    final theme = GlassThemeData.fromSeed(seedColor: teal);
    final accent = theme.primaryColor! as GlassDynamicColor;
    final page = GlassDynamicColor.resolveWith(
      theme.colorScheme!.background!,
      const GlassTraits(),
    );
    expect(_contrast(teal, page), inInclusiveRange(4.5, 7));
    expect(accent.color.toARGB32(), teal.toARGB32());
    expect(_contrast(accent.highContrastColor, page), greaterThanOrEqualTo(7));
  });

  test('labels are near black on a light page and near white on a dark one, '
      'each fainter than the one before', () {
    final scheme = GlassThemeData.fromSeed(
      seedColor: const Color(0xFF0E5C4F),
    ).colorScheme!;
    final ink = [
      for (final color in [
        scheme.label,
        scheme.secondaryLabel,
        scheme.tertiaryLabel,
        scheme.quaternaryLabel,
      ])
        color! as GlassDynamicColor,
    ];
    final light = [for (final color in ink) color.color.computeLuminance()];
    final dark = [for (final color in ink) color.darkColor.computeLuminance()];
    expect(light.first, lessThan(0.03));
    expect(dark.first, greaterThan(0.8));
    for (var i = 1; i < ink.length; i++) {
      expect(light[i], greaterThan(light[i - 1]));
      expect(dark[i], lessThan(dark[i - 1]));
    }
  });

  test('a color that reads stays as it is, and another keeps its hue', () {
    const green = Color(0xFF0E5C4F);
    final brand = GlassThemeData.fromSeed(seedColor: green);
    expect(
      (brand.primaryColor! as GlassDynamicColor).color.toARGB32(),
      green.toARGB32(),
    );
    const yellow = Color(0xFFFFC933);
    final sun = GlassThemeData.fromSeed(seedColor: yellow);
    final accent = sun.primaryColor! as GlassDynamicColor;
    expect(accent.darkColor.toARGB32(), yellow.toARGB32());
    expect(
      HSLColor.fromColor(accent.color).hue,
      closeTo(HSLColor.fromColor(yellow).hue, 8),
    );
  });

  test(
    'a second color tints the page, a gray none, and a color given wins',
    () {
      Color page(Color neutral) =>
          (GlassThemeData.fromSeed(
                    seedColor: const Color(0xFF0E5C4F),
                    neutralColor: neutral,
                  ).colorScheme!.background!
                  as GlassDynamicColor)
              .color;
      final warm = page(const Color(0xFFB08D57));
      expect(warm.r, greaterThan(warm.b));
      final gray = page(const Color(0xFF808080));
      expect(gray.r, closeTo(gray.b, 0.005));

      const own = GlassColorScheme(label: Color(0xFF123456));
      final theme = GlassThemeData.fromSeed(
        seedColor: const Color(0xFF0E5C4F),
        colorScheme: own,
        fontFamily: 'Brand',
      );
      expect(theme.colorScheme!.label, own.label);
      expect(theme.colorScheme!.background, isNotNull);
      expect(theme.fontFamily, 'Brand');
      expect(
        GlassThemeData.fromSeed(seedColor: const Color(0xFF0E5C4F)),
        GlassThemeData.fromSeed(seedColor: const Color(0xFF0E5C4F)),
      );
    },
  );
}
