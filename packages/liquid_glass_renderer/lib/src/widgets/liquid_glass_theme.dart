import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_theme_data.dart';

/// The system state glass below draws under, and where it draws fake glass:
/// the appearance, Increase Contrast, the Liquid Glass slider, Reduce
/// Transparency, the system's wish for less resource use and the fallback
/// policy ([LiquidGlassThemeData]).
///
/// [data] replaces the theme above; [LiquidGlassTheme.merge] lays only the
/// values it is given over it. Where no theme gives
/// [LiquidGlassThemeData.brightness] or [LiquidGlassThemeData.highContrast],
/// glass follows the platform's (`MediaQuery`). Flutter reports neither the
/// slider nor Reduce Transparency, so an app passes them once, above its
/// glass:
///
/// ```dart
/// LiquidGlassTheme.merge(
///   sliderPosition: settings.glassSlider,
///   reduceTransparency: settings.reduceTransparency,
///   child: app,
/// )
/// ```
///
/// A route or overlay that captures the themes of where it was shown
/// (`InheritedTheme.capture`) carries this one too: a theme made by [merge]
/// lays its own values again over the theme where the route shows, so the
/// route follows that theme as it changes. Of two themes made by [merge]
/// between where a route was shown and its navigator, the route carries the
/// nearer one.
class LiquidGlassTheme extends InheritedTheme {
  /// Puts [data] in place of the theme above for [child].
  const LiquidGlassTheme({
    required this.data,
    required super.child,
    super.key,
  }) : _merged = null;

  const LiquidGlassTheme._merged({
    required this.data,
    required _Merged this._merged,
    required super.child,
    super.key,
  });

  final _Merged? _merged;

  /// Lays the values given over the theme above for [child]; a value left
  /// null keeps the one above.
  static Widget merge({
    required Widget child,
    Brightness? brightness,
    bool? highContrast,
    double? sliderPosition,
    bool? reduceTransparency,
    bool? prefersReducedResourceUsage,
    LiquidGlassFallback? fallback,
    Key? key,
  }) => _merge(
    (
      brightness: brightness,
      highContrast: highContrast,
      sliderPosition: sliderPosition,
      reduceTransparency: reduceTransparency,
      prefersReducedResourceUsage: prefersReducedResourceUsage,
      fallback: fallback,
    ),
    child,
    key,
  );

  static Widget _merge(_Merged merged, Widget child, Key? key) => Builder(
    builder: (context) {
      final outer = maybeOf(context) ?? const LiquidGlassThemeData();
      return LiquidGlassTheme._merged(
        key: key,
        merged: merged,
        data: outer.copyWith(
          brightness: merged.brightness,
          highContrast: merged.highContrast,
          sliderPosition: merged.sliderPosition,
          reduceTransparency: merged.reduceTransparency,
          prefersReducedResourceUsage: merged.prefersReducedResourceUsage,
          fallback: merged.fallback,
        ),
        child: child,
      );
    },
  );

  /// The system state for glass below.
  final LiquidGlassThemeData data;

  /// The theme at [context], with its brightness and contrast taken from
  /// `MediaQuery` where no theme gives them, so neither is null.
  static LiquidGlassThemeData of(BuildContext context) {
    final data = maybeOf(context) ?? const LiquidGlassThemeData();
    return data.copyWith(
      brightness:
          data.brightness ??
          MediaQuery.maybePlatformBrightnessOf(context) ??
          Brightness.light,
      highContrast:
          data.highContrast ?? MediaQuery.maybeHighContrastOf(context) ?? false,
    );
  }

  /// The data of the nearest theme above [context] as it was given, or null
  /// without one.
  static LiquidGlassThemeData? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LiquidGlassTheme>()?.data;

  @override
  Widget wrap(BuildContext context, Widget child) => switch (_merged) {
    final merged? => _merge(merged, child, null),
    null => LiquidGlassTheme(data: data, child: child),
  };

  @override
  bool updateShouldNotify(LiquidGlassTheme oldWidget) => oldWidget.data != data;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    data.debugFillProperties(properties);
  }
}

typedef _Merged = ({
  Brightness? brightness,
  bool? highContrast,
  double? sliderPosition,
  bool? reduceTransparency,
  bool? prefersReducedResourceUsage,
  LiquidGlassFallback? fallback,
});
