import 'package:apple_liquid_glass/kinesis/widgets.dart';
import 'package:apple_liquid_glass/src/foundation/platform.dart';
import 'package:apple_liquid_glass/src/foundation/theme.dart';
import 'package:flutter/widgets.dart';

/// How far forward an interface sits; wrap presented content in a
/// `GlassTraitsOverride` to raise it (the package's presentations do not).
///
/// UIKit: `UIUserInterfaceLevel`.
enum GlassInterfaceLevel() {
  /// The app's own pages.
  base,

  /// Content presented over them: sheets, popovers, menus.
  elevated,
}

/// The traits glass widgets resolve their looks against: appearance,
/// contrast and the accessibility settings.
///
/// UIKit: `UITraitCollection`. Flutter: the accessibility fields of
/// `MediaQueryData`.
///
/// [GlassTraits.of] reads the theme's brightness, then the platform's;
/// contrast and Bold Text from `MediaQuery`; the pixel ratio from the
/// view; Reduce Motion and Prefer Cross-Fade from kinesis's
/// `MotionTraitsOverride.of` (the platform, `MediaQuery` disabled
/// animations, or an override, with the cross-fade setting a
/// `GlassPlatformScope` or `GlassTraitsOverride` reports); the interface
/// level and the other settings Flutter does not report from the nearest
/// `GlassTraitsOverride`, then, for the settings, from what a
/// `GlassPlatformScope` reads on iOS and macOS.
///
/// See also:
///
///  * [GlassTraitsOverride], which sets what Flutter does not report.
///  * [GlassPlatformScope], which reads those on iOS and macOS.
///  * `MotionTraits`, kinesis's traits of motion.
@immutable
final class const GlassTraits({
  /// Light or dark.
  final Brightness brightness = Brightness.light,

  /// Whether the content is presented over other content.
  final GlassInterfaceLevel interfaceLevel = GlassInterfaceLevel.base,

  /// Increase Contrast (iOS) or high contrast text (Android).
  final bool highContrast = false,

  /// Bold Text.
  final bool boldText = false,

  /// On/Off Labels: a switch marks its state with a bar or a ring.
  final bool onOffSwitchLabels = false,

  /// Reduce Motion.
  final bool reduceMotion = false,

  /// Reduce Transparency: the liquid renderer draws iOS 27's glass for it
  /// (`LiquidGlassThemeData.reduceTransparency`: no refraction, a wide blur,
  /// a nearly flat face), a lifted lens keeps its glass without its bend,
  /// and a scroll edge covers its bar with the background over a hairline.
  final bool reduceTransparency = false,

  /// Prefer Cross-Fade Transitions, which iOS offers with Reduce Motion: pages
  /// cross-fade instead of sliding.
  ///
  /// On only with [reduceMotion], and following it where nothing reports the
  /// setting: kinesis's `MotionTraits.prefersCrossFade`, which the motions
  /// read.
  final bool prefersCrossFade = false,

  /// Show Borders: glass surfaces draw a hairline around their bodies, an
  /// unmeasured stand-in for iOS's (the label color at 35 percent, one
  /// point).
  final bool showBorders = false,

  /// Reduce Highlighting Effects: a pressed glass surface keeps its flex and
  /// lift but raises no glow under the finger, as iOS skips the glows of a
  /// glass press.
  ///
  /// UIKit: `AccessibilitySettings.isReduceHighlightingEffectsEnabled`
  /// (iOS 26.4).
  final bool reduceHighlighting = false,

  /// Where the Liquid Glass slider of iOS 27 (Settings, Appearance) stands,
  /// from 0 (Clear) to 1 (Tinted): the liquid renderer's glass takes its
  /// wash and blur from it (`LiquidGlassThemeData.sliderPosition`).
  final double glassSliderPosition = 0,

  /// Whether the system prefers that the app scale back resource-intensive
  /// work, such as live effects: `AdaptiveGlassRenderer` draws its
  /// fallback while it is on.
  ///
  /// UIKit: `UITraitCollection.systemPrefersReducedResourceUsage` (iOS 27).
  final bool prefersReducedResourceUsage = false,

  /// The device pixels per logical pixel of the view the glass draws into:
  /// the view's own ratio, not a `MediaQuery`'s; 1 outside a view.
  final double viewPixelRatio = 1,
}) {
  /// Creates traits; the defaults are the light appearance with no
  /// accessibility setting on.
  this;

  /// The traits at [context].
  factory GlassTraits.of(BuildContext context) {
    final overrides = context
        .dependOnInheritedWidgetOfExactType<_GlassTraitsScope>();
    final settings =
        (GlassPlatformSettings.maybeOf(context) ?? GlassPlatformSettings.none)
            .merge(overrides?.settings);
    final motion = MotionTraitsOverride.of(context);
    return GlassTraits(
      brightness:
          GlassTheme.brightnessOf(context) ??
          MediaQuery.maybePlatformBrightnessOf(context) ??
          Brightness.light,
      interfaceLevel: overrides?.interfaceLevel ?? GlassInterfaceLevel.base,
      highContrast: MediaQuery.maybeHighContrastOf(context) ?? false,
      boldText: MediaQuery.maybeBoldTextOf(context) ?? false,
      onOffSwitchLabels: MediaQuery.maybeOnOffSwitchLabelsOf(context) ?? false,
      reduceMotion: motion.reduceMotion,
      reduceTransparency: settings.reduceTransparency ?? false,
      prefersCrossFade: motion.prefersCrossFade,
      showBorders: settings.showBorders ?? false,
      reduceHighlighting: settings.reduceHighlighting ?? false,
      glassSliderPosition: (settings.glassSliderPosition ?? 0).clamp(0.0, 1.0),
      prefersReducedResourceUsage:
          settings.prefersReducedResourceUsage ?? false,
      viewPixelRatio: _viewPixelRatioOf(context),
    );
  }

  // The view's own ratio, read again when the view's metrics change, which
  // the nearest MediaQuery reports.
  static double _viewPixelRatioOf(BuildContext context) {
    MediaQuery.maybeDevicePixelRatioOf(context);
    return View.maybeOf(context)?.devicePixelRatio ?? 1;
  }

  @override
  bool operator ==(Object other) =>
      other is GlassTraits &&
      other.brightness == brightness &&
      other.interfaceLevel == interfaceLevel &&
      other.highContrast == highContrast &&
      other.boldText == boldText &&
      other.onOffSwitchLabels == onOffSwitchLabels &&
      other.reduceMotion == reduceMotion &&
      other.reduceTransparency == reduceTransparency &&
      other.prefersCrossFade == prefersCrossFade &&
      other.showBorders == showBorders &&
      other.reduceHighlighting == reduceHighlighting &&
      other.glassSliderPosition == glassSliderPosition &&
      other.prefersReducedResourceUsage == prefersReducedResourceUsage &&
      other.viewPixelRatio == viewPixelRatio;

  @override
  int get hashCode => Object.hash(
    brightness,
    interfaceLevel,
    highContrast,
    boldText,
    onOffSwitchLabels,
    reduceMotion,
    reduceTransparency,
    prefersCrossFade,
    showBorders,
    reduceHighlighting,
    glassSliderPosition,
    prefersReducedResourceUsage,
    viewPixelRatio,
  );
}

