import 'dart:math' as math;
import 'dart:ui';

import 'package:apple_liquid_glass/src/motion/animation/animation.dart';
import 'package:apple_liquid_glass/src/motion/animation/converter.dart';
import 'package:apple_liquid_glass/src/motion/animation/part.dart';
import 'package:apple_liquid_glass/src/motion/animation/rest.dart';
import 'package:apple_liquid_glass/src/motion/animation/value.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Alignment;

/// The animations of a rect, per axis: the center on one, the width and the
/// height on their own (a pulse that swells one axis, a height that settles
/// as it is measured).
///
/// Each is any [MotionAnimation]. A curve stacks on what its axis
/// already runs, curves or a spring, whatever its [TimingCurve.additive], as
/// UIKit's layer geometry does. An axis may wait a delay of its own before
/// it turns, as a morph whose center follows its size a frame later does.
///
/// See also:
///
///  * [MotionRect], the rect that moves on them.
///  * `MatchPolicy`, which flies a matched rect on them.
@immutable
final class const RectAnimation({
  /// The animation of the center.
  required final MotionAnimation center,
  final MotionAnimation? _width,
  final MotionAnimation? _height,

  /// The seconds the center waits before it turns, on top of a retarget's
  /// own delay.
  final double centerDelay = 0,

  /// The seconds the width waits before it turns, on top of a retarget's
  /// own delay.
  final double widthDelay = 0,

  /// The seconds the height waits before it turns, on top of a retarget's
  /// own delay.
  final double heightDelay = 0,
}) {
  /// Creates animations for the [center], the [width] and the [height]; an
  /// axis without one moves on the center's.
  this;

  /// One [animation] for every axis.
  const RectAnimation.all(MotionAnimation animation) : this(center: animation);

  /// The animation of the width.
  MotionAnimation get width => _width ?? center;

  /// The animation of the height.
  MotionAnimation get height => _height ?? center;

  @override
  bool operator ==(Object other) =>
      other is RectAnimation &&
      other.center == center &&
      other.width == width &&
      other.height == height &&
      other.centerDelay == centerDelay &&
      other.widthDelay == widthDelay &&
      other.heightDelay == heightDelay;

  @override
  int get hashCode =>
      Object.hash(center, width, height, centerDelay, widthDelay, heightDelay);

  @override
  String toString() {
    final delays = centerDelay == 0 && widthDelay == 0 && heightDelay == 0
        ? ''
        : ', delays: $centerDelay, $widthDelay, $heightDelay';
    return width == center && height == center && delays.isEmpty
        ? 'RectAnimation.all($center)'
        : 'RectAnimation(center: $center, width: $width, height: $height'
              '$delays)';
  }
}

/// How fast a rect moves, per second: its [center] and its [size], each
/// axis on its own.
///
/// See also:
///
///  * [MotionRect.velocityAt], how fast a moving rect moves.
///  * `SourceGeometry.velocity`, how fast a matched identity moves where it
///    is presented.
@immutable
final class const RectVelocity({
  /// How fast the center moves, in logical pixels per second.
  final Offset center = Offset.zero,

  /// How fast the width and the height change, in logical pixels per
  /// second.
  final Size size = Size.zero,
}) {
  /// Creates the velocity of a rect whose [center] moves and whose [size]
  /// changes.
  this;

  /// A rect that stands still.
  static const RectVelocity zero = RectVelocity();

  @override
  bool operator ==(Object other) =>
      other is RectVelocity && other.center == center && other.size == size;

  @override
  int get hashCode => Object.hash(center, size);

  @override
  String toString() => 'RectVelocity(center: $center, size: $size)';
}

