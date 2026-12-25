import 'dart:math' as math;
import 'dart:ui' show Brightness, ColorSpace;

import 'package:apple_liquid_glass/src/foundation/colors.dart';
import 'package:apple_liquid_glass/src/foundation/traits.dart';
import 'package:flutter/painting.dart';
import 'package:meta/meta.dart';

// The cards of a grouped list; in the dark they are lightest in a sheet.
const _card = GlassColors.secondarySystemGroupedBackground;

// How much accent a tinted button lays under its label.
const _tint = 0.18;
const _darkTint = 0.25;

/// The colors `GlassThemeData.fromSeed` derives from [seed], the page and the
/// text in a trace of [neutral]'s hue, for the app's own page where it has a
/// [background].
///
/// Each reads on every ground of its appearance: the page, a white or dark
/// gray card and, for the accent, its own tinted fill.
@internal
({
  GlassDynamicColor primary,
  GlassDynamicColor onPrimary,
  GlassDynamicColor label,
  GlassDynamicColor secondaryLabel,
  GlassDynamicColor tertiaryLabel,
  GlassDynamicColor quaternaryLabel,
  Color background,
})
seedColors(Color seed, {required Color neutral, Color? background}) {
  final accent = _Lch.of(_lightOf(seed));
  final ink = _Lch.of(_lightOf(neutral));
  _Lch trace(double lightness, double chroma) =>
      _Lch(lightness, math.min(ink.chroma, chroma), ink.hue);
  final page =
      background ??
      GlassDynamicColor.withBrightness(
        color: trace(0.98, 0.012).color,
        darkColor: trace(0.17, 0.014).color,
      );

  // One of [light] and [dark], by the page it stands on, as far from the
  // page as [contrast] asks for. An app's page may be dark in light too, and
  // then the light card is no ground of its text.
  Color on(
    GlassTraits traits,
    Color card,
    _Lch light,
    _Lch dark,
    double contrast, {
    required bool tints,
  }) {
    final ground = GlassDynamicColor.resolveWith(page, traits);
    const black = Color(0xFF000000);
    final darker = _readableOn(ground) == black;
    return (darker ? light : dark).reading(
      [ground, if ((_readableOn(card) == black) == darker) card],
      contrast,
      darker: darker,
      fill: !tints
          ? 0
          : darker
          ? _tint
          : _darkTint,
    );
  }

  GlassDynamicColor reads(
    _Lch light,
    _Lch dark, {
    required double contrast,
    required double highContrast,
    bool tints = false,
  }) {
    Color at(GlassTraits traits, Color card) => on(
      traits,
      card,
      light,
      dark,
      traits.highContrast ? highContrast : contrast,
      tints: tints,
    );
    return GlassDynamicColor.withBrightnessAndContrast(
      color: at(const GlassTraits(), _card.color),
      darkColor: at(
        const GlassTraits(brightness: Brightness.dark),
        _card.darkElevatedColor,
      ),
      highContrastColor: at(
        const GlassTraits(highContrast: true),
        _card.highContrastColor,
      ),
      darkHighContrastColor: at(
        const GlassTraits(brightness: Brightness.dark, highContrast: true),
        _card.darkHighContrastElevatedColor,
      ),
    );
  }

  final primary = reads(
    accent,
    accent,
    contrast: 4.5,
    highContrast: 7,
    tints: true,
  );
  return (
    primary: primary,
    onPrimary: GlassDynamicColor.withBrightnessAndContrast(
      color: _onFill(primary.color),
      darkColor: _onFill(primary.darkColor),
      highContrastColor: _readableOn(primary.highContrastColor),
      darkHighContrastColor: _readableOn(primary.darkHighContrastColor),
    ),
    label: reads(
      trace(0.22, 0.04),
      trace(0.96, 0.012),
      contrast: 12,
      highContrast: 15,
    ),
    secondaryLabel: reads(
      trace(0.52, 0.03),
      trace(0.72, 0.02),
      contrast: 4.5,
      highContrast: 7,
    ),
    tertiaryLabel: reads(
      trace(0.66, 0.025),
      trace(0.58, 0.02),
      contrast: 3,
      highContrast: 4.5,
    ),
    quaternaryLabel: reads(
      trace(0.8, 0.02),
      trace(0.45, 0.02),
      contrast: 1.5,
      highContrast: 3,
    ),
    background: page,
  );
}