/// Sets the traits Flutter does not report for the subtree below it; a
/// null field keeps the enclosing value, or the platform's.
///
/// Bold Text, contrast and text size are overridden through `MediaQuery`,
/// brightness through `GlassThemeData.brightness`, and Reduce Motion
/// through kinesis's `MotionTraitsOverride` (`MediaQuery.disableAnimations`
/// can only turn it on). A sheet, an alert or a popover shown from under it
/// keeps its traits.
///
/// See also:
///
///  * [GlassTraits], which reads it.
///  * [MotionTraitsOverride], the same for Reduce Motion.
///  * `GlassEnvironmentOverride`, the same for the window.
class const GlassTraitsOverride({
  /// The subtree the traits apply to.
  required final Widget child,

  /// See [GlassTraits.interfaceLevel].
  final GlassInterfaceLevel? interfaceLevel,

  /// See [GlassTraits.reduceTransparency].
  final bool? reduceTransparency,

  /// See [GlassTraits.prefersCrossFade]; it applies under Reduce Motion.
  final bool? prefersCrossFade,

  /// See [GlassTraits.showBorders].
  final bool? showBorders,

  /// See [GlassTraits.reduceHighlighting].
  final bool? reduceHighlighting,

  /// See [GlassTraits.glassSliderPosition].
  final double? glassSliderPosition,

  /// See [GlassTraits.prefersReducedResourceUsage].
  final bool? prefersReducedResourceUsage,
  super.key,
}) extends StatelessWidget {
  /// Overrides the given traits for [child].
  this;

  @override
  Widget build(BuildContext context) {
    final outer = context
        .dependOnInheritedWidgetOfExactType<_GlassTraitsScope>();
    return _GlassTraitsScope(
      interfaceLevel: interfaceLevel ?? outer?.interfaceLevel,
      settings: (outer?.settings ?? GlassPlatformSettings.none).merge(
        GlassPlatformSettings(
          reduceTransparency: reduceTransparency,
          showBorders: showBorders,
          reduceHighlighting: reduceHighlighting,
          glassSliderPosition: glassSliderPosition,
          prefersReducedResourceUsage: prefersReducedResourceUsage,
        ),
      ),
      child: MotionPlatformTraits(
        prefersCrossFade: prefersCrossFade,
        child: child,
      ),
    );
  }
}

class const _GlassTraitsScope({
  required final GlassInterfaceLevel? interfaceLevel,
  required final GlassPlatformSettings settings,
  required super.child,
}) extends InheritedTheme {
  @override
  Widget wrap(BuildContext context, Widget child) => _GlassTraitsScope(
    interfaceLevel: interfaceLevel,
    settings: settings,
    child: child,
  );

  @override
  bool updateShouldNotify(_GlassTraitsScope oldWidget) =>
      interfaceLevel != oldWidget.interfaceLevel ||
      settings != oldWidget.settings;
}
