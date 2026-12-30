import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/src/painting/glass_appearance.dart';
import 'package:liquid_glass_renderer/src/painting/glass_optics.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_shadow.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_theme_data.dart';

/// The error of glass built at [context] with no `LiquidGlassLayer` above it.
@internal
FlutterError noLiquidGlassLayerError(BuildContext context) =>
    FlutterError.fromParts([
      ErrorSummary('No LiquidGlassLayer found.'),
      ErrorDescription(
        '${context.widget.runtimeType} draws its glass on the nearest '
        'LiquidGlassLayer above it, and there is none.',
      ),
      ErrorHint('Wrap the glass in a LiquidGlassLayer.'),
      context.describeElement('The context used was'),
    ]);

enum _ScopeAspect { settings, defaultAppearance }

/// How a layer draws its glass: whether as full glass where that draws, and
/// what stands in for it elsewhere.
@internal
typedef GlassDrawing = ({bool full, LiquidGlassStandIn standIn});

/// What a `LiquidGlassLayer` gives the widgets under it.
@internal
class LiquidGlassRenderScope extends InheritedModel<Object> {
  /// Creates a new [LiquidGlassRenderScope].
  const LiquidGlassRenderScope({
    required this.settings,
    required this.defaultAppearance,
    required this.shadows,
    required this.drawing,
    required super.child,
    this.lens,
    super.key,
  });

  final GlassOptics settings;

  /// The law a lifted lens's optics follow at its short side, or null for
  /// optics that are the same at every size.
  final GlassOpticsLaw? lens;

  final GlassAppearance defaultAppearance;

  /// The shadows the layer's shapes that set none of their own cast.
  final List<ShapeShadow> shadows;

  /// How the layer draws its glass, and glass in the body of its shapes with
  /// it.
  final GlassDrawing drawing;

  /// The scope of the nearest layer above [context], which there must be;
  /// [context] rebuilds when any of it changes.
  static LiquidGlassRenderScope of(BuildContext context) =>
      maybeOf(context) ?? (throw noLiquidGlassLayerError(context));

  /// The scope of the nearest layer above [context], or null where there is
  /// none; [context] rebuilds when any of it changes.
  static LiquidGlassRenderScope? maybeOf(BuildContext context) =>
      InheritedModel.inheritFrom<LiquidGlassRenderScope>(context);

  /// The settings of the nearest layer above [context], or null where
  /// there is none; [context] rebuilds when they change.
  static GlassOptics? maybeSettingsOf(BuildContext context) =>
      InheritedModel.inheritFrom<LiquidGlassRenderScope>(
        context,
        aspect: _ScopeAspect.settings,
      )?.settings;

  /// The default appearance of the nearest layer above [context], which
  /// there must be; [context] rebuilds when it changes.
  static GlassAppearance defaultAppearanceOf(BuildContext context) =>
      (InheritedModel.inheritFrom<LiquidGlassRenderScope>(
                context,
                aspect: _ScopeAspect.defaultAppearance,
              ) ??
              (throw noLiquidGlassLayerError(context)))
          .defaultAppearance;

  @override
  bool updateShouldNotify(LiquidGlassRenderScope oldWidget) =>
      oldWidget.settings != settings ||
      oldWidget.lens != lens ||
      oldWidget.defaultAppearance != defaultAppearance ||
      !listEquals(oldWidget.shadows, shadows) ||
      oldWidget.drawing != drawing;

  @override
  bool updateShouldNotifyDependent(
    LiquidGlassRenderScope oldWidget,
    Set<Object> dependencies,
  ) =>
      dependencies.contains(_ScopeAspect.settings) &&
          oldWidget.settings != settings ||
      dependencies.contains(_ScopeAspect.defaultAppearance) &&
          oldWidget.defaultAppearance != defaultAppearance;
}
