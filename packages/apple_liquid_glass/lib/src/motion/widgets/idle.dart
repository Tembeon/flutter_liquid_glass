import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion/widgets/scope.dart';
import 'package:apple_liquid_glass/src/motion/widgets/transition.dart';
import 'package:apple_liquid_glass/src/motion/widgets/visible_ticker_mode.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/motion/animation.dart'
    show KeyframeMode, KeyframeStop, MotionKeyframes, MotionPose;

/// Moves [child] through [keyframes] over and over while [active]: a
/// placeholder that pulses until its content is there, a balloon that
/// drifts, a record that turns while it plays.
///
/// SwiftUI: `phaseAnimator(_:content:animation:)` and
/// `keyframeAnimator(initialValue:repeating:content:keyframes:)`. Flutter: an
/// [AnimationController] that repeats.
///
/// ```dart
/// MotionIdle(
///   active: loading,
///   keyframes: const MotionKeyframes(
///     duration: 0.9,
///     autoreverses: true,
///     curve: Curves.easeInOut,
///     stops: [
///       KeyframeStop(0, MotionPose.identity),
///       KeyframeStop(1, MotionPose(opacity: 0.4)),
///     ],
///   ),
///   child: placeholder,
/// )
/// ```
///
/// The keyframes repeat whatever their `repeatCount`, so they lead back to
/// where they start: their first and last stops are the same, or they
/// autoreverse. A whole turn ends where it starts too: a last stop at a
/// rotation of `2 * pi` turns on and on.
///
/// As [active] turns off the child eases back to rest from where it is, and
/// asks for no more frames; on again, it eases into the movement from its
/// start.
///
/// An endless movement draws in every frame. This one stands still while no
/// part of the child is on the screen (`VisibleTickerMode`) and under a muted
/// `TickerMode`. While it moves, a frame updates one composited layer: no
/// build, layout or repaint.
///
/// Under Reduce Motion the child wears the opacity of the movement alone.
///
/// See also:
///
///  * `MotionReaction`, for a movement that plays once.
///  * `KeyframeValue`, for keyframes of any type, played by hand.
class const MotionIdle({
  /// One cycle of the movement.
  required final MotionKeyframes<MotionPose> keyframes,

  /// Whether the child moves, or rests.
  final bool active = true,

  /// The point the child scales and turns about.
  final AlignmentGeometry alignment = Alignment.center,

  /// The widget below this widget in the tree.
  final Widget? child,
  super.key,
}) extends StatelessWidget {
  /// Moves [child] through [keyframes] while [active].
  this;

  // The state that keeps the motion stands below what mutes it.
  @override
  Widget build(BuildContext context) => VisibleTickerMode(child: _Idle(this));

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        DiagnosticsProperty<MotionKeyframes<MotionPose>>(
          'keyframes',
          keyframes,
        ),
      )
      ..add(FlagProperty('active', value: active, ifFalse: 'at rest'));
    properties.add(
      DiagnosticsProperty<AlignmentGeometry>(
        'alignment',
        alignment,
        defaultValue: Alignment.center,
      ),
    );
  }
}

class const _Idle(final MotionIdle idle) extends StatefulWidget {
  @override
  State<_Idle> createState() => _IdleState();
}

class _IdleState() extends State<_Idle> {
  late final _IdleMotion _motion = _IdleMotion(
    widget.idle.keyframes,
    active: widget.idle.active,
    clock: MotionClockScope.of(context),
  );
  late final MotionSelection<MotionPose> _pose = _motion.select(
    (motion) => motion.pose.wornUnder(motion.traits),
  );

  @override
  void initState() {
    super.initState();
    assert(_debugCheckCycle(), 'the check throws what is wrong');
  }

  @override
  void didUpdateWidget(_Idle oldWidget) {
    super.didUpdateWidget(oldWidget);
    assert(_debugCheckCycle(), 'the check throws what is wrong');
    final t = _motion.clock.now;
    final MotionIdle(:keyframes, :active) = widget.idle;
    if (keyframes != oldWidget.idle.keyframes) _motion.change(t, keyframes);
    if (active != oldWidget.idle.active) _motion.turn(t, active: active);
  }

