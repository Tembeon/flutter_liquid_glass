import 'package:apple_liquid_glass/kinesis/motion.dart';
import 'package:apple_liquid_glass/src/kinesis/motion/motion.dart';
import 'package:apple_liquid_glass/src/kinesis/widgets/follow.dart';
import 'package:flutter/foundation.dart';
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
class const MotionScope({
  /// The motion held.
  required final Motion motion,

  /// The subtree that shows the motion.
  required final Widget child,
  super.key,
}) extends StatefulWidget {
  /// Holds [motion] for [child].
  this;

  @override
  State<MotionScope> createState() => _MotionScopeState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<Motion>('motion', motion));
  }
}

class _MotionScopeState() extends State<MotionScope> {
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
/// A preference left null is the enclosing override's, else the platform's,
/// so an override can force Reduce Motion and keep the person's Prefer
/// Cross-Fade Transitions setting. A presentation shown from under it
/// (`showPresentation`) keeps them, in its motion and its content.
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
class const MotionTraitsOverride({
  /// The subtree the preferences apply to.
  required final Widget child,

  /// Whether the motions below move on their animations' Reduce Motion
  /// alternatives, or null to keep the enclosing preference.
  final bool? reduceMotion,

  /// Prefer Cross-Fade Transitions for the motions below, which counts only
  /// under Reduce Motion, or null to keep the enclosing setting, else what a
  /// [MotionPlatformTraits] reports.
  final bool? prefersCrossFade,
  super.key,
}) extends StatelessWidget {
  /// Gives the preferences it sets to the motions in [child].
  this;

  /// The preferences at [context]: each the nearest override's that sets it,
  /// else the platform's with `MediaQuery.disableAnimations`, and Prefer
  /// Cross-Fade the nearest [MotionPlatformTraits] report before the
  /// platform's.
  static MotionTraits of(BuildContext context) {
    final override = context
        .dependOnInheritedWidgetOfExactType<_TraitsOverrideScope>();
    return MotionTraits.platform(
      disableAnimations: MediaQuery.maybeDisableAnimationsOf(context) ?? false,
    ).copyWith(
      reduceMotion: override?.reduceMotion,
      prefersCrossFade:
          override?.prefersCrossFade ??
          context
              .dependOnInheritedWidgetOfExactType<_PlatformTraitsScope>()
              ?.prefersCrossFade,
    );
  }

  @override
  Widget build(BuildContext context) {
    final outer = context
        .dependOnInheritedWidgetOfExactType<_TraitsOverrideScope>();
    return _TraitsOverrideScope(
      reduceMotion: reduceMotion ?? outer?.reduceMotion,
      prefersCrossFade: prefersCrossFade ?? outer?.prefersCrossFade,
      child: child,
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        DiagnosticsProperty<bool>(
          'reduceMotion',
          reduceMotion,
          defaultValue: null,
        ),
      )
      ..add(
        DiagnosticsProperty<bool>(
          'prefersCrossFade',
          prefersCrossFade,
          defaultValue: null,
        ),
      );
  }
}

class const _TraitsOverrideScope({
  required final bool? reduceMotion,
  required final bool? prefersCrossFade,
  required super.child,
}) extends InheritedTheme {
  @override
  Widget wrap(BuildContext context, Widget child) => _TraitsOverrideScope(
    reduceMotion: reduceMotion,
    prefersCrossFade: prefersCrossFade,
    child: child,
  );

  @override
  bool updateShouldNotify(_TraitsOverrideScope oldWidget) =>
      reduceMotion != oldWidget.reduceMotion ||
      prefersCrossFade != oldWidget.prefersCrossFade;
}

/// Reports to [MotionTraitsOverride.of] below it a motion preference of the
/// platform that Flutter does not report: Prefer Cross-Fade Transitions
/// ([MotionTraits.prefersCrossFade]).
///
/// A null field keeps the enclosing report.
///
/// A host that reads the platform puts one around its app, as
/// `GlassPlatformScope` does; one deeper sets the preference for its
/// subtree, as `GlassTraitsOverride` does. A [MotionTraitsOverride] that
/// sets it keeps its own.
///
/// See also:
///
///  * [MotionTraitsOverride], which reads the report.
///  * `MotionTraits.prefersCrossFade`, the preference reported.
class const MotionPlatformTraits({
  /// The subtree the report applies to.
  required final Widget child,

  /// Prefer Cross-Fade Transitions as the platform reports it, or null where
  /// it reported nothing.
  final bool? prefersCrossFade,
  super.key,
}) extends StatelessWidget {
  /// Reports [prefersCrossFade] to [child].
  this;

  @override
  Widget build(BuildContext context) => _PlatformTraitsScope(
    prefersCrossFade:
        prefersCrossFade ??
        context
            .dependOnInheritedWidgetOfExactType<_PlatformTraitsScope>()
            ?.prefersCrossFade,
    child: child,
  );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      DiagnosticsProperty<bool>(
        'prefersCrossFade',
        prefersCrossFade,
        defaultValue: null,
      ),
    );
  }
}

class const _PlatformTraitsScope({
  required final bool? prefersCrossFade,
  required super.child,
}) extends InheritedTheme {
  @override
  Widget wrap(BuildContext context, Widget child) =>
      _PlatformTraitsScope(prefersCrossFade: prefersCrossFade, child: child);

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
/// What a build makes takes the new clock at its next build: a `Matched`'s
/// flight, a `MotionDriven`'s chain. An input region takes it at its next
/// touch. A presentation shown from under it (`showPresentation`) runs
/// on it, its content too.
///
/// Flutter: the `vsync` a `State` hands its `AnimationController`s, for a
/// whole subtree at once.
///
/// See also:
///
///  * `MotionClock`, what it gives.
///  * `ManualMotionClock`, a clock a test moves.
///  * [MotionScope], which holds a motion on its clock.
class const MotionClockScope({
  /// The clock the motions below run on.
  required final MotionClock clock,
  required super.child,
  super.key,
}) extends InheritedTheme {
  /// Gives [clock] to the widgets in [child].
  this;

  /// The clock at [context]: the nearest scope's, else
  /// [MotionClock.instance].
  ///
  /// It makes no dependency, so a state may read it in `initState` and in
  /// its listeners.
  static MotionClock of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<MotionClockScope>()?.clock ??
      MotionClock.instance;

  @override
  Widget wrap(BuildContext context, Widget child) =>
      MotionClockScope(clock: clock, child: child);

  @override
  bool updateShouldNotify(MotionClockScope oldWidget) => false;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DiagnosticsProperty<MotionClock>('clock', clock));
  }
}

/// The clock an input host stamps its touches and keys on: the nearest
/// [MotionClockScope]'s, read again at every use while nothing runs on it,
/// and kept while a touch or a timed reaction does, so one touch has one
/// time from its down to its up.
@internal
final class ScopedClock(
  final BuildContext _context,
  final bool Function() _busy,
) {
  MotionClock? _held;

  /// The clock now.
  MotionClock get clock {
    final held = _held;
    if (held != null && (_busy() || !_context.mounted)) return held;
    return _held = MotionClockScope.of(_context);
  }
}
