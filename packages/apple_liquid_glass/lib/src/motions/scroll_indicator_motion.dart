import 'dart:math' as math;
import 'dart:ui';

import 'package:apple_liquid_glass/kinesis/motion.dart';

/// The visual style of a scroll indicator (`UIScrollView.IndicatorStyle`).
enum GlassScrollIndicatorStyle {
  /// Adapts to the interface brightness (dark on light, white on dark).
  automatic,

  /// Dark translucent indicator (`rgba(0, 0, 0, 0.5)`).
  black,

  /// Light translucent indicator (`rgba(255, 255, 255, 0.5)`).
  white,
}

/// The motion, geometry and luma-reactive color law of iOS 27's scroll
/// indicator (`_UIScrollViewScrollIndicator` and
/// `_UIScrollViewWolfScrollIndicatorLumaDelegate`).
///
/// From UIKit's code (`scroll-indicator` passport): resting thickness `3` pt,
/// expanded `8` pt during direct manipulation (growing `5` pt inward from the
/// edge), continuous capsule corner radius `size * 0.5`, minimum resting
/// length `36` pt, minimum overscroll compressed length `7` pt, expand spring
/// `0.2 s` / damping `1.0`, collapse spring `0.3 s` / damping `1.0`, flash
/// fade-in `0.5 s` -> hold `1.0 s` -> fade-out `0.5 s`.
///
/// Times are seconds on the motion's timeline.
final class ScrollIndicatorMotion extends Motion {
  /// Creates a hidden, unexpanded scroll indicator motion.
  ScrollIndicatorMotion({super.clock});

  /// Resting thickness of the indicator bar, in points.
  static const double restingThickness = 3;

  /// Expanded thickness during direct thumb manipulation, in points.
  static const double expandedThickness = 8;

  /// Minimum resting thumb length along the scroll axis, in points.
  static const double minLength = 36;

  /// Minimum compressed thumb length during overscroll rubber-banding.
  static const double minOverscrollLength = 7;

  /// Hit-testing expansion around the indicator rect (`top/bottom: 5`,
  /// `left/right: 10`).
  static const double hitHorizontalOutset = 10;

  /// See [hitHorizontalOutset].
  static const double hitVerticalOutset = 5;

  static const _expandSpring = Spring.response(0.2);
  static const _collapseSpring = Spring.response(0.3);

  /// Duration of fade-in and fade-out animations (`0.5 s`).
  static const double fadeDuration = 0.5;

  /// Hold delay after [flash] before scheduling fade-out (`1.0 s`).
  static const double flashHold = 1.0;

  static const _fadeCurve = TimingCurve(fadeDuration);
  static const _hideSlot = #hide;

  late final _opacity = own(
    MotionValue<double>(0, restDistance: () => MotionRest.opacity),
  );
  late final _expansion = own(
    MotionValue<double>(
      0,
      spring: _expandSpring,
      restDistance: () => MotionRest.scale(expandedThickness),
    ),
  );

  bool _expanded = false;

  /// Current opacity (`0` hidden to `1` visible).
  double get opacity => _opacity.valueAt(now).clamp(0.0, 1.0);

  /// Current expansion progress (`0` resting `3` pt to `1` expanded `8` pt).
  double get expansion => _expansion.valueAt(now);

  /// Current thickness in points (`3` to `8`).
  double get thickness =>
      restingThickness + (expandedThickness - restingThickness) * expansion;

  /// Current continuous capsule corner radius (`thickness * 0.5`).
  double get cornerRadius => thickness * 0.5;

  /// Whether direct thumb manipulation is currently expanded.
  bool get isExpanded => _expanded;

  /// Shows the indicator at time [t], cancelling any pending hide.
  void show(double t, {bool animated = true}) {
    advance(t);
    unschedule(_hideSlot);
    if (!animated) {
      _opacity.snap(t, 1);
      return;
    }
    _opacity.animate(t, 1, animation: _fadeCurve);
  }

  /// Flashes the indicator at time [t]: fades in over [fadeDuration], holds
  /// for [flashHold], then fades out over [fadeDuration].
  void flash(double t) {
    show(t);
    at(t + flashHold, (s) => hide(s), slot: _hideSlot);
  }

  /// Hides the indicator at time [t].
  void hide(double t, {bool animated = true}) {
    advance(t);
    unschedule(_hideSlot);
    if (!animated) {
      _opacity.snap(t, 0);
      return;
    }
    _opacity.animate(t, 0, animation: _fadeCurve);
  }

  /// Expands or collapses the indicator for direct manipulation at time [t].
  void setExpanded(double t, {required bool expanded, bool animated = true}) {
    advance(t);
    if (expanded == _expanded) return;
    _expanded = expanded;
    final target = expanded ? 1.0 : 0.0;
    if (!animated) {
      _expansion.snap(t, target);
      return;
    }
    _expansion.retarget(
      t,
      target,
      spring: expanded ? _expandSpring : _collapseSpring,
    );
  }

  /// Computes the scrollbar thumb rect inside [box] for [vertical],
  /// [fraction] (`< 0` or `> 1` rubber-bands), [viewportFraction],
  /// [thickness], [margin], and [rtl]; null when the content fits the viewport.
  static Rect? thumbRect({
    required Size box,
    required bool vertical,
    required double fraction,
    required double viewportFraction,
    required double thickness,
    required double margin,
    bool rtl = false,
  }) {
    final track = (vertical ? box.height : box.width) - margin * 2;
    if (track <= 0) return null;
    final vp = viewportFraction.clamp(0.0, 1.0);
    if (vp >= 1.0) return null;
    var length = math.max(minLength, track * vp);
    if (fraction < 0) {
      length = math.max(minOverscrollLength, length + fraction * track);
    } else if (fraction > 1) {
      length = math.max(minOverscrollLength, length - (fraction - 1) * track);
    }
    length = math.min(length, track);
    final travel = track - length;
    final pos = margin + travel * fraction.clamp(0.0, 1.0);
    if (vertical) {
      final left = rtl ? margin : box.width - margin - thickness;
      return Rect.fromLTWH(left, pos, thickness, length);
    }
    final top = box.height - margin - thickness;
    return Rect.fromLTWH(pos, top, length, thickness);
  }

  /// Resolves UIKit's standard indicator color for [style] and [brightness].
  static Color colorForStyle(
    GlassScrollIndicatorStyle style,
    Brightness brightness,
  ) => switch (style) {
    GlassScrollIndicatorStyle.automatic =>
      brightness == Brightness.dark
          ? const Color.fromRGBO(255, 255, 255, 0.5)
          : const Color.fromRGBO(0, 0, 0, 0.35),
    GlassScrollIndicatorStyle.black => const Color.fromRGBO(0, 0, 0, 0.5),
    GlassScrollIndicatorStyle.white => const Color.fromRGBO(255, 255, 255, 0.5),
  };

  /// Computes UIKit's continuous luma-reactive indicator color for backdrop
  /// [luma] in `0.0...1.0` (`_UIScrollViewWolfScrollIndicatorLumaDelegate`).
  static Color lumaColor(double luma) {
    final clamped = luma.clamp(0.0, 1.0);
    final white = (0.4 + 0.4 * math.cos(0.8 * math.pi * clamped)).clamp(
      0.0,
      1.0,
    );
    final alpha = (0.4 - 0.1 * math.sin(2.0 * math.pi * clamped)).clamp(
      0.0,
      1.0,
    );
    return Color.from(alpha: alpha, red: white, green: white, blue: white);
  }
}
