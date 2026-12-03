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
/// A change made inside `withSpring` flies on that spring instead, in its
/// reduced form under Reduce Motion, and one made inside
/// `withoutAnimation` cuts.
///
/// See also:
///
///  * `Matched`, the widget whose flights it shapes.
///  * [RectSprings], the springs of the rect.
@immutable
final class MatchPolicy {
  /// Flies on [springs], [Spring.smooth] on every axis by default; the corners
  /// move on the center's spring.
  ///
  /// Under Reduce Motion it flies on [reducedSprings], and cuts without them.
  const MatchPolicy({
    this.springs = const RectSprings.all(Spring.smooth),
    this.reducedSprings,
  });

  /// The springs of the flight's center, width and height.
  final RectSprings springs;

  /// The springs a flight takes under Reduce Motion where the change has no
  /// animation of its own, or null to cut.
  final RectSprings? reducedSprings;

  @override
  bool operator ==(Object other) =>
      other is MatchPolicy &&
      other.springs == springs &&
      other.reducedSprings == reducedSprings;

  @override
  int get hashCode => Object.hash(springs, reducedSprings);
}

/// The flight of one matched identity from the geometry it was presented
/// at to its new owner's, in the space its entry flies it in: a rect on
/// springs per axis and its four corners on the center's.
@internal
final class MatchFlight extends Motion {
  /// Starts a flight at rest at `from`.
  MatchFlight(this._from, {super.clock});

  final SourceGeometry _from;

  late final MotionRect _rect = own(
    MotionRect(
      _from.rect,
      springs: const RectSprings.all(Spring.smooth),
    ),
  );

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

  /// Where the flight is at [t].
  SourceGeometry geometryAt(double t) => SourceGeometry(
    rect: _rect.valueAt(t),
    borderRadius: _corners.valueAt(t),
  );
}

/// The cross-fade of one matched identity from its previous owner to its
/// new one under Prefer Cross-Fade Transitions: a progress from 0 to 1.
@internal
final class MatchFade extends Motion {
  /// Starts a fade at 0.
  MatchFade({super.clock});

  late final MotionValue<double> _progress = own(
    MotionValue<double>(0, restDistance: () => MotionRest.opacity),
  );

  /// Fades in from [t] on [spring].
  void start(double t, Spring spring) =>
      _progress.retarget(t, 1, spring: spring);

  /// How far the new owner has faded in at [t], 0 to 1.
  double progressAt(double t) => _progress.valueAt(t).clamp(0.0, 1.0);
}
