import 'dart:math' as math;

import 'package:liquid_glass_renderer/src/plan/plan_policy.dart';
import 'package:meta/meta.dart';

/// Counts the frames the screen shows of a view, and when they began.
///
/// The app draws none while it rests, but the engine draws the last scene again
/// for each frame of a texture and tells the app of none: glass at rest beside
/// a video is drawn as often as the video, and an image it reads pays in each
/// of those frames. So the time a texture shows between two of the app's
/// frames counts as frames too ([PlanPolicy.textureFrame]).
@internal
final class FrameClock {
  static const int _kept = 32;

  final _began = List<Duration>.filled(_kept, Duration.zero);

  /// The frame that began last.
  int get frame => _frame;
  int _frame = 0;

  /// Begins the app's next frame at [at], with those of a texture before it
  /// where one that takes new frames [showedTexture] since the app's last.
  void begin(Duration at, {required bool showedTexture}) {
    const textureFrame = PlanPolicy.textureFrame;
    final last = _frame++;
    if (showedTexture) {
      final rest = at - _began[last % _kept];
      _frame = math.max(
        _frame,
        last + rest.inMicroseconds ~/ textureFrame.inMicroseconds,
      );
    }
    for (var i = math.max(last, _frame - _kept) + 1; i <= _frame; i++) {
      _began[i % _kept] = at - textureFrame * (_frame - i);
    }
  }

  /// How long before this frame [past] began, or the oldest frame it knows
  /// where [past] is older.
  Duration since(int past) =>
      _began[_frame % _kept] -
      _began[math.max(past, _frame - _kept + 1) % _kept];

  /// How long after this frame [coming] begins where the app draws none before
  /// it and a texture shows.
  Duration until(int coming) => PlanPolicy.textureFrame * (coming - _frame);
}
