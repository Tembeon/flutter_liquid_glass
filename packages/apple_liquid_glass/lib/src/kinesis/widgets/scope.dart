import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/src/kinesis/motion/motion.dart';
import 'package:apple_liquid_glass/src/kinesis/motion/transaction.dart';
import 'package:apple_liquid_glass/src/kinesis/widgets/follow.dart';
import 'package:flutter/widgets.dart';

/// Holds [motion] on its clock while this widget is in the tree, so the
/// clock steps it whenever it moves, and gives it the motion preferences
/// of its place ([MotionTraitsOverride], else the platform and
/// `MediaQuery.disableAnimations`).
///
/// Under a muted `TickerMode` the scope lets go of the motion; the clock
/// still steps it while a selection of it has listeners. Nothing is lost,
/// because a motion is a function of its commands: shown again, it reads
/// where it would be.
///
/// See also:
///
///  * `Motion`, what it holds.
///  * [MotionClockScope], which gives a subtree its clock.
///  * [MotionTraitsOverride], which gives it motion preferences.
class MotionScope extends StatefulWidget {
  /// Holds [motion] for [child].
  const MotionScope({required this.motion, required this.child, super.key});

  /// The motion held.
  final Motion motion;

  /// The subtree that shows the motion.
  final Widget child;

  @override
  State<MotionScope> createState() => _MotionScopeState();
}

class _MotionScopeState extends State<MotionScope> {
  Motion? _held;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(MotionScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final motion = widget.motion;
    motion.traits = MotionTraitsOverride.of(context);
    final next = followsMotion(context) ? motion : null;
    if (identical(next, _held)) return;
    _held?.unretain();
    next?.retain();
    _held = next;
  }

  @override
  void dispose() {
    _held?.unretain();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Gives the motions under it these motion preferences instead of the
/// platform's.
///
/// SwiftUI: `.environment(\.accessibilityReduceMotion, ...)`. Flutter: a
/// `MediaQuery` that sets `disableAnimations`, which only adds to the
/// platform's preference.
///
/// See also:
///
///  * `MotionTraits`, the preferences.
///  * [MotionPlatformTraits], for what Flutter does not report.
///  * [MotionScope], which hands them to a motion.
class MotionTraitsOverride extends InheritedWidget {
  /// Gives [traits] to the motions in [child].
  const MotionTraitsOverride({
    required this.traits,
    required super.child,
    super.key,
  });

  /// The preferences the motions below read.
  final MotionTraits traits;

  /// The preferences at [context]: the nearest override, else the platform
  /// with `MediaQuery.disableAnimations`, with the Prefer Cross-Fade setting
  /// the nearest [MotionPlatformTraits] reports where they leave it unset.
  static MotionTraits of(BuildContext context) {
    final override = context
        .dependOnInheritedWidgetOfExactType<MotionTraitsOverride>();
    final traits =
        override?.traits ??
        MotionTraits.platform(
          disableAnimations:
              MediaQuery.maybeDisableAnimationsOf(context) ?? false,
        );
    final reported = context
        .dependOnInheritedWidgetOfExactType<_PlatformTraitsScope>()
        ?.prefersCrossFade;
    if (reported == null || traits.prefersCrossFadeSetting != null) {
      return traits;
    }
    return traits.copyWith(prefersCrossFade: reported);
  }

  @override
  bool updateShouldNotify(MotionTraitsOverride oldWidget) =>
      traits != oldWidget.traits;
}

/// Reports to [MotionTraitsOverride.of] below it a motion preference of the
/// platform that Flutter does not report: Prefer Cross-Fade Transitions
/// ([MotionTraits.prefersCrossFade]).
///
/// A null field keeps the enclosing report.
///
/// A host that reads the platform puts one around its app, as
/// `GlassPlatformScope` does; one deeper sets the preference for its
/// subtree, as `GlassTraitsOverride` does. Traits that set it themselves
/// keep their own.
///
/// See also:
///
///  * [MotionTraitsOverride], which reads the report.
///  * `MotionTraits.prefersCrossFade`, the preference reported.
class MotionPlatformTraits extends StatelessWidget {
  /// Reports [prefersCrossFade] to [child].
  const MotionPlatformTraits({
    required this.child,
    this.prefersCrossFade,
    super.key,
  });

  /// Prefer Cross-Fade Transitions as the platform reports it, or null where
  /// it reported nothing.
  final bool? prefersCrossFade;

  /// The subtree the report applies to.
  final Widget child;

  @override
  Widget build(BuildContext context) => _PlatformTraitsScope(
    prefersCrossFade:
        prefersCrossFade ??
        context
            .dependOnInheritedWidgetOfExactType<_PlatformTraitsScope>()
            ?.prefersCrossFade,
    child: child,
  );
}

class _PlatformTraitsScope extends InheritedWidget {
  const _PlatformTraitsScope({
    required this.prefersCrossFade,
    required super.child,
  });

  final bool? prefersCrossFade;

  @override
  bool updateShouldNotify(_PlatformTraitsScope oldWidget) =>
      prefersCrossFade != oldWidget.prefersCrossFade;
}

/// Gives the widgets under it the clock their motions run on.
///
/// A widget that makes motions or values reads the clock here once, when
/// it makes them, passes it to them (`Motion(clock: ...)`,
/// `MotionValue(..., clock: ...)`) and takes the time of its commands from
/// it (`clock.now`), also before it owns a motion. Without a scope the
/// clock is [MotionClock.instance]. A test or a replay drives a subtree on
/// a clock of its own, such as a `ManualMotionClock`, by putting it here.
/// Motions already made keep their clock when the scope's clock changes.
///
/// Flutter: the `vsync` a `State` hands its `AnimationController`s, for a
/// whole subtree at once.
///
/// See also:
///
///  * `MotionClock`, what it gives.
///  * `ManualMotionClock`, a clock a test moves.
///  * [MotionScope], which holds a motion on its clock.
class MotionClockScope extends InheritedWidget {
  /// Gives [clock] to the widgets in [child].
  const MotionClockScope({
    required this.clock,
    required super.child,
    super.key,
  });

  /// The clock the motions below run on.
  final MotionClock clock;

  /// The clock at [context]: the nearest scope's, else
  /// [MotionClock.instance].
  ///
  /// It makes no dependency, so a state may read it in `initState` and in
  /// its listeners.
  static MotionClock of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<MotionClockScope>()?.clock ??
      MotionClock.instance;

  @override
  bool updateShouldNotify(MotionClockScope oldWidget) => false;
}
