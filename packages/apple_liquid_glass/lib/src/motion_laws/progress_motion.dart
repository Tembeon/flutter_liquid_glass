import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion_laws/followed.dart';

/// UIKit's progress view as its progress changes: an animated change moves at
/// one bar a second, [fraction] travelling linearly for as many seconds as the
/// progress changes, and at least [fadeDuration] when the fill appears or
/// leaves, its [opacity] ramping on the same clock.
///
/// Each change is additive, as Core Animation's are: the new value at once with
/// an offset from the old one running to 0, so changes that overlap sum.
///
/// Measured on the iOS 27 simulator and an iPhone 16 Pro, frame for frame
/// (progress-view passport, "Spec" and "Device"). NEAR: a fill that takes
/// minutes ([run]) grows a third of a point at a time, one pixel of an
/// iPhone's screen, where iOS draws every frame.
///
/// See also:
///
///  * `GlassProgressView`, the widget that runs it.
final class ProgressMotion({
  required final double _progress,
  super.clock,
}) extends Motion {
  /// Creates the motion standing at `progress` on [clock].
  this;

  static const double _step = 1 / 3;

  /// How far the fill travels from an empty bar to a full one, in logical
  /// pixels: how often a slow fill shows a step.
  ///
  /// Until the bar tells it, about a screen's length.
  double get travel => followed(_travel);
  double _travel = 1000;
  set travel(double value) {
    if (value == _travel) return;
    _travel = value;
    changed();
  }

  /// The shortest change that shows or hides the fill, in seconds.
  static const double fadeDuration = 0.2;

  /// The fraction of the bar the fill covers.
  double get fraction => _fraction.valueAt(now);
  late final _fraction = own(
    MotionValue<double>(
      _progress,
      restDistance: () => _step / math.max(1, travel),
    ),
  );

  /// The fill's opacity: 0 while the progress is 0.
  double get opacity => _opacity.valueAt(now);
  late final _opacity = own(
    MotionValue<double>(
      _progress > 0 ? 1 : 0,
      converter: MotionConverter.opacity,
    ),
  );

  // When the run under way ends.
  double _runEnd = double.negativeInfinity;

  /// Changes the progress to [progress], moving there when [animated] and
  /// standing there at once otherwise.
  ///
  /// A [run] under way ends where it stands.
  void set(double progress, {required bool animated}) {
    final t = clock.now;
    advance(t);
    if (t < _runEnd) {
      _fraction.snap(t, _fraction.valueAt(t));
      _opacity.snap(t, _opacity.valueAt(t));
    }
    _runEnd = double.negativeInfinity;
    final from = _fraction.target;
    final seen = progress > 0 ? 1.0 : 0.0;
    final fades = _opacity.target != seen;
    if (!animated) {
      if (progress == from && !fades && isSettled) return;
      _fraction.snap(t, progress);
      _opacity.snap(t, seen);
      return;
    }
    if (progress == from && !fades) return;
    final seconds = (progress - from).abs();
    final curve = TimingCurve.linear(
      duration: fades ? math.max(seconds, fadeDuration) : seconds,
      additive: true,
    );
    _fraction.animate(t, progress, animation: curve);
    if (fades) _opacity.animate(t, seen, animation: curve);
  }

  /// Runs the progress from [from] to [to] at a constant speed over
  /// [seconds] from time [t], as a progress over a time interval does; the
  /// fill fades in over [fadeDuration] as it leaves 0 and out as it reaches
  /// it.
  void run(double t, double from, double to, double seconds) {
    advance(t);
    _fraction.snap(t, from);
    _opacity.snap(t, from > 0 ? 1 : 0);
    _runEnd = t + seconds;
    if (seconds <= 0) {
      _fraction.snap(t, to);
      _opacity.snap(t, to > 0 ? 1 : 0);
      return;
    }
    _fraction.animate(t, to, animation: TimingCurve.linear(duration: seconds));
    final fade = math.min(fadeDuration, seconds);
    if (from <= 0 && to > 0) {
      _opacity.animate(t, 1, animation: TimingCurve.linear(duration: fade));
    } else if (from > 0 && to <= 0) {
      _opacity.animate(
        t,
        0,
        animation: TimingCurve.linear(duration: fade),
        delay: seconds - fade,
      );
    }
  }
}
