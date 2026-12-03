import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/motions.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_entry.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/navigation_bar.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

part 'package:apple_liquid_glass/src/widgets/navigation/navigation_bar_style.style.g.dart';

/// The look of a [GlassNavigationBar].
///
/// See also:
///
///  * [GlassNavigationBar], which wears it.
///  * [GlassBarItemStyle], the look of the bar's items.
///  * `GlassToolbarStyle`, the style of the toolbar.
@immutable
class GlassNavigationBarStyle extends GlassStyle<GlassNavigationBarStyle>
    with _$GlassNavigationBarStyle {
  /// Creates a style.
  const GlassNavigationBarStyle({
    this.backgroundColor,
    this.foregroundColor,
    this.titleTextStyle,
    this.largeTitleTextStyle,
    this.itemStyle,
    this.metrics,
  });

  /// The theme's [GlassNavigationBarStyle] at [context], or null without
  /// one: the look between a widget's own style and its defaults.
  static GlassNavigationBarStyle? maybeOf(BuildContext context) =>
      GlassTheme.styleOf<GlassNavigationBarStyle>(context);

  /// A fill behind the bar (UIKit `backgroundColor` of the bar's
  /// appearance); none by default, as iOS 27's bar shows the content under
  /// it through its edge effect.
  final Color? backgroundColor;

  /// The color of the titles; [GlassColors.label] by default.
  final Color? foregroundColor;

  /// The inline title's style: 17 points semibold by default.
  ///
  /// Measured (bars passport, "Metrics").
  final TextStyle? titleTextStyle;

  /// The large title's style: 34 points bold by default.
  ///
  /// Measured (bars passport, "Metrics").
  final TextStyle? largeTitleTextStyle;

  /// The look of the bar's items; read from the theme's style only (see
  /// [GlassBarItemStyle]).
  final GlassBarItemStyle? itemStyle;

  /// The geometry of the bar's capsules and buttons; null for the window's,
  /// [GlassBarMetrics.navigation] or iPhone Duo's
  /// [GlassBarMetrics.tallNavigation] ([GlassNavigationBar.metricsOf]).
  ///
  /// Read from the theme's style only, as the pages of a navigator share one
  /// bar.
  ///
  /// The row keeps the window's height ([GlassNavigationBar.heightOf]) and
  /// its sides: capsules stand at its top and the title centers on them.
  ///
  /// Fidelity. Only the window's metrics are measured.
  final GlassBarMetrics? metrics;
}
