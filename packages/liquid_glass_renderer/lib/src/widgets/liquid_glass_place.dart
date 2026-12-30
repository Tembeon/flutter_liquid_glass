import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/src/painting/glass_appearance.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_settings.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_shadow.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_theme_data.dart';
import 'package:liquid_glass_renderer/src/rendering/glass_place.dart';
import 'package:liquid_glass_renderer/src/widgets/glass_host.dart';
import 'package:liquid_glass_renderer/src/widgets/liquid_glass_layer.dart';
import 'package:liquid_glass_renderer/src/widgets/liquid_glass_render_scope.dart';

/// Where glass built at one place of the tree draws: on its nearest
/// `LiquidGlassLayer`, in the `LiquidGlassBlendGroup` between the two if
/// there is one.
///
/// Glass draws where the tree puts it, on the nearest layer above it. Glass
/// of two kinds that each fuse only among themselves, as iOS 27 fuses the
/// clear and the regular glass of one container apart, takes two layers,
/// the one nested in the other: [maybeOf] takes the outer layer's place
/// between the two, and [wrap] has glass below the inner layer draw there,
/// with the outer layer's glass.
///
/// The glass [wrap] holds must lie below where the place was taken, as
/// glass lies below its layer.
@immutable
final class LiquidGlassPlace {
  const LiquidGlassPlace._({
    required this._place,
    required this._optics,
    required this._lens,
    required this._defaultAppearance,
    required this._shadows,
    required this._drawing,
    required this._glass,
  });

  final DrawnPlace _place;
  final GlassOptics _optics;
  final GlassOpticsLaw? _lens;
  final GlassAppearance _defaultAppearance;
  final List<ShapeShadow> _shadows;
  final GlassDrawing _drawing;
  final ({LiquidGlassSettings settings, LiquidGlassThemeData theme})? _glass;

  /// Where glass built at [context] draws, or null where there is no layer
  /// above it or it lies inside the body of another glass, which draws it on
  /// a layer of its own; [context] rebuilds when it changes.
  static LiquidGlassPlace? maybeOf(BuildContext context) {
    final place = GlassHost.of(context)?.place;
    if (place is! DrawnPlace) return null;
    final scope = LiquidGlassRenderScope.of(context);
    return LiquidGlassPlace._(
      place: place,
      optics: scope.settings,
      lens: scope.lens,
      defaultAppearance: scope.defaultAppearance,
      shadows: scope.shadows,
      drawing: scope.drawing,
      glass: switch (LayerGlass.maybeOf(context)) {
        LayerGlass(:final settings, :final theme) => (
          settings: settings,
          theme: theme,
        ),
        null => null,
      },
    );
  }

  /// [child], whose glass draws at this place.
  Widget wrap(Widget child) => LiquidGlassRenderScope(
    settings: _optics,
    lens: _lens,
    defaultAppearance: _defaultAppearance,
    shadows: _shadows,
    drawing: _drawing,
    child: GlassHost(
      place: _place,
      child: switch (_glass) {
        (:final settings, :final theme) => LayerGlass(
          settings: settings,
          theme: theme,
          child: child,
        ),
        null => child,
      },
    ),
  );

  @override
  bool operator ==(Object other) =>
      other is LiquidGlassPlace &&
      other._place == _place &&
      other._optics == _optics &&
      other._lens == _lens &&
      other._defaultAppearance == _defaultAppearance &&
      listEquals(other._shadows, _shadows) &&
      other._drawing == _drawing &&
      other._glass == _glass;

  @override
  int get hashCode => Object.hash(
    _place,
    _optics,
    _lens,
    _defaultAppearance,
    Object.hashAll(_shadows),
    _drawing,
    _glass,
  );
}
