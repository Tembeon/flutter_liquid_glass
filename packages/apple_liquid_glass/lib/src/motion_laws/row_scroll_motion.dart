import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion_laws/followed.dart';
import 'package:flutter/foundation.dart';

/// How the edge effect under a navigation row that comes back over scrolled
/// content shows, each from 0 to 1: how present it is, and how strong its blur,
/// its tone and its fade are, while its hairline is there whole.
typedef RowEdge = ({double presence, double strength});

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
///
/// The edge effect under the row comes in as the row starts to come back over
/// scrolled content, on a spring of its own that a finger does not hold up.
/// Under the finger it is as strong as the row shows, and it is whole from the
/// frame in which the finger lets the row go on to its place. Under one that
/// takes the row away it only gets weaker, and it is gone in the frame in which
/// the finger lets the row go, or has it away.
@internal
final class RowScrollMotion({super.clock}) extends Motion {
  /// The motion of a row that stands in its place.
  this;

  static const _settle = Spring.response(0.35);

  // Fitted to frames of the iOS 27.3 simulator. NEAR: Reduce Motion, where it
  // comes at once, as the edge of a bar that stays does.
  static const _edgeIn = Spring.response(0.36, reduced: Spring.immediate);

  /// The blur of a title in a row that is all but gone, in points, which goes
  /// down to none as the row comes.
  static const double titleBlur = 4;

  // The share of the row at which it goes on.
  static const double _goesOn = 0.25;

  late final _away = own(MotionValue<double>(0));
  late final _edge = own(
    MotionValue<double>(1, converter: MotionConverter.opacity),
  );

  // Whether the content has the row where it is, rather than its own way.
  bool _held = false;
  double _height = 0;

  // How far the content was scrolled, never less than 0.
  double _scrolled = 0;

  // Whether the row had gone as it last stood still.
  bool _gone = false;

  /// How far the row has gone, up to its height.
  double get away => _away.valueAt(now);

  /// The edge effect under the row over scrolled content.
  RowEdge get edge => (
    presence: _edge.valueAt(now),
    strength: followed(_held) && _height > 0
        ? clampDouble(1 - away / _height, 0, 1)
        : 1,
  );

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
    _held = false;
    if (_gone) _edge.snap(t, 0);
    changed();
  }

  void _stand(double t, double away, double height) {
    _away.snap(t, away);
    _held = true;
    _height = height;
    if (away <= 0) _gone = false;
    if (away >= height) {
      _gone = true;
      _edge.snap(t, 0);
    } else if (_edge.target == 0) {
      _edge.retarget(t, 1, spring: _edgeIn);
    }
  }
}