/// A rect on a [RectAnimation]: its center, width and height each on their
/// own animation.
///
/// With one spring for all three it moves as a `MotionValue<Rect>` would.
///
/// ```dart
/// final class FrameMotion extends Motion {
///   late final frame = own(
///     MotionRect(Rect.zero, animation: .all(Spring.snappy)),
///   );
///
///   void moveTo(double t, Rect measured) => frame.retarget(t, measured);
/// }
/// ```
///
/// See also:
///
///  * [RectAnimation], its animations.
///  * [MotionValue], which moves a [Rect] on one spring.
///  * [RectVelocity], how fast it moves.
final class MotionRect(
  Rect value, {

  /// The animation a retarget without its own moves on, or null when every
  /// retarget names its own.
  final RectAnimation? animation,
  ValueGetter<double>? restDistance,
}) extends MotionPart {
  /// Creates a rect resting at [value].
  ///
  /// [restDistance] answers how far its center, width and height may still
  /// swing before the rect counts as at rest, asked each time rest is;
  /// [MotionRest.length] when it is null.
  this
    : _rest = restDistance,
      _center = MotionValue<Offset>(value.center),
      _width = MotionValue<double>(
        value.width,
        converter: MotionConverter.length,
      ),
      _height = MotionValue<double>(
        value.height,
        converter: MotionConverter.length,
      );

  final ValueGetter<double>? _rest;

  final MotionValue<Offset> _center;
  final MotionValue<double> _width;
  final MotionValue<double> _height;

  @override
  Iterable<MotionPart> get subparts => [_center, _width, _height];

  /// Where the rect is heading.
  Rect get target => Rect.fromCenter(
    center: _center.target,
    width: _width.target,
    height: _height.target,
  );

  /// Sends the rect toward [to] from its state at [t], on [animation] when
  /// given and otherwise on the rect's own, at `t + delay` and each axis
  /// after its own [RectAnimation] delay; a rect without an animation of its
  /// own asserts that [animation] is given.
  ///
  /// A [TimingCurve] moves it as a UIView animation of a duration moves a
  /// layer's frame, stacking on the curves it already runs. With [tracking],
  /// an axis on a [Spring] moves on its [Spring.trackingSpring], as
  /// [MotionValue.retarget] moves a value that follows a finger.
  void retarget(
    double t,
    Rect to, {
    RectAnimation? animation,
    double delay = 0,
    bool tracking = false,
  }) {
    assert(
      animation != null || this.animation != null,
      'MotionRect.retarget names no animation and the rect has none of its '
      'own: pass one, or give the rect one when it is made.',
    );
    final a = (animation ?? this.animation)!;
    _move(
      _center,
      t,
      to.center,
      a.center,
      delay + a.centerDelay,
      tracking: tracking,
    );
    _move(
      _width,
      t,
      to.width,
      a.width,
      delay + a.widthDelay,
      tracking: tracking,
    );
    _move(
      _height,
      t,
      to.height,
      a.height,
      delay + a.heightDelay,
      tracking: tracking,
    );
    changed();
  }

  static void _move<T extends Object>(
    MotionValue<T> value,
    double t,
    T to,
    MotionAnimation animation,
    double delay, {
    required bool tracking,
  }) {
    if (tracking && animation is Spring) {
      value.retarget(t, to, spring: animation, tracking: true, delay: delay);
    } else {
      value.animate(t, to, animation: _stacked(animation), delay: delay);
    }
  }

  static MotionAnimation _stacked(MotionAnimation animation) =>
      switch (animation) {
        TimingCurve(additive: false) && final curve => curve.copyWith(
          additive: true,
        ),
        _ => animation,
      };

  /// Moves the rect's whole course at once by the change from [from] to
  /// [to], each axis as [MotionValue.shift] moves a value: where it is,
  /// where it heads and the curves it runs, keeping its velocity and the
  /// time it has left.
  void shift(Rect from, Rect to) {
    _center.shift(from.center, to.center);
    _width.shift(from.width, to.width);
    _height.shift(from.height, to.height);
    changed();
  }

  /// Moves the rect's whole course at [t] with a box that got another size
  /// while the rect was on its way there, as in a window that gets narrower:
  /// it heads for [to], as far from it as it was from [from] ([shift]),
  /// keeping its velocity and the time it has left.
  ///
  /// A width or a height on its way up gets no smaller for it. Where that
  /// distance would leave it smaller than it is drawn, or below zero, it goes
  /// on from the size it has, and each edge has as much less of its way to go
  /// as the size has; a way both edges go together stays as it is.
  //
  // NEAR: iOS was measured for a sheet on its way in a window that gets
  // narrower, which stays as far from its place in points, and has no size to
  // run out of.
  void refit(double t, Rect from, Rect to) {
    final narrower = to.width < from.width;
    final lower = to.height < from.height;
    final drawn = narrower || lower ? valueAt(t).size : Size.zero;
    _center.shift(from.center, to.center);
    _width.shift(from.width, to.width);
    _height.shift(from.height, to.height);
    final way = narrower || lower
        ? _center.valueAt(t) - _center.target
        : Offset.zero;
    final across = narrower ? _leftOf(_width, t, drawn.width) : 1.0;
    final down = lower ? _leftOf(_height, t, drawn.height) : 1.0;
    if (across != 1 || down != 1) {
      _center.shorten([
        _centerLeft(way.dx, _width.target - _width.valueAt(t), across),
        _centerLeft(way.dy, _height.target - _height.valueAt(t), down),
      ]);
      _width.shorten([across]);
      _height.shorten([down]);
    }
    changed();
  }

  // The part of its way that [length] has left to go where it starts no
  // smaller than it was [drawn], or than it ends.
  static double _leftOf(MotionValue<double> length, double t, double drawn) {
    final end = length.target;
    final least = math.min(drawn, end);
    final now = length.valueAt(t);
    return now < least ? (end - least) / (end - now) : 1;
  }

  // The part of its [way] that the center has left to go between two edges that
  // are to get [growth] further apart and have [left] of that: all it goes with
  // both of them, and [left] of the rest.
  static double _centerLeft(double way, double growth, double left) {
    if (left == 1) return 1;
    if (way == 0) return left;
    final together = math.max(0, way.abs() - growth / 2) / way.abs();
    return together + left * (1 - together);
  }

  /// Puts the rect at [value] with [velocity] (none when null) at [t],
  /// keeping its target, as `MotionValue.setPresentation` puts a value. An
  /// axis that ran a curve goes on from there on its last spring.
  void setPresentation(double t, Rect value, {RectVelocity? velocity}) {
    final v = velocity ?? RectVelocity.zero;
    _center.setPresentation(t, value.center, velocity: v.center);
    _width.setPresentation(t, value.width, velocity: v.size.width);
    _height.setPresentation(t, value.height, velocity: v.size.height);
    changed();
  }

  /// Gives the rect [velocity] at [t], keeping where it is and where it
  /// heads. A curve started after it adds to the course that speed gives.
  void setVelocity(double t, RectVelocity velocity) {
    _center.setVelocity(t, velocity.center);
    _width.setVelocity(t, velocity.size.width);
    _height.setVelocity(t, velocity.size.height);
    changed();
  }

  /// How fast the rect moves at [t].
  RectVelocity velocityAt(double t) => RectVelocity(
    center: _center.velocityAt(t),
    size: Size(_width.velocityAt(t), _height.velocityAt(t)),
  );

  void _heard() => changed();

  /// Puts the rect at rest on [value] at [t].
  void snap(double t, Rect value) {
    _center.snap(t, value.center);
    _width.snap(t, value.width);
    _height.snap(t, value.height);
    changed();
  }

  /// The rect at [t].
  Rect valueAt(double t) => Rect.fromCenter(
    center: _center.valueAt(t),
    width: _width.valueAt(t),
    height: _height.valueAt(t),
  );

  /// A bound on how far any edge still swings from the target from [t] on.
  double reach(double t) => math.max(
    _center.reach(t),
    math.max(_width.reach(t), _height.reach(t)) / 2,
  );

  @override
  double? restTime([double? tolerance]) {
    final within = tolerance ?? _rest?.call();
    final c = _center.restTime(within);
    final w = _width.restTime(within);
    final h = _height.restTime(within);
    if (c == null || w == null || h == null) return null;
    return math.max(c, math.max(w, h));
  }

  @override
  bool restsAt(double t, [double? tolerance]) {
    final within = tolerance ?? _rest?.call();
    return _center.restsAt(t, within) &&
        _width.restsAt(t, within) &&
        _height.restsAt(t, within);
  }

  @override
  void restFrom(double t) {
    _center.restFrom(t);
    _width.restFrom(t);
    _height.restFrom(t);
  }

  @override
  double? dueAfter(double t) {
    final c = _center.dueAfter(t);
    final w = _width.dueAfter(t);
    final h = _height.dueAfter(t);
    double? due;
    if (c != null) due = c;
    if (w != null && (due == null || w < due)) due = w;
    if (h != null && (due == null || h < due)) due = h;
    return due;
  }
}

