import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// How a layout that moves something, with no change to account for it, takes
/// it along: at [speed] in the frame at [at].
///
/// Nothing tells a layout that animates by itself from changes in one frame
/// after another, where what an app shows brings about the next once it is laid
/// out. So nobody has to: the first step of a layout slides, on a spring of
/// yours, and from the second on you go along with it as fast as you can pick
/// speed up, and slide the rest of the way. Beside a layout that animates you
/// hardly trail it, and a change never puts you into your new place at once.
///
/// Ask it once a frame in which layout took a step, and keep what it answers
/// for the next:
///
/// ```dart
/// final gone = _carry.along(to - from, t);
/// _carry = _carry.went(gone, t);
/// _place.shift(from, from + gone);
/// if (from + gone != to) _place.retarget(t, to);
/// ```
///
/// `MotionSize` goes along with its child by it, and the glass of a container
/// with the islands that layout moves.
///
/// See also:
///
///  * `MotionValue.shift`, which carries a value along whatever it is doing.
///  * `LayoutMotion`, which moves the children of a layout of yours.
@immutable
final class const LayoutCarry({
  /// The time of the last frame layout took a step in, in seconds, and before
  /// all time while it took none.
  final double at = double.negativeInfinity,

  /// How fast it took what it moves along in that frame, in points a second.
  final double speed = 0,
}) {
  /// Starts with nothing moved yet.
  this;

  // The speed taken up at once, and how long it takes to double one. No spring
  // gives them: what is on a spring trails what it follows by a time of its
  // own, by many steps however short they are. The first is a millimeter in a
  // frame, which reads as a motion that starts and not as a jump; the second is
  // as fast as an implicit animation over a phone's width speeds up past it
  // (`Curves.fastOutSlowIn`, 300 points in 300 ms). NEAR, ours: iOS has none to
  // measure, as a change with no animation cuts there.
  static const double _atOnce = 400;
  static const double _doubles = 1 / 60;

  // How long after a frame the next is still the one after it, however late:
  // where nothing moves none is drawn, and what layout moves after such a rest
  // is a change of its own. Longer than a frame an app drops, and shorter than
  // two things a person does.
  static const double _rests = 0.1;

  /// How far of a [step], which layout took since the last frame, to go along
  /// in the frame at [t], in points.
  double along(double step, double t) {
    final dt = t - at;
    if (dt > _rests) return 0;
    final speed = math.max(_atOnce, this.speed * math.pow(2, dt / _doubles));
    return math.min(step, speed * dt);
  }

  /// The carry once the frame at [t] went [distance] along.
  LayoutCarry went(double distance, double t) =>
      t > at ? LayoutCarry(at: t, speed: distance / (t - at)) : this;

  /// The carry once a change of its own, with an animation, moved the layout in
  /// the frame at [t]: one that animates meanwhile goes on after it.
  LayoutCarry past(double t) =>
      LayoutCarry(at: t, speed: t - at > _rests ? 0 : speed);

  @override
  bool operator ==(Object other) =>
      other is LayoutCarry && other.at == at && other.speed == speed;

  @override
  int get hashCode => Object.hash(at, speed);

  @override
  String toString() => 'LayoutCarry(at: $at, speed: $speed)';
}
