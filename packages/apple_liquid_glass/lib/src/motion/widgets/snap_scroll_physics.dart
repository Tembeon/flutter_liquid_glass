import 'dart:math' as math;

import 'package:apple_liquid_glass/src/motion/animation/projection.dart';
import 'package:apple_liquid_glass/src/motion/animation/scroll_physics.dart';
import 'package:apple_liquid_glass/src/motion/widgets/wheel_scroll_physics.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/src/motion/animation/animation.dart'
    show MotionSimulation;
export 'package:apple_liquid_glass/src/motion/animation/scroll_physics.dart'
    show ScrollDeceleration, ScrollGlide, ScrollStep;

/// Scroll physics that let a scroll run out as any list does, and rest with an
/// item in its place: a week of days under a lens that stands still, a strip of
/// photos, a row of cards.
///
/// UIKit: `scrollViewWillEndDragging(_:withVelocity:targetContentOffset:)`,
/// with the target rounded to an item. SwiftUI: `scrollTargetBehavior` with
/// `viewAligned`. Flutter: [PageScrollPhysics], which turns one page at a
/// throw.
///
/// ```dart
/// ListView.builder(
///   scrollDirection: Axis.horizontal,
///   physics: const SnapScrollPhysics(extent: 56),
///   padding: EdgeInsets.symmetric(horizontal: (width - 56) / 2),
///   itemExtent: 56,
///   itemBuilder: (context, day) => DayLabel(day),
/// )
/// ```
///
/// A throw goes as far as it would in a list, a little further or less so that
/// it ends on an item, on the curve of a list's own glide ([ScrollGlide]). One
/// that is let go at rest goes to the nearer. So does a mouse wheel, but never
/// back to the item it leaves: a step of any length takes it to the next, and
/// steps close after each other to the one nearest to where they add up to
/// ([WheelScrollPhysics]). The ends of the content are places to rest too.
///
/// An item rests where the scroll offset is a whole number of [extent]s. With
/// the padding above that is the middle of the view, and with none its start.
///
/// See also:
///
///  * `GlassPageScrollPhysics`, which turns a page at a time.
///  * `MotionScrollPosed`, which gives an item the look of its place on the
///    way.
///  * [ScrollDeceleration.glide], the same for something that is no scroll
///    view.
class const SnapScrollPhysics({
  /// How far apart the items rest, in logical pixels: an item and the gap
  /// after it.
  required final double extent,

  /// How a throw slows down.
  final ScrollDeceleration deceleration = ScrollDeceleration.normal,
  super.parent,
}) extends ScrollPhysics with WheelScrollPhysics {
  /// Creates physics that rest every [extent].
  this
    : assert(
        extent > 0,
        'SnapScrollPhysics.extent is the points from one item to the next, '
        'above 0, not $extent.',
      );

  @override
  SnapScrollPhysics applyTo(ScrollPhysics? ancestor) => SnapScrollPhysics(
    extent: extent,
    deceleration: deceleration,
    parent: buildParent(ancestor),
  );

  @override
  bool get allowUserScrolling => parent?.allowUserScrolling ?? true;

  @override
  bool get allowImplicitScrolling => parent?.allowImplicitScrolling ?? true;

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    fingerMoves(position);
    return super.applyPhysicsToUserOffset(position, offset);
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    // Past an end the scroll view's own way home applies.
    if (position.outOfRange) {
      return super.createBallisticSimulation(position, velocity);
    }
    final ScrollMetrics(:pixels, :minScrollExtent, :maxScrollExtent) = position;
    final projection = Projection(lookahead: deceleration.projectionTime);
    final stop = stopFor(
      position,
      nearest: (offset) {
        final lands = projection
            .landing(offset, velocity)
            .clamp(minScrollExtent, maxScrollExtent);
        final item = (lands / extent).roundToDouble() * extent;
        // The end is as good a place as an item, where it is nearer.
        if (item > maxScrollExtent ||
            maxScrollExtent - lands < (item - lands).abs()) {
          return maxScrollExtent;
        }
        return math.max(item, minScrollExtent);
      },
      extent: extent,
    );
    if ((stop - pixels).abs() < toleranceFor(position).distance) return null;
    return _EndsAt(
      stop,
      deceleration.glide().simulate(pixels, stop, velocity),
    );
  }

  @override
  bool operator ==(Object other) =>
      other.runtimeType == runtimeType &&
      other is SnapScrollPhysics &&
      other.extent == extent &&
      other.deceleration == deceleration &&
      other.parent == parent;

  @override
  int get hashCode => Object.hash(runtimeType, extent, deceleration, parent);

  @override
  String toString() => switch (parent) {
    null => 'SnapScrollPhysics($extent)',
    final parent => 'SnapScrollPhysics($extent) -> $parent',
  };
}

// A scroll view stays where the last frame of a simulation puts it, and a glide
// is done a little before its stop.
class _EndsAt(final double stop, final Simulation glide) extends Simulation {
  this : super(tolerance: glide.tolerance);

  @override
  double x(double time) => glide.isDone(time) ? stop : glide.x(time);

  @override
  double dx(double time) => glide.isDone(time) ? 0 : glide.dx(time);

  @override
  bool isDone(double time) => glide.isDone(time);
}
