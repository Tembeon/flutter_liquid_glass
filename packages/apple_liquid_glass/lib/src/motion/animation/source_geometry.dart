import 'package:apple_liquid_glass/src/motion/animation/motion.dart';
import 'package:apple_liquid_glass/src/motion/animation/rect.dart';
import 'package:flutter/painting.dart';
import 'package:meta/meta.dart';

/// A place on screen and how it moves: where a presentation grows from,
/// where a matched identity is presented.
///
/// See also:
///
///  * [Sourced], a motion that is told the geometry.
///  * `MotionSource`, which says where the source is.
///  * `MatchMembership.presented`, where a matched identity is.
@immutable
final class const SourceGeometry({
  /// The bounds, in global coordinates unless a reader says otherwise.
  required final Rect rect,

  /// The corners.
  final BorderRadius borderRadius = BorderRadius.zero,

  /// How fast [rect] moves, in its coordinates: a matched identity's
  /// flight carries its velocity here, and a place at rest none.
  final RectVelocity velocity = RectVelocity.zero,

  /// The [laidOutSize], given where [rect] shows it at another size.
  final Size? _laidOutSize,

  /// How much of the place shows, from 0 to 1: less than 1 in what fades, such
  /// as a page on its way out.
  final double opacity = 1,

  /// How far the scroll views around the place have scrolled their content, in
  /// the coordinates of [rect]: of two places in a row, as much of the way
  /// between them as this changed by the other way was a scroll, and layout
  /// moved the place the rest.
  final Offset scrolled = Offset.zero,
}) {
  /// Creates the geometry of [rect] with [borderRadius], moving at
  /// [velocity].
  this;

  /// The size the place is laid out at, which a page that recedes or a control
  /// pressed under a finger shows it larger or smaller than: its content keeps
  /// the line breaks of this size where [rect] is another.
  Size get laidOutSize => _laidOutSize ?? rect.size;

  /// This geometry moved by [offset]: its [rect] shifted, the rest as
  /// it is.
  SourceGeometry shift(Offset offset) => offset == Offset.zero
      ? this
      : SourceGeometry(
          rect: rect.shift(offset),
          borderRadius: borderRadius,
          velocity: velocity,
          laidOutSize: _laidOutSize,
          opacity: opacity,
          scrolled: scrolled,
        );

  @override
  bool operator ==(Object other) =>
      other is SourceGeometry &&
      other.rect == rect &&
      other.borderRadius == borderRadius &&
      other.velocity == velocity &&
      other.laidOutSize == laidOutSize &&
      other.opacity == opacity &&
      other.scrolled == scrolled;

  @override
  int get hashCode =>
      Object.hash(rect, borderRadius, velocity, laidOutSize, opacity, scrolled);

  @override
  String toString() =>
      'SourceGeometry($rect, $borderRadius, $velocity, laid out at '
      '$laidOutSize, opacity $opacity, scrolled $scrolled)';
}

/// A motion that grows out of a source and back into it: the shell tells
/// it where the source is when it commits and in every frame's resolve
/// phase after that, before paint.
///
/// See also:
///
///  * [SourceGeometry], what it is told.
///  * `Presented`, what a shell needs from the motion it presents.
base mixin Sourced on Motion {
  /// The source is at [geometry] at time [t]; null once nothing shows it
  /// (its widget went away), and the motion decides how to end without it.
  void sourceMoved(double t, SourceGeometry? geometry);
}
