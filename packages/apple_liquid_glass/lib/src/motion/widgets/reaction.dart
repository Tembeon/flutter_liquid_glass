import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/src/motion/animation/keyframe_runs.dart';
import 'package:apple_liquid_glass/src/motion/animation/symbol_effect.dart'
    show SymbolEffectMotionInternal;
import 'package:apple_liquid_glass/src/motion/widgets/follow.dart';
import 'package:apple_liquid_glass/src/motion/widgets/haptics.dart';
import 'package:apple_liquid_glass/src/motion/widgets/scope.dart';
import 'package:apple_liquid_glass/src/motion/widgets/transition.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/motion/animation.dart'
    show
        AppearSymbolEffect,
        BounceSymbolEffect,
        BreatheSymbolEffect,
        DisappearSymbolEffect,
        KeyframeMode,
        KeyframeStop,
        MotionKeyframes,
        MotionPose,
        PulseSymbolEffect,
        RotateSymbolEffect,
        ScaleSymbolEffect,
        SymbolEffect,
        WiggleDirection,
        WiggleSymbolEffect;

/// Plays a movement on [child], and a [haptic] with it, each time a build
/// gives it another [trigger]: a field that shakes at a wrong password, a
/// heart that bounces when it is liked, a price that hops when it drops.
///
/// SwiftUI: `symbolEffect(_:options:value:)`,
/// `keyframeAnimator(initialValue:trigger:content:keyframes:)` and
/// `sensoryFeedback(_:trigger:)`.
///
/// ```dart
/// MotionReaction(
///   trigger: wrongAttempts,
///   effect: const WiggleSymbolEffect(),
///   haptic: MotionHaptic.error,
///   child: passwordField,
/// )
/// ```
///
/// The first build plays nothing. After it the movement plays whenever
/// [trigger] is no longer `==` to the one before, and where [when] is given
/// only if that says so. Count what happens again and again, such as wrong
/// attempts: a flag that is set twice does not change.
///
/// [effect] is one of the ready movements that end by themselves, a
/// [BounceSymbolEffect], a [WiggleSymbolEffect] or a [RotateSymbolEffect]; a
/// second one of a kind waits for the first, as in UIKit.
/// [MotionReaction.keyframes] plays a movement of your own, and a run that
/// starts during another adds to it, so a quick second change never cuts the
/// first off. With three under way a further change plays none, so the child
/// rests soon after a value that ticks quickly does.
///
/// Under Reduce Motion the child wears the opacity of the movement alone, in
/// place, while the haptic still plays. Under a muted `TickerMode` a change
/// plays nothing.
///
/// A frame of the movement updates one composited layer: no build, layout or
/// repaint.
///
/// See also:
///
///  * `MotionPosed`, for a look that stays as long as a state does.
///  * `MotionSymbol`, for effects started and ended by hand.
///  * `InputRegion.feedback`, for the haptics of a touch.
class MotionReaction<T> extends StatefulWidget {
  /// Plays [effect] on [child] when [trigger] changes.
  const MotionReaction({
    required this.trigger,
    required SymbolEffect this.effect,
    this.when,
    this.haptic,
    this.alignment = Alignment.center,
    this.child,
    super.key,
  }) : keyframes = null;

  /// Plays [keyframes] on [child] when [trigger] changes.
  ///
  /// They end as they should leave the child, at [MotionPose.identity], and
  /// end at all: a `repeatCount` is finite.
  const MotionReaction.keyframes({
    required this.trigger,
    required MotionKeyframes<MotionPose> this.keyframes,
    this.when,
    this.haptic,
    this.alignment = Alignment.center,
    this.child,
    super.key,
  }) : effect = null;

  /// What the movement answers to: another value, compared by `==`, plays it.
  final T trigger;

  /// The ready movement played, or null for [keyframes].
  final SymbolEffect? effect;

  /// The movement of your own played, or null for [effect].
  final MotionKeyframes<MotionPose>? keyframes;

  /// Whether a change from one trigger to the next plays, every change when
  /// null: `when: (before, liked) => liked` leaves an unlike still.
  final bool Function(T before, T now)? when;

