import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/kinesis/widgets.dart';
import 'package:apple_liquid_glass/src/foundation/theme.dart';
import 'package:apple_liquid_glass/src/foundation/traits.dart';
import 'package:apple_liquid_glass/src/liquid/adaptive.dart';
import 'package:apple_liquid_glass/src/liquid/liquid.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/widgets.dart';

/// The root of an app's glass: the theme of every control below, the
/// renderer that draws its glass, and the rate the app draws frames at.
///
/// Put one above the app's navigator, usually in `WidgetsApp.builder`, so
/// that alerts, sheets and pages pushed on that navigator sit under it
/// too. [data] sets the theme: colors, type and the controls' styles;
/// [traits] the traits the app sets over the platform's, such as a dark
/// appearance. [renderer] picks how the glass draws, and an app that lets its
/// users choose passes their choice here; it switches at any time, and the
/// controls keep their state. Awaiting [precacheGlass] before `runApp`
/// lets the default renderer draw its pick for the device from the first
/// glass frame on.
///
/// ```dart
/// void main() {
///   runApp(
///     WidgetsApp(
///       color: const Color(0xFF007AFF),
///       pageRouteBuilder: <T>(settings, builder) =>
///           GlassPageRoute<T>(settings: settings, builder: builder),
///       builder: (context, child) => GlassScope(child: child!),
///       home: const Center(child: Text('Hello')),
///     ),
///   );
/// }
/// ```
///
/// By default the glass draws with [AdaptiveGlassRenderer]: liquid glass
/// where the device draws it well, fake glass (blurred and lit, without
/// bending) elsewhere and on the web. [FlatGlassRenderer] draws a fill per
/// role with no backdrop reads. Without a `GlassScope` or a
/// [GlassRendererScope] above, controls draw flat, as under
/// [FlatGlassRenderer], with the default [GlassThemeData].
///
/// When [data] changes, the theme moves to it on [themeSpring] as
/// [GlassThemeData.lerp] interpolates (Flutter: the `AnimatedTheme` of
/// `MaterialApp`); under Reduce Motion it switches at once. While it moves,
/// a widget that reads a part of the theme that differs between the two
/// rebuilds every frame; at rest the theme is [data] exactly.
///
/// It wraps its child in a `FrameCadenceScope` and a [GlassPlatformScope],
/// which reads what iOS decides about the window and the accessibility
/// settings Flutter does not report.
///
/// A subtree takes another theme from a [GlassTheme], or another renderer
/// from a [GlassRendererScope].
///
/// Under Reduce Transparency the liquid renderer draws iOS 27's glass for
/// it ([GlassTraits.reduceTransparency]).
///
/// An app's own `liquid_glass_renderer` glass below draws under the same
/// traits as the controls: brightness and contrast through `MediaQuery`,
/// and the Liquid Glass slider, Reduce Transparency and fake glass while
/// the system prefers that the app reduce its resource usage through the
/// `LiquidGlassTheme` the scope and every `GlassTraitsOverride` below it
/// write.
class const GlassScope({
  /// The subtree the theme and renderer apply to.
  required final Widget child,

  /// The theme of the controls below.
  final GlassThemeData data = const GlassThemeData(),

  /// The traits the app sets over the platform's, such as a dark
  /// appearance: a [GlassTraitsOverride] over the whole app.
  final GlassTraitsOverrideData? traits,

  /// The renderer that draws the glass below.
  final GlassRenderer renderer = const AdaptiveGlassRenderer(),

  /// The spring the theme moves on when [data] changes.
  final Spring themeSpring = Spring.smooth,
  super.key,
}) extends StatefulWidget {
  /// Applies [data] and [renderer] to [child].
  this;

  @override
  State<GlassScope> createState() => _GlassScopeState();
}

class _GlassScopeState() extends State<GlassScope> {
  late final _progress = MotionValue<double>(
    1,
    converter: MotionConverter.opacity,
    clock: MotionClockScope.of(context),
  );
  late GlassThemeData _from = widget.data;

  GlassThemeData get _shown =>
      GlassThemeData.lerp(_from, widget.data, _progress.value.clamp(0, 1));

  @override
  void didUpdateWidget(GlassScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data == widget.data) return;
    _from = GlassThemeData.lerp(
      _from,
      oldWidget.data,
      _progress.value.clamp(0, 1),
    );
    final now = _progress.clock.now;
    if (GlassTraits.of(context).reduceMotion) {
      _progress.snap(now, 1);
      return;
    }
    _progress.snap(now, 0);
    withSpring(widget.themeSpring, () => _progress.target = 1);
  }

  Widget _traits(Widget child) => switch (widget.traits) {
    final traits? => GlassTraitsOverride(data: traits, child: child),
    null => child,
  };

  Widget get _glass => Builder(
    builder: (context) => themedLiquidGlass(
      context,
      GlassTraitsCarrier(
        carry: carryTraitsToLiquidGlass,
        child: GlassThemeInternal.occlusion(child: widget.child),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return GlassRendererScope(
      renderer: widget.renderer,
      child: ListenableBuilder(
        listenable: _progress,
        builder: (context, child) => GlassTheme(data: _shown, child: child!),
        child: FrameCadenceScope(
          child: GlassPlatformScope(child: _traits(_glass)),
        ),
      ),
    );
  }
}