  bool _debugCheckCycle() {
    final keyframes = widget.idle.keyframes;
    if (_IdleMotion.closes(keyframes)) return true;
    final stops = keyframes.stops;
    throw FlutterError.fromParts([
      ErrorSummary(
        'The keyframes of a MotionIdle start in ${stops.first.value} and end '
        'in ${stops.last.value}.',
      ),
      ErrorDescription('The child would jump back at the end of each cycle.'),
      ErrorHint(
        'Give the first and the last stop the same pose, whole turns apart '
        'at most, or set autoreverses.',
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) => MotionScope(
    motion: _motion,
    child: MotionTransition(
      pose: _pose,
      alignment: widget.idle.alignment,
      child: widget.idle.child,
    ),
  );
}

final class _IdleMotion(
  MotionKeyframes<MotionPose> keyframes, {
  required bool active,
  super.clock,
}) extends Motion {
  this
    : _run = KeyframeValue(keyframes: _endless(keyframes), playing: false),
      _presence = Presence(openAnimation: Spring.smooth, shown: active) {
    own(_run);
    own(_presence);
    if (active) _play(clock.now);
  }

  final KeyframeValue<MotionPose> _run;
  final Presence _presence;
  double _start = 0;
  // The whole turns behind the child as it began to rest, so that it turns
  // back no further than to the nearest one.
  int _turns = 0;

  static const double _turn = 2 * math.pi;

  /// Whether a cycle of [keyframes] ends as the next one starts.
  static bool closes(MotionKeyframes<MotionPose> keyframes) {
    if (keyframes.autoreverses) return true;
    final (first, last) = (
      keyframes.stops.first.value,
      keyframes.stops.last.value,
    );
    final turns = (last.rotation - first.rotation) / _turn;
    return (turns - turns.roundToDouble()).abs() < 1e-6 &&
        _turned(last, first.rotation) == first;
  }

  static MotionKeyframes<MotionPose> _endless(
    MotionKeyframes<MotionPose> once,
  ) => MotionKeyframes(
    duration: once.duration,
    stops: once.stops,
    mode: once.mode,
    curve: once.curve,
    repeatCount: double.infinity,
    autoreverses: once.autoreverses,
    converter: once.converter,
  );

  static MotionPose _turned(MotionPose pose, double rotation) => MotionPose(
    offset: pose.offset,
    offsetFraction: pose.offsetFraction,
    scale: pose.scale,
    rotation: rotation,
    opacity: pose.opacity,
    blur: pose.blur,
  );

  // The rotation of [pose], the run's at [now], with the turns of the cycles
  // before it.
  double _rotationOf(MotionPose pose) {
    final MotionKeyframes(:stops, :duration, :autoreverses) = _run.keyframes;
    if (autoreverses) return pose.rotation;
    final cycles = ((now - _start) / duration).floor();
    return pose.rotation +
        cycles * (stops.last.value.rotation - stops.first.value.rotation);
  }

  MotionPose get pose {
    if (_presence.isHidden) return MotionPose.identity;
    final run = _run.valueAt(now);
    return MotionPose.lerp(
      MotionPose.identity,
      _turned(run, _rotationOf(run) - _turns * _turn),
      _presence.opacity,
    )!;
  }

  void _play(double t) {
    _start = t;
    _turns = 0;
    _run.play(t);
  }

  /// Starts or ends the movement at [t].
  void turn(double t, {required bool active}) {
    advance(t);
    if (active) {
      if (_presence.isHidden) _play(t);
    } else {
      _turns = (_rotationOf(_run.valueAt(t)) / _turn).round();
    }
    _presence.turn(t, shown: active);
  }

  /// Goes on with [keyframes] from [t], from their start.
  void change(double t, MotionKeyframes<MotionPose> keyframes) {
    advance(t);
    _start = t;
    _turns = 0;
    _run.play(t, keyframes: _endless(keyframes));
  }

  @override
  void didAdvance(double t) {
    if (_presence.isHidden && _run.isPlaying) _run.pause(t);
  }
}
