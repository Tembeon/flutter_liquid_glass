import 'package:apple_liquid_glass/foundation.dart';
import 'package:apple_liquid_glass/src/widgets/presentations/motion_style.dart';
import 'package:flutter/foundation.dart';

part 'package:apple_liquid_glass/src/widgets/navigation/page_style.style.g.dart';

/// The look of a page's way in and out: of a `GlassPageRoute` and a
/// `GlassPage`, a null field leaving it to the theme's style, then iOS's slide.
///
/// In a theme it reaches every page the app pushes that zooms out of no source:
///
/// ```dart
/// const GlassThemeData(
///   styles: [
///     GlassPageStyle(
///       motion: GlassPresentationMotionStyle(
///         transition: ContentTransition.blurReplace(),
///       ),
///     ),
///   ],
/// )
/// ```
///
/// See also:
///
///  * [GlassPresentationMotionStyle], what it holds.
///  * `GlassZoomSource`, a page that grows out of a widget.
@immutable
final class const GlassPageStyle({
  /// How the page comes and goes in place of iOS's slide.
  ///
  /// With a [GlassPresentationMotionStyle.transition] the page wears the pose
  /// of incoming content and the page below, at the same progress, the pose of
  /// outgoing content, as two contents change places: a slide moves both, a
  /// fade fades one into the other. The page below is not dimmed, and both are
  /// cut to the corners of a card while they move, as `GlassPageRoute` says of
  /// its own.
  ///
  /// A finger still takes the page back from the edge or anywhere on it, and
  /// Android's back gesture too: the page goes back along the transition as far
  /// as the finger has crossed the page, and is let go on iOS's spring. Under
  /// Reduce Motion the pages cross-fade.
  final GlassPresentationMotionStyle? motion,
}) extends GlassStyle<GlassPageStyle> with _$GlassPageStyle {
  /// Creates a style.
  this;
}