/// What a layout asks of the rects of its items.
@internal
extension MotionRectCourse on MotionRect {
  /// Goes from [t] on with [edge] of [other], as an item beside it that heads
  /// for [to] as [other] heads for its target: a [MotionRect] that rests, whose
  /// size stays as it is. With a [share] it has that part of the way to go.
  void goAlong(
    double t,
    MotionRect other, {
    required Rect to,
    required Alignment edge,
    double share = 1,
  }) {
    _center.goAlong(
      other._center,
      by: (other.target.center, to.center),
      share: share,
    );
    // The edge of one that changes its size is on a way of its own.
    final grown = Offset(
      edge.x * (other._width.valueAt(t) - other._width.target) / 2,
      edge.y * (other._height.valueAt(t) - other._height.target) / 2,
    );
    final speed = other.velocityAt(t).size;
    final growing = Offset(edge.x * speed.width / 2, edge.y * speed.height / 2);
    if (!_center.isOnCurves && (grown != Offset.zero || growing != .zero)) {
      _center.setPresentation(
        t,
        _center.valueAt(t) + grown * share,
        velocity: _center.velocityAt(t) + growing * share,
      );
    }
    _heard();
  }

  /// Turns toward [to] from its state at [t], on the springs it moves on.
  void aim(double t, Rect to) {
    _center.retarget(t, to.center);
    _width.retarget(t, to.width);
    _height.retarget(t, to.height);
    _heard();
  }
}
