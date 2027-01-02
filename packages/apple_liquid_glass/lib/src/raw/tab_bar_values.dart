import 'package:apple_liquid_glass/motion_laws.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Where a tab bar's bottom accessory stands.
///
/// UIKit: `UITabAccessory.Environment`. SwiftUI:
/// `TabViewBottomAccessoryPlacement`.
enum GlassTabAccessoryPlacement() {
  /// Above the expanded bar, across the bar group.
  expanded,

  /// Beside the minimized bar's circle.
  inline,
}

/// What stands at the trailing end of a tab bar, as it is built: how far the
/// bar has minimized, and what expands it again.
///
/// See also:
///
///  * `GlassTabBarCustomTrailing` and `RawGlassTabBar.trailingBuilder`, which
///    get them.
@immutable
final class const GlassTabBarTrailingDetails({
  /// How far the bar has minimized into its circle: 0 expanded, 1 minimized.
  ///
  /// It changes frame by frame and never builds the trailing.
  required final ValueListenable<double> minimized,

  /// The metrics the tab bar lays out by.
  required final GlassTabBarMetrics metrics,

  /// Expands a minimized bar, as a tap on its circle does, and tells whether
  /// it was minimized; does nothing in a bar that is not.
  ///
  /// The circle of a tab that is selected already calls it on a tap, as
  /// UIKit's does.
  final bool Function() expand = _standsExpanded,
}) {
  /// Creates trailing slot details.
  this;

  static bool _standsExpanded() => false;
}

/// Builds what stands at the trailing end of a tab bar, in the circle the bar
/// lays out there.
typedef GlassTabBarTrailingBuilder = Widget Function(
  BuildContext context,
  GlassTabBarTrailingDetails details,
);

/// A tab bar's bottom accessory as it is built: where its glass is on its way
/// between its two places, and where its content stands.
///
/// See also:
///
///  * `GlassTabBar.accessoryBuilder` and `RawGlassTabBar.accessoryBuilder`,
///    which get them.
///  * `GlassTabBarAccessory`, the accessory drawn from them by default.
@immutable
final class const GlassTabBarAccessoryDetails({
  /// The accessory's glass, in the box the builder fills: above the bar,
  /// beside the minimized circle, or on its way; its opacity is how much of an
  /// accessory the app sets or takes away shows.
  required final ValueListenable<GlassFrame> frame,

  /// The place the glass heads for, in the same box: what stands on it is laid
  /// out there at once, and [frame] goes there after it.
  required final ValueListenable<Rect> place,

  /// Whether the accessory heads for its place above the bar or the one beside
  /// the circle.
  required final ValueListenable<GlassTabAccessoryPlacement> placement,

  /// The metrics the tab bar lays out by.
  required final GlassTabBarMetrics metrics,

  /// What stands on the accessory, such as a mini player.
  required final Widget child,
}) {
  /// Creates accessory slot details.
  this;
}

/// Builds the accessory of a tab bar, which fills the box it is given: what
/// the accessory stands on goes where [GlassTabBarAccessoryDetails.frame] says.
typedef GlassTabBarAccessoryBuilder = Widget Function(
  BuildContext context,
  GlassTabBarAccessoryDetails details,
);

/// The tabs of a tab bar and its trailing, as one group.
///
/// See also:
///
///  * `RawGlassTabBar.groupBuilder`, which gets them.
@immutable
final class const GlassTabBarGroupDetails({
  /// The tabs and the trailing, laid out.
  required final Widget child,

  /// Whether a trailing stands in [child], one on its way out included.
  required final bool hasTrailing,
}) {
  /// Describes a group.
  this;
}

/// Builds something around the tabs of a tab bar and its trailing, such as a
/// `GlassContainer` whose islands both are.
typedef GlassTabBarGroupBuilder = Widget Function(
  BuildContext context,
  GlassTabBarGroupDetails details,
);
