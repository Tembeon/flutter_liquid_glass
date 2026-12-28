import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:meta/meta.dart';

/// How the content that scrolls takes away the navigation row beside iPhone
/// Duo's column of bars, and brings it back.
///
/// The row goes with the content point by point, away and back, wherever in the
/// content that is. A scroll that ends with the row on its way has it go on by
/// itself: to the other end once a quarter of it has gone or come, else back.
///
/// Measured on the iOS 27.3 simulator: the way with the content, which end a
/// scroll of 14, 15 and 18 points takes, and that the content stands meanwhile.
/// Fitted to its frames: the spring. NEAR: that a scroll of the app's counts as
/// a finger's, and that a row that went on by itself near the start of the
/// content comes back over what is left of the way there.
@internal
final class RowScrollMotion({super.clock}) extends Motion {
  /// The motion of a row that stands in its place.
  this;

  static const _settle = Spring.response(0.35);

  // The share of the row at which it goes on.
  static const double _goesOn = 0.25;

  late final _away = own(MotionValue<double>(0));

  // How far the content was scrolled, never less than 0.
  double _scrolled = 0;

  // Whether the row had gone as it last stood still.
  bool _gone = false;

  /// How far the row has gone, up to its height.
  double get away => _away.valueAt(now);

  /// Has a row [height] tall stand at once where content that was scrolled by
  /// [scrolled] in one go leaves it.
  void place(double t, double scrolled, {required double height}) {
    _scrolled = math.max(0, scrolled);
    _stand(t, math.min(_scrolled, height), height);
  }

  /// The content of a row [height] tall lies at [scrolled]: it went there, or
  /// where it [stands] was laid out anew, which leaves the row as it stood over
  /// the content or went with its start.
  void scroll(
    double t,
    double scrolled, {
    required double height,
    required bool stands,
  }) {
    final from = _scrolled;
    final to = _scrolled = math.max(0, scrolled);
    if (from == to) return;
    final away = _away.valueAt(t);
    final next = away > from
        ? away * to / from
        : stands
        ? math.min(away == math.min(from, height) ? height : away, to)
        : away + to - from;
    if (next != away) _stand(t, next.clamp(0.0, height), height);
  }

  /// The content came to rest under a row [height] tall.
  void rest(double t, {required double height}) {
    final away = _away.valueAt(t);
    if (_away.target != away || away <= 0 || away >= height) return;
    if ((_gone ? height - away : away) > height * _goesOn) _gone = !_gone;
    _away.retarget(t, _gone ? height : 0, spring: _settle);
  }

  void _stand(double t, double away, double height) {
    _away.snap(t, away);
    if (away <= 0) _gone = false;
    if (away >= height) _gone = true;
  }
}
