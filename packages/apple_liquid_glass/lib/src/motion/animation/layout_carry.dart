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
/// Ask it as layout takes a step, and keep what it answers for the next:
///
/// ```dart
/// final gone = _carry.along(to - from, t);
/// _carry = _carry.went(gone, t);
/// _place.shift(from, from + gone);
/// if (from + gone != to) _place.retarget(t, to);
/// ```
///
/// A frame may lay out more than once: what it goes along with each step of one
/// frame adds up to no more than one would have gone.
///
/// `MotionSize` goes along with its child by it, and the glass of a container
/// with the islands that layout moves.
///
/// See also:
///
///  * `MotionValue.shift`, which carries a value along whatever it is doing.
///  * `LayoutMotion`, which moves the children of a layout of yours.
@immutable
final class const LayoutCarry._(
  /// The time of the last frame layout took a step in, in seconds, and before
  /// all time while it took none.
  final double at,

  /// How fast it took what it moves along in that frame, in points a second.
  final double speed,
  final ({double at, double speed})? _began,
  final double _gone,
) {
  /// Starts with nothing moved yet.
  const LayoutCarry({
    double at = double.negativeInfinity,
    double speed = 0,
  }) : this._(at, speed, null, 0);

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
    final (:began, :gone) = _frameAt(t);
    final dt = t - began.at;
    if (dt > _rests) return 0;
    final speed = math.max(_atOnce, began.speed * math.pow(2, dt / _doubles));
    return math.min(step, speed * dt - gone);
  }

  /// The carry once the frame at [t] went [distance] along, on top of what it
  /// went before; a negative one takes back as much.
  LayoutCarry went(double distance, double t) {
    final (:began, gone: before) = _frameAt(t);
    final gone = before + distance;
    return t > began.at
        ? LayoutCarry._(t, gone / (t - began.at), began, gone)
        : this;
  }

  /// The carry once a change of its own, with an animation, moved the layout in
  /// the frame at [t]: one that animates meanwhile goes on after it.
  LayoutCarry past(double t) {
    final (:began, gone: _) = _frameAt(t);
    return LayoutCarry(at: t, speed: t - began.at > _rests ? 0 : began.speed);
  }

  // Where the frame at [t] set off from, and how far it has gone since.
  ({({double at, double speed}) began, double gone}) _frameAt(double t) =>
      switch (_began) {
        final began? when t == at => (began: began, gone: _gone),
        _ => (began: (at: at, speed: speed), gone: 0),
      };

  @override
  bool operator ==(Object other) =>
      other is LayoutCarry &&
      other.at == at &&
      other.speed == speed &&
      other._began == _began &&
      other._gone == _gone;

  @override
  int get hashCode => Object.hash(at, speed, _began, _gone);

  @override
  String toString() => 'LayoutCarry(at: $at, speed: $speed)';
}