// A brand's color is one color: of a system color, such as systemGreen, it is
// the light one.
Color _lightOf(Color color) =>
    GlassDynamicColor.resolveWith(color, const GlassTraits());

// The label of a button filled with [fill]: white wherever it reads there, as
// iOS keeps it, though black would stand out more from a dark mode's red, else
// black. UIKit's own rule (`GlassColorsInternal.legibleOn`) keeps white on a
// pastel too, which a derived accent need not.
Color _onFill(Color fill) {
  const white = Color(0xFFFFFFFF);
  return _contrast(white, fill) >= _largeText ? white : _readableOn(fill);
}

// The contrast of the bold or large label of a button, the least WCAG 2 asks
// of one. More would take a bright color far from the brand's.
const double _largeText = 3;

// White or black, whichever stands out more from [fill].
Color _readableOn(Color fill) {
  const white = Color(0xFFFFFFFF);
  const black = Color(0xFF000000);
  return _contrast(white, fill) >= _contrast(black, fill) ? white : black;
}

// The contrast of [a] and [b], 1 to 21, as WCAG 2 counts it.
double _contrast(Color a, Color b) {
  final (la, lb) = (a.computeLuminance(), b.computeLuminance());
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

// A color in OKLCH, whose lightness moves without a shift of its hue
// (Björn Ottosson, "A perceptual color space for image processing").
@immutable
final class const _Lch(
  final double lightness,
  final double chroma,
  final double hue,
) {
  factory _Lch.of(Color color) {
    final srgb = color.withValues(colorSpace: ColorSpace.sRGB);
    final (r, g, b) = (_linear(srgb.r), _linear(srgb.g), _linear(srgb.b));
    final l = _root(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
    final m = _root(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
    final s = _root(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
    final x = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s;
    final y = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s;
    return _Lch(
      0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
      math.sqrt(x * x + y * y),
      math.atan2(y, x),
    );
  }

  static const _step = 0.005;

  /// This color, taken [darker] or lighter only as far as it needs to stand
  /// [contrast] from each of [grounds], and [_largeText] from one under a
  /// [fill] of its own.
  Color reading(
    List<Color> grounds,
    double contrast, {
    required bool darker,
    required double fill,
  }) {
    for (var l = lightness; l > 0 && l < 1; l += darker ? -_step : _step) {
      final color = _Lch(l, chroma, hue).color;
      final reads = grounds.every(
        (ground) =>
            _contrast(color, ground) >= contrast &&
            (fill == 0 ||
                _contrast(
                      color,
                      Color.alphaBlend(color.withValues(alpha: fill), ground),
                    ) >=
                    _largeText),
      );
      if (reads) return color;
    }
    return darker ? const Color(0xFF000000) : const Color(0xFFFFFFFF);
  }

  /// The color in sRGB, with as much of its chroma as sRGB holds there.
  Color get color {
    for (var c = chroma; c > 0; c -= 0.002) {
      final (r, g, b) = _channels(c);
      if ([r, g, b].every((v) => v > -0.0005 && v < 1.0005)) {
        return _srgb(r, g, b);
      }
    }
    final (r, g, b) = _channels(0);
    return _srgb(r, g, b);
  }

  (double, double, double) _channels(double chroma) {
    final (x, y) = (chroma * math.cos(hue), chroma * math.sin(hue));
    final l = _cube(lightness + 0.3963377774 * x + 0.2158037573 * y);
    final m = _cube(lightness - 0.1055613458 * x - 0.0638541728 * y);
    final s = _cube(lightness - 0.0894841775 * x - 1.2914855480 * y);
    return (
      4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
      -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
      -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s,
    );
  }

  // At 8 bits a channel, so the contrast held is the one drawn.
  static Color _srgb(double r, double g, double b) => Color.fromARGB(
    255,
    (_encoded(r) * 255).round(),
    (_encoded(g) * 255).round(),
    (_encoded(b) * 255).round(),
  );

  static double _cube(double v) => v * v * v;

  static double _root(double v) => math.pow(math.max(0, v), 1 / 3).toDouble();

  static double _linear(double v) =>
      v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();

  static double _encoded(double v) => v <= 0.0031308
      ? 12.92 * math.max(0, v)
      : 1.055 * math.pow(math.min(1, v), 1 / 2.4) - 0.055;
}
