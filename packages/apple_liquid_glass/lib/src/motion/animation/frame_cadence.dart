import 'dart:math' as math;

import 'package:apple_liquid_glass/src/motion/animation/frame_grid.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Which of a fast display's vsyncs the app draws on.
///
/// On a display fast enough that every second vsync still draws about 60
/// frames a second the app draws every second vsync unless something fast
/// moves: a scroll or a finger past [fullSpeed], or a `Motion` that needs the
/// full rate, such as a sheet.
/// Everything on the screen moves in one frame, so glass never lags what
/// lies under it. A slower display draws every vsync.
///
/// It decides from a [start] until that start's [stop], and draws every
/// vsync while no start lasts. It sees a scroll only when told through
/// [scrolled], and a scroll nobody reports stays at the lower rate: a
/// `FrameCadenceScope` does both for the scrolls below it.
///
/// How long the device takes for its frames changes nothing here: one that
/// needs 10 ms a frame on a 120 Hz display shows about 100 a second by itself.
/// What moves less often to spare a device does so because the app asked for it
/// ([limitMotions]).
///
/// Fidelity: NEAR. iOS picks a scroll's rate from its speed in device pixels:
/// 48 Hz up to about 180 - 240 px/s, 60 up to 400 - 480, 80 up to 720 - 960,
/// 120 up to 4560 - 4800 and 80 above. Skipping vsyncs reaches only 120 and 60:
/// slow motion runs at 60 rather than 48, and the two bands at 80 run at 60 or
/// 120, split at [fullSpeed] and left at 120 above 4800 px/s. Its spring-driven
/// channels, sheet bodies included, publish at 60 Hz.
///
/// Measured in iOS 27 (no passport records the speed bands).
///
/// Measured on an iPhone 16 Pro (lens and flex passport, "Spec"): the 60 Hz of
/// the channels a finger tracks.
///
/// NEAR, ours: the 60 Hz of sheet bodies; UIKit's sheet code asks for no frame
/// rate of its own where it was searched.
final class FrameCadence._() {
  /// The cadence of the running app.
  static final FrameCadence instance = FrameCadence._();

  /// The speed in device pixels a second from which a scroll or a finger
  /// draws every vsync: the bottom of UIKit's band of 720 - 960 px/s, whose
  /// 80 Hz skipping cannot reach.
  static const double fullSpeed = 720;

  final _policy = CadencePolicy();
  SchedulerBinding? _binding;
  int _starts = 0;
  bool _skipped = false;
  final Map<Object, double> _limits = {};
  double? _motionLimit;

  /// Whether a [start] lasts: the cadence decides the app's frames.
  bool get isRunning => _starts > 0;

  /// Starts deciding the app's frames, until a [stop] of this start; the
  /// first one decides from the end of the coming frame, when the binding's
  /// frame callbacks are in place. What moved while no start lasted counts
  /// for none of its frames.
  void start() {
    if (_starts++ == 0) _policy.forgetMovement();
    if (_binding != null) return;
    final binding = SchedulerBinding.instance;
    // After the frame: the binding's own frame callbacks are in place then.
    binding.addPostFrameCallback((_) => _attach(binding));
  }

  /// Ends a [start]; once none lasts, every vsync draws.
  void stop() {
    assert(_starts > 0, 'FrameCadence.stop without a start');
    _starts--;
  }

  /// The most steps a second motions take of their own accord, or null where
  /// they take one in every frame: the lowest rate that [limitMotions] was
  /// asked for.
  double? get motionLimit => _motionLimit;

  /// Has motions step at most [rate] times a second for [by], until it asks for
  /// null.
  ///
  /// It holds the frame clock's motions alone: the frames others ask for come
  /// as before, and a motion that a finger, a scroll or the app moves shows it
  /// in the coming frame.
  void limitMotions(Object by, double? rate) {
    rate == null ? _limits.remove(by) : _limits[by] = rate;
    _motionLimit = _limits.isEmpty ? null : _limits.values.reduce(math.min);
  }

  void _attach(SchedulerBinding binding) {
    if (identical(_binding, binding)) return;
    final dispatcher = binding.platformDispatcher;
    final begin = dispatcher.onBeginFrame;
    final draw = dispatcher.onDrawFrame;
    if (begin == null || draw == null) return;
    _binding = binding;
    dispatcher.onBeginFrame = (timeStamp) {
      _skipped = isRunning && !_policy.draws(timeStamp);
      if (_skipped) {
        dispatcher.scheduleFrame();
        return;
      }
      begin(timeStamp);
    };
    dispatcher.onDrawFrame = () {
      if (!_skipped) draw();
    };
  }