  /// The haptic played with the movement, none when null.
  final MotionHaptic? haptic;

  /// The point the child scales and turns about.
  final AlignmentGeometry alignment;

  /// The widget below this widget in the tree.
  final Widget? child;

  @override
  State<MotionReaction<T>> createState() => _MotionReactionState<T>();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<T>('trigger', trigger))
      ..add(
        DiagnosticsProperty<SymbolEffect>(
          'effect',
          effect,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<MotionKeyframes<MotionPose>>(
          'keyframes',
          keyframes,
          defaultValue: null,
        ),
      )
      ..add(
        EnumProperty<MotionHaptic>('haptic', haptic, defaultValue: null),
      );
    properties
      ..add(
        ObjectFlagProperty<bool Function(T before, T now)>.has('when', when),
      )
      ..add(
        DiagnosticsProperty<AlignmentGeometry>(
          'alignment',
          alignment,
          defaultValue: Alignment.center,
        ),
      );
  }
}

class _MotionReactionState<T>() extends State<MotionReaction<T>> {
  late final _ReactionMotion _motion = _ReactionMotion(
    clock: MotionClockScope.of(context),
  );
  late final MotionSelection<MotionPose> _pose = _motion.select(
    (motion) => motion.pose.wornUnder(motion.traits),
  );

  @override
  void initState() {
    super.initState();
    assert(_debugCheckEnds(), 'the check throws what is wrong');
  }

  @override
  void didUpdateWidget(MotionReaction<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    assert(_debugCheckEnds(), 'the check throws what is wrong');
    final (before, now) = (oldWidget.trigger, widget.trigger);
    if (now == before || !followsMotion(context)) return;
    if (!(widget.when?.call(before, now) ?? true)) return;
    widget.haptic?.play(context);
    _motion.play(
      _motion.clock.now,
      effect: widget.effect,
      keyframes: widget.keyframes,
    );
  }

  bool _debugCheckEnds() {
    final effect = widget.effect;
    if (effect != null &&
        effect is! BounceSymbolEffect &&
        effect is! WiggleSymbolEffect &&
        effect is! RotateSymbolEffect) {
      throw FlutterError.fromParts([
        ErrorSummary(
          'A MotionReaction was given a ${effect.runtimeType}, which does not '
          'end by itself.',
        ),
        ErrorHint(
          'Play a BounceSymbolEffect, a WiggleSymbolEffect or a '
          'RotateSymbolEffect, and give an effect that lasts to a '
          'MotionSymbol, whose motion can take it away again.',
        ),
      ]);
    }
    final keyframes = widget.keyframes;
    if (keyframes == null) return true;
    final total = keyframes.totalDuration;
    if (total.isFinite && keyframes.valueAt(total).isIdentity) return true;
    throw FlutterError.fromParts([
      ErrorSummary(
        'The keyframes of a MotionReaction ${total.isFinite ? 'end in '
                  '${keyframes.valueAt(total)}' : 'never end'}.',
      ),
      ErrorDescription(
        'A reaction leaves its child as it was: once the keyframes are over '
        'the child would jump back.',
      ),
      ErrorHint(
        'Give them a last stop of MotionPose.identity and a finite '
        'repeatCount. For a look that stays use a MotionPosed.',
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) => MotionScope(
    motion: _motion,
    child: MotionTransition(
      pose: _pose,
      alignment: widget.alignment,
      child: widget.child,
    ),
  );
}

final class _ReactionMotion({super.clock}) extends Motion {
  this {
    own(_effects);
    own(_runs);
  }

  final SymbolEffectMotion _effects = SymbolEffectMotion();
  final KeyframeRuns _runs = KeyframeRuns();

  MotionPose get pose => _effects.pose.compose(_runs.pose);

  void play(
    double t, {
    required SymbolEffect? effect,
    required MotionKeyframes<MotionPose>? keyframes,
  }) {
    advance(t);
    if (effect != null && _effects.queuedAs(effect) < KeyframeRuns.maxRuns) {
      _effects.add(t, effect);
    }
    if (keyframes != null) _runs.play(t, keyframes);
  }
}
