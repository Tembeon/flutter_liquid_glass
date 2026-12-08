import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/kinesis/widgets.dart';
import 'package:apple_liquid_glass/src/foundation/ambient.dart';
import 'package:apple_liquid_glass/src/foundation/theme.dart';
import 'package:apple_liquid_glass/src/foundation/traits.dart';
import 'package:apple_liquid_glass/src/liquid/adaptive.dart';
import 'package:apple_liquid_glass/src/liquid/liquid.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/widgets.dart';

/// The root of an app's glass: the traits, theme and renderer of every
/// control below, and the rate the app draws frames at.
///
/// Put one above the app's navigator, usually in `WidgetsApp.builder`, so
/// that alerts, sheets and pages pushed on that navigator sit under it
/// too. [data] sets the theme: colors, type and the controls' styles;
/// [traits] the traits the app sets over the platform's, such as a dark
/// appearance. [renderer] picks how the glass draws, and an app that lets
/// its users choose passes their choice here; it switches at any time, and
/// the controls keep their state. Awaiting [precacheGlass] before `runApp`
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
///       builder: (context, child) =>
///           GlassScope(child: GlassToaster(child: child!)),
///       home: const Center(child: Text('Hello')),
///     ),
///   );
/// }
/// ```
///
/// It places, from the outside in:
///
///  * a `FrameCadenceScope`, the rate the app draws frames at;
///  * a [GlassPlatformScope], which reads what iOS decides about the window
///    and the accessibility settings Flutter does not report;
///  * a [GlassTraitsOverride] of [traits];
///  * a [GlassTheme] of [data], which moves to a new [data] on
///    [themeSpring] as [GlassThemeData.lerp] interpolates (Flutter: the
///    `AnimatedTheme` of `MaterialApp`), and switches at once under the
///    Reduce Motion of the traits above it; while it moves, a widget that
///    reads a part of the theme that differs between the two rebuilds
///    every frame, and at rest the theme is [data] exactly;
///  * a [GlassRendererScope] of [renderer];
///  * the renderer's own theme (`LiquidGlassTheme`), so that an app's own
///    `liquid_glass_renderer` glass draws under the same traits as the
///    controls: brightness and contrast through `MediaQuery`, the Liquid
///    Glass slider, Reduce Transparency and fake glass while the system
///    prefers that the app reduce its resource usage through the theme
///    this scope and every [GlassTraitsOverride] below it write;
///  * the window's tint, which a presentation that occludes it dims;
///  * the default text and icons: the body style in the label color of the
///    traits.
///
/// An app places itself what shows over its pages: a `GlassToaster` for
/// its toasts, under this scope, as in the example above.
///
/// By default the glass draws with [AdaptiveGlassRenderer]: liquid glass
/// where the device draws it well, fake glass (blurred and lit, without
/// bending) elsewhere and on the web. [FlatGlassRenderer] draws a fill per
/// role with no backdrop reads. Without a `GlassScope` or a
/// [GlassRendererScope] above, controls draw flat, as under
/// [FlatGlassRenderer], with the default [GlassThemeData].
///
/// A subtree takes other traits from a [GlassTraitsOverride], another
/// theme from a [GlassTheme], or another renderer from a
/// [GlassRendererScope].
///
/// Under Reduce Transparency the liquid renderer draws iOS 27's glass for
/// it ([GlassTraits.reduceTransparency]).
class const GlassScope({
  /// The subtree the traits, theme and renderer apply to.
  required final Widget child,

  /// The theme of the controls below.
  final GlassThemeData data = const GlassThemeData(),

  /// The traits the app sets over the platform's, such as a dark
  /// appearance: a [GlassTraitsOverride] over the whole app.
  final GlassTraitsOverrideData traits = const GlassTraitsOverrideData(),

  /// The renderer that draws the glass below.
  final GlassRenderer renderer = const AdaptiveGlassRenderer(),

  /// The spring the theme moves on when [data] changes.
  final Spring themeSpring = Spring.smooth,

  /// Whether the iPhone Duo shows its side column, as
  /// [GlassPlatformScope.barColumnBehavior].
  final GlassBarColumnBehavior? barColumnBehavior,
  super.key,
}) extends StatelessWidget {
  /// Applies [traits], [data] and [renderer] to [child].
  this;

  @override
  Widget build(BuildContext context) => FrameCadenceScope(
    child: GlassPlatformScope(
      barColumnBehavior: barColumnBehavior,
      child: GlassTraitsOverride(
        data: traits,
        child: _ThemeSpring(
          data: data,
          spring: themeSpring,
          child: GlassRendererScope(
            renderer: renderer,
            child: Builder(
              builder: (context) => themedLiquidGlass(
                context,
                GlassTraitsCarrier(
                  carry: carryTraitsToLiquidGlass,
                  child: GlassThemeInternal.occlusion(
                    child: GlassDefaultTextStyle(
                      role: GlassTextRole.body,
                      child: GlassAmbientStyle(child: child),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class const _ThemeSpring({
  required final GlassThemeData data,
  required final Spring spring,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_ThemeSpring> createState() => _ThemeSpringState();
}

class _ThemeSpringState() extends State<_ThemeSpring> {
  late final _progress = MotionValue<double>(
    1,
    converter: MotionConverter.opacity,
    clock: MotionClockScope.of(context),
  );
  late GlassThemeData _from = widget.data;

  GlassThemeData get _shown =>
      GlassThemeData.lerp(_from, widget.data, _progress.value.clamp(0, 1));

  @override
  void didUpdateWidget(_ThemeSpring oldWidget) {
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
    withSpring(widget.spring, () => _progress.target = 1);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _progress,
    builder: (context, child) => GlassTheme(data: _shown, child: child!),
    child: widget.child,
  );
}
