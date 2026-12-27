import 'dart:math' as math;
import 'dart:typed_data';

import 'package:meta/meta.dart';

/// Puts frame times on the display's frame grid.
///
/// A frame's time is the vsync time stamp, which jitters by tens of
/// microseconds around the display's period. A motion that computes its
/// coming frames ahead needs those frames' times exactly; on the grid they
/// are.
///
/// A grid starts at a frame and is spaced by the median step of the last
/// steady frames (steps from [shortestStep] to [longestStep]), fixed for
/// the grid's life; it
/// carries over to the next grid until new steps replace it, so a motion
/// after a pause predicts from its first frame. Before the first three steady
/// steps it is spaced by the display's own period, so the first motion of all
/// predicts from its first frame too. [snap] moves a time to the
/// nearest node within [reach], so a dropped frame lands on a node a
/// multiple of the period later; otherwise (a pause, a changed or variable
/// rate, a drift, a test's arbitrary pump) the time stays as it is and
/// starts a new grid.
///
/// Fidelity: NEAR. A frame is sampled up to [reach] (1 ms) from its vsync
/// time stamp, typically tens of microseconds, and shown at the same vsync.
@internal
class FrameGrid({
  /// The period in seconds a display says it draws at.
  required final double Function() _displayPeriod,
}) {
  /// How far, in seconds, a time may move onto the grid.
  static const double reach = 0.001;

  /// How far, in seconds, a time may move onto a grid no frame has confirmed
  /// yet: as far as the time stamps of a display's frames jitter. A step
  /// farther off is another rate's.
  static const double displayReach = 0.0001;

  /// The resolution of frame time stamps, in seconds: a node closer to a time
  /// than this is that time.
  static const double stampStep = 0.000001;

  /// The shortest gap, in seconds, between two frames that is a frame's
  /// step: a 250 Hz display's.
  static const double shortestStep = 0.004;

  /// The longest gap, in seconds, between two frames that is still a
  /// frame's step and not a pause.
  static const double longestStep = 0.05;

  final Float64List _steps = Float64List(8);
  int _count = 0;
  double? _raw;
  double? _anchor;
  double? _period;
  double _last = 0;

  /// The grid's spacing in seconds: the display's before three steady steps.
  double get period => _period ?? _displayPeriod();

  /// [t] on the frame grid, or [t] itself when no node is within [reach].
  double snap(double t) {
    final raw = _raw;
    _raw = t;
    if (raw != null) {
      final step = t - raw;
      if (step > shortestStep && step < longestStep) {
        _steps[_count % _steps.length] = step;
        _count++;
      } else if (step != 0) {
        _count = 0;
      }
    }
    final anchor = _anchor;
    if (anchor == null) return _restart(t);
    final period = this.period;
    final k = ((t - anchor) / period).round();
    final node = anchor + k * period;
    final confirmed = _period != null;
    final off = (node - t).abs();
    if (k < 1 || off >= (confirmed ? reach : displayReach) || node < _last) {
      return _restart(t);
    }
    final at = off < stampStep ? t : node;
    return confirmed ? _last = at : _restart(at);
  }

  double _restart(double t) {
    final n = math.min(_count, _steps.length);
    if (n >= 3) {
      final sorted = Float64List.fromList(
        Float64List.sublistView(_steps, 0, n),
      );
      sorted.sort();
      _period = sorted[n ~/ 2];
    }
    _anchor = t;
    return _last = t;
  }
}
