import 'dart:ui';

import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:meta/meta.dart';

/// The springs of UIKit's zoom transition (`preferredTransition = .zoom`),
/// one spec for a pushed page and a presentation alike.
///
/// From UIKit's tuning (navigation-pages passport, "Spec - push zoom";
/// sheets passport, "Spec - zoom from a source").
@internal
abstract final class ZoomTuning() {
  /// The zoom in's spring: critically damped, 0.34 s.
  static const Spring zoomIn = Spring.response(0.34);

  /// The zoom out's spring.
  static const Spring zoomOut = Spring.response(0.34, dampingRatio: 0.92);

  /// The spring the container's center travels on into the source after a
  /// drag let it go.
  static const Spring interactivePosition = Spring.response(
    0.45,
    dampingRatio: 0.82,
  );

  /// The spring the container's size travels on into the source after a drag
  /// let it go.
  static const Spring interactiveTransform = Spring.response(
    0.42,
    dampingRatio: 0.8,
  );

  /// The spring a presentation's content and the source's look crossfade on,
  /// both ways.
  ///
  /// Fitted to device films (sheets passport, "Spec - zoom from a source").
  static const Spring crossfade = Spring.response(0.154);

  /// How long after a zoom in starts its crossfade starts, in seconds.
  ///
  /// Fitted to device films (sheets passport, "Spec - zoom from a source").
  static const double crossfadeDelay = 0.045;
}

/// The frame law of a zoom out of a source: how far the container has come
/// from the source toward what it zooms into, and how its corners and its
/// content follow it there.
@internal
abstract final class ZoomFrame() {
  /// How far [frame] has come from [source] toward [target]: the mean of its
  /// width's and its height's share, 0 at the source and 1 at the target.
  static double reach(Rect frame, Size source, Size target) {
    double share(double v, double a, double b) =>
        (b - a).abs() < 1e-6 ? 1 : ((v - a) / (b - a)).clamp(0.0, 1.0);
    return (share(frame.width, source.width, target.width) +
            share(frame.height, source.height, target.height)) /
        2;
  }

  /// The container's corner radius at [reach], from the source's [from] to
  /// [to].
  static double radius(double from, double to, double reach) =>
      lerpDouble(from, to, reach)!;

  /// Where content of [size] is drawn in [frame], as a uniform scale and the
  /// shift of its top left: laid out at its own size and scaled by the
  /// frame's width over its own, from the frame's top.
  static (double, Offset) placement(Rect frame, Size size) =>
      size.width <= 0 || size.height <= 0
      ? (1, Offset.zero)
      : (frame.width / size.width, Offset.zero);
}
