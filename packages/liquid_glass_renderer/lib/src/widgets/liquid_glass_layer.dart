import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:liquid_glass_renderer/src/ios27/resolve_glass.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_backdrop.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_field.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_layer_frame.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_settings.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_support.dart';
import 'package:liquid_glass_renderer/src/painting/liquid_glass_theme_data.dart';
import 'package:liquid_glass_renderer/src/painting/raw_layer_frame.dart';
import 'package:liquid_glass_renderer/src/painting/resolved_glass.dart';
import 'package:liquid_glass_renderer/src/widgets/liquid_glass_precache.dart';
import 'package:liquid_glass_renderer/src/widgets/liquid_glass_render_scope.dart';
import 'package:liquid_glass_renderer/src/widgets/liquid_glass_theme.dart';
import 'package:liquid_glass_renderer/src/widgets/raw_glass_layer.dart';

/// One glass: every `LiquidGlass` below it draws as [settings], from one read
/// of what lies under the layer.
///
/// A layer is the unit of look and, without the composer
/// (`installLiquidGlassComposer`), the unit of backdrop reads: shapes on one
/// layer share everything in [settings], and their tint, geometry,
/// visibility and glow are their own. Glass of another kind goes on a layer
/// of its own, as iOS 27 draws each style of glass in a container as a group
/// of its own; where the kinds lie mixed, one layer nests in the other and
/// the outer kind's glass draws at the outer layer's `LiquidGlassPlace`.
/// Declared layer-wide, as one read requires:
///
///  * the blur and a lens's optics are worn at the smallest shape's size;
///  * at most three looks are drawn exactly, a look being a size (which
///    changes the look between 64 and 160 points) with a grey or a coloured
///    tint; glass past them draws with the look nearest its own, and debug
///    builds say so;
///  * a lens pulls and shrinks about the middle of the layer's glass.
///
/// What the system asks of the glass, and where it draws flat or fake glass
/// instead of full glass, comes from the nearest `LiquidGlassTheme`.
///
/// Widgets between the layer and its `LiquidGlass` widgets that paint, such
/// as a colored background, paint over the glass: the layer draws all of its
/// glass before its child.
///
/// The layer cuts its glass as the widgets between it and a `LiquidGlass` cut
/// what they paint: Flutter's clip widgets and scroll views, and boxes such as
/// a [Stack] that something overflows. A render object of the app's own that
/// clips says so through [RenderObject.describeApproximatePaintClip], as
/// `RenderClipRect` does, or glass in it is drawn past the clip. So does one
/// above the layer: Impeller bounds the pass that reads the backdrop by the
/// clips around it, and glass may sample the backdrop off by the inset of a
/// clip it does not know.
///
/// A clip around some of the layer's glass and not around the rest cuts it
/// along whole pixels, as a box with round corners: a path cuts it to the box
/// around the path. In a layer of its own such glass is cut to the path.
///
/// ## Example
///
/// ```dart
/// Widget build(BuildContext context) {
///   return LiquidGlassLayer(
///     child: Column(
///       children: [
///         LiquidGlass(
///           shape: LiquidRoundedSuperellipse(radius: 10),
///           child: const SizedBox.square(dimension: 100),
///         ),
///         const SizedBox(height: 100),
///         LiquidGlassBlendGroup(
///           blend: 20,
///           child: Row(
///             children: [
///               LiquidGlass(
///                 shape: const LiquidOval(),
///                 child: const SizedBox.square(dimension: 100),
///               ),
///               LiquidGlass(
///                 shape: const LiquidRoundedSuperellipse(radius: 20),
///                 child: const SizedBox.square(dimension: 100),
///               ),
///             ],
///           ),
///         ),
///       ],
///     ),
///   );
/// }
/// ```
class LiquidGlassLayer extends StatefulWidget {
  /// A layer of [settings].
  const LiquidGlassLayer({
    required this.child,
    this.settings = const LiquidGlassSettings.ios27Regular(),
    this.field,
    this.backdrop = const LiquidGlassBackdrop.read(),
    super.key,
  }) : frame = null;

  /// A layer whose settings and field follow [frame]: each frame it notifies
  /// is written into the layer's render object, of full glass or its stand-in,
  /// without a build, as a lifted lens writes its lift.
  ///
  /// Its shapes draw each frame's glass in that frame. Glass in the child
  /// of one of its shapes draws on a layer of its own, which takes the glass
  /// of the frame the layer last built with.
  const LiquidGlassLayer.live({
    required ValueListenable<LiquidGlassLayerFrame> this.frame,
    required this.child,
    this.backdrop = const LiquidGlassBackdrop.read(),
    super.key,
  }) : settings = const LiquidGlassSettings.ios27Regular(),
       field = null;

  /// The glass the layer's shapes draw; a live layer takes its frame's.
  final LiquidGlassSettings settings;

  /// The distance field of the one body the layer's shapes form, which the
  /// layer shades in place of their own outlines (menus, popovers). Its shapes
  /// still give their clips, bounds and tints, and the first of them that
  /// casts a shadow casts the body's. A live layer takes its frame's.
  final LiquidGlassField? field;

  /// Where the glass takes what it shows through: what lies under the layer,
  /// or a solid color, which skips the read where it is opaque. Fake glass
  /// reads what lies under it either way, and flat glass nothing.
  final LiquidGlassBackdrop backdrop;

