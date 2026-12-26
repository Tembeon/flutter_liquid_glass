import 'package:apple_liquid_glass/src/motion/animation/keyframes.dart';
import 'package:apple_liquid_glass/src/motion/animation/motion.dart';
import 'package:apple_liquid_glass/src/motion/animation/pose.dart';
import 'package:meta/meta.dart';

/// Keyframes of a pose played again and again, each run to its end: one that
/// starts while others play adds to them, so none is cut off.
@internal
final class KeyframeRuns({super.clock}) extends Motion {
  /// Creates the runs, none playing.
  this;

  /// How many runs play at once: with this many under way a further one
  /// would only swing wider, and is left out.
  static const int maxRuns = 3;

  final List<KeyframeValue<MotionPose>> _playing = [];

  /// How many runs play.
  int get playing {
    final _ = now;
    return _playing.length;
  }

  /// Plays [keyframes] once from [t].
  void play(double t, MotionKeyframes<MotionPose> keyframes) {
    advance(t);
    if (_playing.length == maxRuns) return;
    final run = own(
      KeyframeValue<MotionPose>(keyframes: keyframes, playing: false),
    );
    _playing.add(run);
    run.play(t);
  }

  /// The runs under way at [now], one on top of the other.
  MotionPose get pose {
    final _ = now;
    return _playing.fold(
      MotionPose.identity,
      (pose, run) => pose.compose(run.valueAt(now)),
    );
  }

  @override
  void didAdvance(double t) {
    for (var i = _playing.length - 1; i >= 0; i--) {
      final run = _playing[i];
      if (t < run.restTime()!) continue;
      _playing.removeAt(i);
      disown(run);
    }
  }
}
