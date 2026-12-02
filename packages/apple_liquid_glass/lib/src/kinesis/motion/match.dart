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
/// A change made inside `withSpring` flies on that spring instead, and
/// one made inside `withoutAnimation` cuts; under Reduce Motion each spring
/// gives way to its reduced form.
@immutable
final class MatchPolicy {
  /// Flies on [springs], [Spring.smooth] on every axis by default; the
  /// corners move on the center's spring.
  const MatchPolicy({this.springs = const RectSprings.all(Spring.smooth)});

  /// The springs of the flight's center, width and height.
  final RectSprings springs;

  @override
  bool operator ==(Object other) =>
      other is MatchPolicy && other.springs == springs;

  @override
  int get hashCode => springs.hashCode;
}

/// The flight of one matched identity from the geometry it was presented
/// at to its new owner's, in global coordinates: a rect on springs per
/// axis and its four corners on the center's.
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
  /// on [springs].
  void fly(double t, SourceGeometry to, RectSprings springs) {
    _rect.retarget(t, to.rect, springs: springs);
    _corners.retarget(t, to.borderRadius, spring: springs.center);
  }

  /// Where the flight's rect is headed.
  Rect get target => _rect.target;

  /// Where the flight is at [t].
  SourceGeometry geometryAt(double t) => SourceGeometry(
    rect: _rect.valueAt(t),
    borderRadius: _corners.valueAt(t),
  );
}
