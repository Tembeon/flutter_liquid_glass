import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/surfaces.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Builds the body of a capsule of a bar from [details]; it runs when the
/// capsule comes or changes what it is, not as it moves.
typedef GlassBarCapsuleBuilder = Widget Function(
  BuildContext context,
  GlassBarCapsuleDetails details,
);

/// What a [GlassBarCapsuleBuilder] builds the body of a capsule from: what a
/// navigation bar or a toolbar draws under the items that stand together.
///
/// The bar keeps what a capsule does: it follows a swipe back, merges with its
/// neighbour, splits and changes its width between two pages, folds into the
/// overflow menu, lifts under a finger, and hands itself to a menu, a page or a
/// sheet that grows out of it. The builder draws the body at [frame], through
/// all of that, and nothing of the items.
///
/// What the builder returns is laid out in a box that holds the whole bar, or
/// in the look of the capsule that a page or a menu grows out of, and takes no
/// touches. So the body is where [frame] has it, never the box itself:
/// [GlassClip.live] cuts a widget to it, and a painter draws the path
/// [GlassBody.of] gives, its colors times [GlassFrame.opacity].
///
/// Capsules of glass run together where they come close. What an app draws in
/// their place does not: two bodies overlap as they come out of one another.
///
/// See also:
///
///  * `GlassNavigationBarStyle.capsuleBuilder` and
///    `GlassToolbarStyle.capsuleBuilder`, which get them.
///  * [GlassBarCapsule], the default body, a part a builder may keep.
///  * [GlassBarMetrics.capsuleCornerRadius], the corners of [frame].
@immutable
final class const GlassBarCapsuleDetails({
  /// The body now, in the box the builder's widget is laid out in: its place,
  /// its shape, the glow under a finger and how much of it shows.
  ///
  /// It moves each frame the capsule does, without a build.
  required final ValueListenable<GlassFrame> frame,

  /// The glass the bar draws the capsule of: the style's, tinted in the
  /// prominent color under a prominent item, and in the disabled one while that
  /// item is disabled.
  required final Glass glass,

  /// Whether the capsule holds a prominent item, which stands alone in it.
  final bool isProminent = false,

  /// Whether the capsule is the search field of a toolbar.
  final bool isSearchField = false,
}) {
  /// Describes a capsule.
  this;
}

/// The body of a bar's capsule, the default one and a part a
/// [GlassBarCapsuleBuilder] may keep: glass at [GlassBarCapsuleDetails.frame].
///
/// It fills the box it is given. Under a builder each capsule is glass of its
/// own, which runs together with no neighbour; a style with no builder keeps
/// the one glass of the bar.
///
/// See also:
///
///  * [GlassBarCapsuleDetails], what it draws.
class const GlassBarCapsule({
  /// The capsule it draws.
  required final GlassBarCapsuleDetails details,
  super.key,
}) extends StatelessWidget {
  /// Creates the default body for [details].
  this;

  @override
  Widget build(BuildContext context) => GlassSurface.live(
    frame: details.frame,
    glass: details.glass,
    child: const SizedBox.expand(),
  );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<Glass>('glass', details.glass))
      ..add(
        FlagProperty(
          'isProminent',
          value: details.isProminent,
          ifTrue: 'prominent',
        ),
      )
      ..add(
        FlagProperty(
          'isSearchField',
          value: details.isSearchField,
          ifTrue: 'search field',
        ),
      );
  }
}

/// Builds the background of a bar from [details]; it runs when the bar builds,
/// not as the page scrolls.
typedef GlassBarBackgroundBuilder = Widget Function(
  BuildContext context,
  GlassBarBackgroundDetails details,
);

/// What a [GlassBarBackgroundBuilder] builds the background of a navigation bar
/// or a toolbar from: what lies under the whole bar, over the page's content.
///
/// The builder's widget fills the box it is given, which is as wide as the page
/// and reaches from the page's edge to the bar's far side, the system's bar
/// among it: of a navigation bar to the foot of its row or of the large title
/// and the search field under it, up as the content scrolls them away; of a
/// toolbar to 10 points above its capsules, or above its search field while
/// that stands over the keyboard. The box goes with its page on a push and a
/// swipe back, under the capsules, which the pages share. It lays out again as
/// it changes its height, without a build.
///
/// The background takes the touches the bar does not, so none reach the content
/// under it.
///
/// See also:
///
///  * `GlassNavigationBarStyle.backgroundBuilder` and
///    `GlassToolbarStyle.backgroundBuilder`, which get them.
///  * [GlassBarBackground], the default background, a part a builder may keep.
@immutable
final class const GlassBarBackgroundDetails({
  /// The edge of the page the bar stands at: [AxisDirection.up] for a
  /// navigation bar and [AxisDirection.down] for a toolbar.
  required final AxisDirection edge,

  /// The style's background color, resolved in the bar's look, or null where
  /// it has none.
  required final Color? color,

  /// How far the page's content is under the bar, from 0, where it ends short
  /// of it, to 1: it moves on a short fade as the content passes the bar's far
  /// side, as the scroll edge effect does.
  ///
  /// It is 0 where the bar follows no scroll view.
  required final ValueListenable<double> scrolledUnder,
}) {
  /// Describes a background.
  this;
}

/// The background of a bar, the default one and a part a
/// [GlassBarBackgroundBuilder] may keep: [GlassBarBackgroundDetails.color] over
/// its box, or nothing where there is none.
///
/// See also:
///
///  * [GlassBarBackgroundDetails], what it draws.
class const GlassBarBackground({
  /// The background it draws.
  required final GlassBarBackgroundDetails details,
  super.key,
}) extends StatelessWidget {
  /// Creates the default background for [details].
  this;

  @override
  Widget build(BuildContext context) => switch (details.color) {
    final color? => ColoredBox(color: color, child: const SizedBox.expand()),
    null => const SizedBox.expand(),
  };

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(ColorProperty('color', details.color, defaultValue: null))
      ..add(EnumProperty<AxisDirection>('edge', details.edge));
  }
}