  /// Tells the cadence that a finger moved at [pixelsPerSecond] device
  /// pixels a second.
  void moved(double pixelsPerSecond) => _policy.speed(pixelsPerSecond);

  /// Tells the cadence that a finger came down or lifted, which the next
  /// vsync draws.
  void touched() => _policy.drawNext();

  /// Tells the cadence that a scroll view moved by [delta] logical pixels in
  /// this frame, on a screen with [devicePixelRatio].
  void scrolled(double delta, double devicePixelRatio) =>
      _policy.scrolled(delta * devicePixelRatio);

  /// Tells the cadence that a motion that needs the full rate moved.
  void hold() => _policy.hold();
}

/// What [FrameCadence] decides, from the vsyncs and movement it is told.
@visibleForTesting
final class CadencePolicy() {
  /// Creates a policy that has been told nothing.
  this;

  // UIKit's scroll stops asking 64 ms after movement ends.
  static const Duration _fullHold = Duration(milliseconds: 64);

  // UIKit's scroll changes rate after 5 updates of hysteresis.
  static const int _slowUpdates = 5;

  // A frame every 16.67 ms with room for a vsync's jitter.
  static const int _targetMicros = 15667;

  // The vsync gap before one is measured: a 60 Hz display's.
  static const int _assumedPeriodMicros = 16667;

  static const int _longestStepMicros = FrameGrid.longestStep * 1e6 ~/ 1;

  Duration? _seen;
  Duration? _drawn;
  int _periodMicros = _assumedPeriodMicros;
  int _fast = 0;
  int _held = 0;
  int _slow = 0;
  bool _next = false;

  // Whether a vsync [since] after the last drawn one, [period] after the one
  // before it, falls short of the lower rate's frame by more than half a
  // period.
  static bool _skips(int since, int period) =>
      since + period ~/ 2 < _targetMicros;

  // Whether frames [micros] apart follow each other on screen. A browser can
  // give two frames one timestamp, and those say nothing about its rate.
  static bool _isStep(int micros) => micros > 0 && micros < _longestStepMicros;

  int get _fullVsyncs => (_fullHold.inMicroseconds / _periodMicros).ceil();

  /// A scroll or a finger moved at [pixelsPerSecond].
  void speed(double pixelsPerSecond) {
    if (pixelsPerSecond >= FrameCadence.fullSpeed) {
      _fast = _fullVsyncs;
      _slow = 0;
    } else if (++_slow >= _slowUpdates) {
      _fast = 0;
    }
  }

  /// A scroll moved by [devicePixels] in the frame drawn last.
  void scrolled(double devicePixels) =>
      speed(devicePixels.abs() * 1e6 / _drawnGapMicros);

  int _drawnGapMicros = _assumedPeriodMicros;

  /// A motion that needs the full rate moved.
  void hold() => _held = _fullVsyncs;

  /// The next vsync draws, whatever it follows.
  void drawNext() => _next = true;

  /// Nothing moves, as far as the next vsyncs go; the display's rate stays
  /// known.
  void forgetMovement() {
    _fast = 0;
    _held = 0;
    _slow = 0;
    _next = false;
  }

  /// Whether the vsync at [vsync] draws.
  bool draws(Duration vsync) {
    final seen = _seen;
    final drawn = _drawn;
    _seen = vsync;
    final full = _fast > 0 || _held > 0;
    if (_fast > 0) _fast--;
    if (_held > 0) _held--;
    if (seen == null || drawn == null) return _draw(vsync, null);
    final period = (vsync - seen).inMicroseconds;
    if (_isStep(period)) _periodMicros = period;
    final since = (vsync - drawn).inMicroseconds;
    // A vsync stamped before the last drawn one, as another display's clock
    // may stamp it, starts the count again.
    final restarts = since < 0;
    if (full || _next || restarts || !_skips(since, period)) {
      return _draw(vsync, since);
    }
    return false;
  }

  bool _draw(Duration vsync, int? since) {
    _drawn = vsync;
    _next = false;
    if (since != null && _isStep(since)) _drawnGapMicros = since;
    return true;
  }
}
