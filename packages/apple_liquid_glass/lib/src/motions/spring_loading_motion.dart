import 'dart:ui';

import 'package:apple_liquid_glass/kinesis/motion.dart';

/// The state of a spring-loaded interaction (`UISpringLoadedInteractionEffectState`).
enum GlassSpringLoadingState {
  /// No drag is dwelling over the target.
  inactive,

  /// A drag is dwelling below the velocity threshold (`0.8 s` until blink).
  possible,

  /// The target is blinking (`0.4 s`, 2 pulses) before activation.
  activating,

  /// Spring-loading activated.
  activated,
}

/// The motion and dwell hysteresis of iOS 27's `UISpringLoadedInteraction`
/// (`_UISpringLoadedHysteresisBehavior` and `_UISpringLoadedBlinkingEffect`).
///
/// From UIKit's code (`drag-and-spring-loading` passport): requires at least
/// [warmupSamples] (`4`) position samples before checking pointer speed
/// against [beginningVelocityThreshold] (`20` pt/s), dwells [possibleDuration]
/// (`0.8 s`) in [GlassSpringLoadingState.possible], then blinks over
/// [activatingDuration] (`0.4 s`, two `0.1 s` autoreversed pulses at
/// [blinkOpacity] `0.2`) before firing [onActivate].
///
/// Times are seconds on the motion's timeline.
final class SpringLoadingMotion extends Motion {
  /// Creates a spring-loading interaction motion.
  SpringLoadingMotion({this.onActivate, super.clock});

  /// Minimum display-link samples before velocity gating activates.
  static const int warmupSamples = 4;

  /// Maximum pointer speed (pt/s) to enter spring-loading dwell.
  static const double beginningVelocityThreshold = 20;

  /// Stored canceling velocity threshold (pt/s) from UIKit defaults.
  static const double cancelingVelocityThreshold = 40;

  /// Dwell time in [GlassSpringLoadingState.possible] before blinking (`0.8 s`).
  static const double possibleDuration = 0.8;

  /// Dwell time in [GlassSpringLoadingState.activating] while blinking (`0.4 s`).
  static const double activatingDuration = 0.4;

  /// Steady overlay opacity while [GlassSpringLoadingState.possible] (`0.2`).
  static const double blinkOpacity = 0.2;

  /// Half-period of one autoreversing opacity pulse (`0.1 s`).
  static const double blinkHalfPeriod = 0.1;

  /// Number of autoreversed opacity pulses during activation (`2`).
  static const int blinkRepeatCount = 2;

  static const _emphasizeSlot = #emphasize;
  static const _activateSlot = #activate;

  /// Called once when the interaction transitions to
  /// [GlassSpringLoadingState.activated].
  final VoidCallback? onActivate;

  GlassSpringLoadingState _state = GlassSpringLoadingState.inactive;
  int _samples = 0;
  Offset? _lastPosition;
  double? _lastTime;
  double _activatingStart = 0;

  /// Current spring-loading state.
  GlassSpringLoadingState get state => _state;

  /// Overlay opacity at time [t] (`0` inactive/activated, `0.2` possible,
  /// pulsing `0.2 -> 0 -> 0.2` twice during activating).
  double overlayOpacityAt(double t) => switch (_state) {
    GlassSpringLoadingState.inactive || GlassSpringLoadingState.activated => 0,
    GlassSpringLoadingState.possible => blinkOpacity,
    GlassSpringLoadingState.activating => _blinkAt(t - _activatingStart),
  };

  double _blinkAt(double elapsed) {
    if (elapsed <= 0) return blinkOpacity;
    final total = blinkHalfPeriod * 2 * blinkRepeatCount;
    if (elapsed >= total) return blinkOpacity;
    final phase = (elapsed % (blinkHalfPeriod * 2)) / blinkHalfPeriod;
    final frac = phase <= 1 ? phase : 2 - phase;
    return blinkOpacity * (1 - frac);
  }

  /// Feeds a drag pointer sample at [position] and time [t].
  void sample(double t, Offset position) {
    advance(t);
    if (_state == GlassSpringLoadingState.activated) return;
    double? speed;
    if (_lastPosition != null && _lastTime != null) {
      final dt = t - _lastTime!;
      if (dt > 0) speed = (position - _lastPosition!).distance / dt;
    }
    _lastPosition = position;
    _lastTime = t;
    _samples += 1;
    if (_samples < warmupSamples || speed == null) return;
    if (speed < beginningVelocityThreshold) {
      if (_state == GlassSpringLoadingState.inactive) {
        _state = GlassSpringLoadingState.possible;
        at(t + possibleDuration, _startActivating, slot: _emphasizeSlot);
        changed();
      }
    } else if (_state == GlassSpringLoadingState.possible) {
      cancel(t);
    }
  }

  void _startActivating(double t) {
    if (_state != GlassSpringLoadingState.possible) return;
    _state = GlassSpringLoadingState.activating;
    _activatingStart = t;
    at(t + activatingDuration, _activate, slot: _activateSlot);
    changed();
  }

  void _activate(double t) {
    if (_state != GlassSpringLoadingState.activating) return;
    _state = GlassSpringLoadingState.activated;
    changed();
    onActivate?.call();
  }

  /// Cancels any active dwell and resets to [GlassSpringLoadingState.inactive].
  void cancel(double t) {
    advance(t);
    unschedule(_emphasizeSlot);
    unschedule(_activateSlot);
    _samples = 0;
    _lastPosition = null;
    _lastTime = null;
    if (_state != GlassSpringLoadingState.inactive) {
      _state = GlassSpringLoadingState.inactive;
      changed();
    }
  }
}

/// The drag-source lift spring of iOS 27's `_UIDragSourceLiftEffect`.
///
/// From UIKit's code (`drag-and-spring-loading` passport):
/// `UISpringTimingParameters(mass: 1.0, stiffness: 195.0, damping: 19.75)`
/// (damping ratio ~0.7072, response ~0.450 s), using the exact same
/// spring on cancel/reversal.
final class DragLiftMotion extends Motion {
  /// Creates an unlifted drag-source lift motion.
  DragLiftMotion({super.clock});

  static const _liftSpring = Spring.mass(stiffness: 195.0, damping: 19.75);

  late final _progress = own(
    MotionValue<double>(
      0,
      spring: _liftSpring,
      restDistance: () => MotionRest.opacity,
    ),
  );

  bool _lifted = false;

  /// Current lift progress (`0` resting to `1` lifted, overshooting slightly).
  double get progress => _progress.valueAt(now);

  /// Whether the item is currently lifting or lifted.
  bool get isLifted => _lifted;

  /// Begins lifting the source item at time [t].
  void lift(double t) {
    advance(t);
    if (_lifted) return;
    _lifted = true;
    _progress.retarget(t, 1, spring: _liftSpring);
  }

  /// Reverses the lift back to rest on the identical lift spring at time [t].
  void cancel(double t) {
    advance(t);
    if (!_lifted) return;
    _lifted = false;
    _progress.retarget(t, 0, spring: _liftSpring);
  }

  /// Commits the lift into an active drag session at time [t].
  void commit(double t) {
    advance(t);
    _lifted = false;
    _progress.snap(t, 0);
  }
}