  /// The frames of a live layer.
  final ValueListenable<LiquidGlassLayerFrame>? frame;

  /// The layer's content, among it the `LiquidGlass` shapes it draws.
  final Widget child;

  /// The settings of the nearest layer above [context], or null where there
  /// is none. A live layer's are the frame it last built with.
  static LiquidGlassSettings? maybeSettingsOf(BuildContext context) =>
      LayerGlass.maybeOf(context)?.settings;

  /// The settings of the nearest layer above [context], which there must be.
  static LiquidGlassSettings settingsOf(BuildContext context) =>
      maybeSettingsOf(context) ?? (throw noLiquidGlassLayerError(context));

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty('settings', settings))
      ..add(DiagnosticsProperty('field', field, defaultValue: null))
      ..add(DiagnosticsProperty('backdrop', backdrop))
      ..add(DiagnosticsProperty('frame', frame, defaultValue: null));
  }

  @override
  State<LiquidGlassLayer> createState() => _LiquidGlassLayerState();
}

class _LiquidGlassLayerState extends State<LiquidGlassLayer> {
  LiquidGlassThemeData? _theme;
  LiquidGlassSettings? _resolvedSettings;
  ResolvedGlass? _resolved;
  ValueNotifier<RawLayerFrame>? _raw;

  LiquidGlassSettings get _settings =>
      widget.frame?.value.settings ?? widget.settings;

  ResolvedGlass _resolve(LiquidGlassSettings settings) {
    if (_resolved case final resolved? when settings == _resolvedSettings) {
      return resolved;
    }
    _resolvedSettings = settings;
    return _resolved = resolveGlass(settings, _theme!);
  }

  RawLayerFrame _rawFrame() {
    final frame = widget.frame!.value;
    final resolved = _resolve(frame.settings);
    return RawLayerFrame(
      settings: resolved.optics,
      field: frame.field,
      defaultAppearance: resolved.appearance,
      shadows: resolved.shadows,
      lens: resolved.lens,
      blur: frame.contentBlurSigma,
    );
  }

  void _onFrame() => _raw!.value = _rawFrame();

  // No full glass where the theme's policy forbids it on a device whose support
  // is known; where it is not yet, the raw layer loads full glass and draws the
  // stand-in meanwhile.
  bool get _mayDrawFull => switch (liquidGlassSupport.value) {
    final LiquidGlassAvailableSupport support =>
      _theme!.effectiveFallback.drawsFullGlass(support),
    LiquidGlassPendingSupport() || LiquidGlassUnavailableSupport() =>
      _theme!.effectiveFallback != LiquidGlassFallback.always,
  };

  void _onSupport() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    liquidGlassSupport.addListener(_onSupport);
    widget.frame?.addListener(_onFrame);
  }

  @override
  void didUpdateWidget(covariant LiquidGlassLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.frame, widget.frame)) {
      oldWidget.frame?.removeListener(_onFrame);
      widget.frame?.addListener(_onFrame);
    }
  }

  @override
  void dispose() {
    liquidGlassSupport.removeListener(_onSupport);
    widget.frame?.removeListener(_onFrame);
    _raw?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = LiquidGlassTheme.of(context);
    if (theme != _theme) {
      _theme = theme;
      _resolved = null;
    }
    final settings = _settings;
    final resolved = _resolve(settings);
    final full = _mayDrawFull;
    final Widget layer;
    if (widget.frame == null) {
      _raw?.dispose();
      _raw = null;
      layer = RawGlassLayer(
        settings: resolved.optics,
        defaultAppearance: resolved.appearance,
        shadows: resolved.shadows,
        lens: resolved.lens,
        full: full,
        standIn: theme.standIn,
        field: widget.field,
        backdrop: widget.backdrop,
        child: widget.child,
      );
    } else {
      final frame = _rawFrame();
      final raw = (_raw ??= ValueNotifier(frame))..value = frame;
      layer = RawGlassLayer.live(
        frame: raw,
        full: full,
        standIn: theme.standIn,
        backdrop: widget.backdrop,
        child: widget.child,
      );
    }
    return LayerGlass(settings: settings, theme: theme, child: layer);
  }
}

/// The settings and the theme of the nearest `LiquidGlassLayer`, which its
/// shapes need only to know there is one: they wear its face and cast its
/// shadows through the raw layer, which a live frame writes into.
@internal
class LayerGlass extends InheritedWidget {
  /// The glass of a layer of [settings] under [theme].
  const LayerGlass({
    required this.settings,
    required this.theme,
    required super.child,
    super.key,
  });

  /// The layer's settings.
  final LiquidGlassSettings settings;

  /// The theme the layer draws all of its glass under
  /// ([LiquidGlassTheme.of]).
  final LiquidGlassThemeData theme;

  /// The glass of the nearest layer above [context], or null; [context]
  /// rebuilds when its settings change.
  static LayerGlass? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LayerGlass>();

  /// Whether there is a layer above [context], which does not rebuild
  /// [context].
  static bool isAbove(BuildContext context) =>
      context.getInheritedWidgetOfExactType<LayerGlass>() != null;

  @override
  bool updateShouldNotify(LayerGlass oldWidget) =>
      oldWidget.settings != settings;
}
