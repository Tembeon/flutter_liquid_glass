import 'package:apple_liquid_glass/src/kinesis/motion/animation.dart';
import 'package:apple_liquid_glass/src/kinesis/motion/motion.dart';
import 'package:apple_liquid_glass/src/kinesis/motion/rect.dart';
import 'package:apple_liquid_glass/src/kinesis/motion/rest.dart';
import 'package:apple_liquid_glass/src/kinesis/motion/source_geometry.dart';
import 'package:apple_liquid_glass/src/kinesis/motion/value.dart';
import 'package:flutter/painting.dart';
import 'package:meta/meta.dart';

/// How a matched identity's geometry moves when its owner changes: the
/// springs its rect and corners fly on.
///
/// SwiftUI: the animation of the transaction a `matchedGeometryEffect`
/// changes in. Flutter: a `Hero`'s `createRectTween`.
///
/// A change made inside `withSpring` flies on that spring instead, and one
/// made inside `withoutAnimation` cuts.
///
/// Under Reduce Motion a flight takes each spring's reduced form
/// ([Spring.reduced]), as a `MotionValue` does, and flies on the spring
/// itself where it has none; a center spring whose reduced form is
/// [Spring.immediate] cuts:
///
/// ```dart
/// const MatchPolicy(
///   springs: .all(Spring(reduced: Spring.immediate)),
/// )
/// ```
///
/// See also:
///
///  * `Matched`, the widget whose flights it shapes.
///  * [RectSprings], the springs of the rect.
@immutable
final class const MatchPolicy({
  /// The springs of the flight's center, width and height.
  final RectSprings springs = const RectSprings.all(Spring.smooth),
}) {
  /// Flies on [springs], [Spring.smooth] on every axis by default; the corners
  /// move on the center's spring.
  this;

  @override
  bool operator ==(Object other) =>
      other is MatchPolicy && other.springs == springs;

  @override
  int get hashCode => springs.hashCode;
}

/// The flight of one matched identity from the geometry it was presented
/// at to its new owner's, in the space its entry flies it in: a rect on
/// springs per axis and its four corners on the center's.
@internal
final class MatchFlight(final SourceGeometry _from, {super.clock})
    extends Motion {
  /// Starts a flight at `from`, moving at its velocity.
  this;

  late final MotionRect _rect = own(_launched());

  MotionRect _launched() {
    final rect = MotionRect(
      _from.rect,
      springs: const RectSprings.all(Spring.smooth),
    );
    if (_from.velocity != RectVelocity.zero) {
      rect.setVelocity(clock.now, _from.velocity);
    }
    return rect;
  }

  late final MotionValue<BorderRadius> _corners = own(
    MotionValue<BorderRadius>(
      _from.borderRadius,
      restDistance: () => MotionRest.length,
    ),
  );

  /// Flies from where the flight is at [t], keeping its velocity, to [to]
  /// on [springs], keeping its course for [delay] seconds first.
  void fly(
    double t,
    SourceGeometry to,
    RectSprings springs, {
    double delay = 0,
  }) {
    _rect.retarget(t, to.rect, springs: springs, delay: delay);
    _corners.retarget(t, to.borderRadius, spring: springs.center, delay: delay);
  }

  /// Where the flight's rect is headed.
  Rect get target => _rect.target;

  /// Where the flight is at [t], and how fast it moves there.
  SourceGeometry geometryAt(double t) => SourceGeometry(
    rect: _rect.valueAt(t),
    borderRadius: _corners.valueAt(t),
    velocity: _rect.velocityAt(t),
  );
}

/// The cross-fade of one matched identity from its previous owner to its
/// new one under Prefer Cross-Fade Transitions: a progress from 0 to 1.
@internal
final class MatchFade({super.clock}) extends Motion {
  /// Starts a fade at 0.
  this;

  late final MotionValue<double> _progress = own(
    MotionValue<double>(0, restDistance: () => MotionRest.opacity),
  );

  /// Fades in from [t] on [spring].
  void start(double t, Spring spring) =>
      _progress.retarget(t, 1, spring: spring);

  /// How far the new owner has faded in at [t], 0 to 1.
  double progressAt(double t) => _progress.valueAt(t).clamp(0.0, 1.0);
}
