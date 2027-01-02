import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_entry.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/bar_parts.dart';
import 'package:apple_liquid_glass/src/widgets/navigation/chrome.dart';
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
final class const GlassNavigationBarStyle({
  /// Whether the bar draws as it does in light or in dark, whatever its page
  /// does: its titles, its items and their glass, its search field and its
  /// menus (SwiftUI `toolbarColorScheme`); the page's by default.
  ///
  /// It leaves the color of the status bar's text, which
  /// `CupertinoNavigationBar.brightness` sets, to the app
  /// (`SystemUiOverlayStyle`).
  ///
  /// The titles draw in it too, so a dark bar over a light page needs a
  /// [backgroundColor] for its large title to stand out from the page.
  final Brightness? brightness,

  /// A fill behind the bar (UIKit `backgroundColor` of the bar's
  /// appearance), which in a `GlassPageScaffold` reaches the top of the page,
  /// under the status bar; none by default, as iOS 27's bar shows the content
  /// under it through its edge effect.
  ///
  /// The large title and the search field stand on it until the content has
  /// scrolled them away, and it ends at the row then.
  final Color? backgroundColor,

  /// Draws the background of the bar, over the content and under the capsules
  /// and the titles; null draws [backgroundColor], a [GlassBarBackground].
  ///
  /// The box it is given is the bar's, and in a `GlassPageScaffold` reaches the
  /// top of the page, under the status bar. The page then draws no scroll edge
  /// effect of its own under the bar ([GlassBarScrollEdge.filled]):
  /// [GlassBarBackgroundDetails.scrolledUnder] tells the builder when the
  /// content passes under it.
  final GlassBarBackgroundBuilder? backgroundBuilder,

  /// The color of the titles; the label of [GlassTheme.colorsOf] by default.
  final Color? foregroundColor,

  /// The inline title's style: 17 points semibold by default.
  ///
  /// Its color does nothing: [foregroundColor] colors the title.
  ///
  /// Measured (bars passport, "Metrics").
  final TextStyle? titleTextStyle,

  /// The large title's style: 34 points bold by default.
  ///
  /// Its color does nothing: [foregroundColor] colors the title.
  ///
  /// Measured (bars passport, "Metrics").
  final TextStyle? largeTitleTextStyle,

  /// The look of the bar's items.
  final GlassBarItemStyle? itemStyle,

  /// The geometry of the bar's capsules and buttons; null for the window's,
  /// [GlassBarMetrics.navigation] or iPhone Duo's
  /// [GlassBarMetrics.tallNavigation] ([GlassNavigationBar.metricsOf]).
  ///
  /// The pages of a navigator share one bar, and each page's capsules stand
  /// at its own bar's metrics: a push to a page with other metrics changes
  /// the capsules into its own.
  ///
  /// The row keeps the window's height ([GlassNavigationBar.heightOf]) and
  /// its sides: capsules stand at its top and the title centers on them.
  ///
  /// Fidelity. Only the window's metrics are measured.
  final GlassBarMetrics? metrics,

  /// The glass of the bar's capsules; regular by default. Its tint fills
  /// every capsule; a prominent item's capsule keeps its own tint on the same
  /// glass.
  final Glass? glass,

  /// Draws the body of each capsule in the place of its glass; null draws
  /// [glass], a [GlassBarCapsule].
  ///
  /// The bar moves the body as it moves its glass, and
  /// [GlassBarMetrics.capsuleCornerRadius] of [metrics] gives its corners. An
  /// item that stands on no glass ([GlassBarItem.sharesBackground]) gets none.
  /// The pages of a navigator share one bar, and each page's capsules are drawn
  /// as its own bar says.
  ///
  /// In iPhone Duo's column of bars the capsules stand at the theme's
  /// `GlassToolbarStyle.metrics`, their corners among them.
  final GlassBarCapsuleBuilder? capsuleBuilder,
}) extends GlassStyle<GlassNavigationBarStyle> with _$GlassNavigationBarStyle {
  /// Creates a style.
  this;
}
