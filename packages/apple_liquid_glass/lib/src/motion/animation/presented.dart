import 'package:apple_liquid_glass/src/motion/animation/animation.dart';
import 'package:apple_liquid_glass/src/motion/animation/motion.dart';
import 'package:apple_liquid_glass/src/motion/animation/presence.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show AxisDirection;

/// What a presentation shell needs from the motion it presents: where it
/// stands, and the two commands, at stamped times.
///
/// The shell opens the motion at the commit's time, starts its leave at
/// the dismissal's, completes the push once [presence] is
/// [PresenceStatus.shown] and ends once it is [PresenceStatus.hidden]
/// after a leave. The motion keeps no lifecycle flag of its own.
///
/// See also:
///
///  * [PresentedProgress], a ready implementation.
///  * [PredictiveBack], for a motion Android's back gesture drives.
///  * [PulledOpen], for a motion a finger opens.
///  * `Presentation`, which holds the motion.
base mixin Presented on Motion {
  /// Where the presentation stands at [now].
  ///
  /// One that turns to [PresenceStatus.leaving] by itself is dismissed, and
  /// the content of a dismissed presentation takes no touch, unless the
  /// presentation is catchable (`Presentation.catchable`): then it is dismissed
  /// once it is [PresenceStatus.hidden], and a finger can catch it on its way
  /// there.
  PresenceStatus get presence;

  /// Opens the presentation at [t].
  void open(double t);

  /// Starts leaving at [t]; false when nothing is shown, which ends the
  /// presentation at once.
  bool leave(double t);

  /// Starts leaving at [t] as [leave] does, because the page it was shown from
  /// goes, popped or under another page: what it grew out of moves away, or is
  /// covered.
  ///
  /// A `PresentationPortal` tells it, and a `PresentationRoute` that
  /// `leavesWithPlace`, which does also where what it was shown from leaves the
  /// tree. It is the same [leave] unless a motion says otherwise.
  bool leaveWithPage(double t) => leave(t);

  /// Whether the presentation's source hides while it shows: a motion that
  /// does not grow out of its source leaves it in place, one that does not go
  /// back into it shows it at once, and one that does hides it then.
  ///
  /// Read as the presentation commits, once its traits are set, as a finger
  /// takes it (`PresentationHandle.beginInteraction`), which only hides the
  /// source, and as it starts to leave.
  bool get hidesSource => true;

  /// How much of a source it hides ([hidesSource]) shows in its place at
  /// [now], from 0 to 1: nothing, unless the presentation leaves without going
  /// back into it, and it comes back there by degrees, or comes and goes in
  /// place and stands for it only under a finger.
  double get sourceShown => 0;
}

/// A presented motion that Android's predictive back gesture drives, as a
/// drag of the content that dismisses it does: the shell hands it the
/// gesture's progress while the finger moves, then commits or cancels.
///
/// The shell decides when the gesture starts (a route's
/// `PresentationRouteMixin.popGestureEnabled`); when it does not, and for a
/// motion without this mixin, the gesture's end is a plain Back. A portal
/// does not start it; Back closes a portal.
///
/// While the gesture moves it, the motion's [presence] stays toward shown:
/// a presence that turns to [PresenceStatus.leaving] is the motion leaving
/// on its own, which dismisses the presentation at once.
///
/// See also:
///
///  * [Presented], the contract it adds to.
///  * `PresentationRouteMixin.popGestureEnabled`, which decides when the
///    gesture starts.
base mixin PredictiveBack on Presented {
  /// A back gesture starts at [t]: until [backEnded] the presentation
  /// follows [backMoved] instead of its own course.
  void backStarted(double t);

  /// The gesture stands at [progress] at [t]: 0 where it started, 1 at the
  /// far end, as Android reports it.
  void backMoved(double t, double progress);

  /// The gesture ends at [t] with [velocity], its progress per second.
  ///
  /// When [commits], the Back dismissal's [leave] follows at the same
  /// time and continues from where the gesture left the presentation, with
  /// that velocity. Otherwise the presentation returns to rest open; the
  /// shell shows what is below until it settles.
  void backEnded(double t, {required bool commits, required double velocity});
}

/// A presented motion that a finger opens: the pull that shows the
/// presentation goes on into it, and may turn back at any moment.
///
/// The finger pulls the source the presentation grows out of. The shell tells
/// the motion so as it commits, before [open]; the source hands it the
/// finger's travel, and asks as the finger lifts whether it opens. A motion
/// without this mixin, or one that answers false to [pullStarted], opens as
/// after a tap.
///
/// While the finger holds it, the motion's [presence] stays
/// [PresenceStatus.opening], wherever the finger stands: one that turns to
/// [PresenceStatus.shown] hides what is below for good, and one that turns to
/// [PresenceStatus.leaving] dismisses the presentation.
///
/// See also:
///
///  * [Presented], the contract it adds to.
///  * [PredictiveBack], a gesture that closes the presentation.
///  * `GlassZoomSource.pullToOpen`, the source that is pulled.
base mixin PulledOpen on Presented {
  /// A finger opens the presentation toward [direction] on the screen from
  /// [t]: called before [open], which leaves the presentation at its source.
  ///
  /// False where the motion opens by itself, as one that does not grow out of
  /// its source: it hears nothing more of the finger then.
  bool pullStarted(double t, AxisDirection direction);

  /// Whether the finger still holds it: from [pullStarted] to [pullEnded] or
  /// [leave].
  bool get isPulled;

  /// The finger has gone [travel] toward the pull's direction at [t], in
  /// logical pixels; negative on the far side of where it began.
  void pullMoved(double t, double travel);

  /// Whether a finger that lifts at [velocity] opens the presentation, in
  /// logical pixels a second toward the pull's direction, 0 for one that
  /// rested before it lifted.
  bool pullOpens(double velocity);

  /// The finger let the presentation go at [t], and it opens the rest of the
  /// way; where it goes back into its source, [leave] comes instead.
  void pullEnded(double t);
}

/// A presentation that rides one progress from 0, hidden, to 1, shown.
///
/// [open] moves the progress to 1 on the open animation and [leave] to 0 on
/// the leave animation, each from where it stands, a spring with its
/// velocity. Android's predictive back holds the progress at 1 minus the
/// gesture's progress; a commit leaves from there with the gesture's
/// velocity, a cancel returns on the open animation.
///
/// A finger moves it with [hold] and lets go with [release]. With
/// `Presentation.catchable` it can take hold of it again wherever it is:
///
/// ```dart
/// late final drag = DragInteraction(
///   axis: Axis.vertical,
///   onStart: (drag) => motion.hold(drag.time, from = motion.progress),
///   onUpdate: (drag) =>
///       motion.hold(drag.time, from - drag.translation.dy / height),
///   onEnd: (drag) => motion.release(
///     drag.time,
///     shown: drag.velocity.dy < 0,
///     velocity: -drag.velocity.dy / height,
///   ),
///   onCancel: (t) => motion.release(t, shown: true),
/// );
/// ```
///
/// See also:
///
///  * [Presented], the contract it implements.
///  * [Presence], a progress of the same kind for any part.
abstract base class PresentedProgress({
  required MotionAnimation openAnimation,
  MotionAnimation? leaveAnimation,
  ValueGetter<double>? restDistance,
  super.clock,
}) extends Motion with Presented, PredictiveBack {
  /// Creates a hidden presentation that opens on [openAnimation] and leaves
  /// on [leaveAnimation] ([openAnimation] when null).
  ///
  /// [restDistance] is its [Presence]'s.
  this {
    _presence = own(
      Presence(
        openAnimation: openAnimation,
        leaveAnimation: leaveAnimation,
        restDistance: restDistance,
      ),
    );
  }

  late final Presence _presence;
  bool _held = false;

  /// Whether a finger holds the presentation ([hold]), which is up as long as
  /// it does.
  bool get isHeld {
    final _ = now;
    return _held;
  }

  @override
  bool get holds => _held;

  @override
  bool get restsHeld => _held;

  @override
  PresenceStatus get presence => switch (_presence.status) {
    _ when _held => PresenceStatus.opening,
    PresenceStatus.shown => PresenceStatus.of(shown: true, settled: isSettled),
    final status => status,
  };

  @override
  @mustCallSuper
  void open(double t) {
    advance(t);
    // A finger may pull the presentation out before it is presented.
    if (!_held) _presence.open(t);
  }

  @override
  @mustCallSuper
  bool leave(double t) {
    advance(t);
    _held = false;
    _presence.leave(t);
    return true;
  }

  /// A finger holds the presentation at [progress] from [t] on, 0 hidden to 1
  /// shown, until [release] or [leave].
  ///
  /// Held before it is presented, as by the finger that pulls it out, it stays
  /// in the finger as it opens.
  void hold(double t, double progress) {
    advance(t);
    if (!_held) {
      _held = true;
      changed();
    }
    _presence.hold(t, progress);
  }

  /// The finger lets go at [t] with [velocity], the progress per second, and
  /// the presentation goes on to [shown] or away from where it is.
  void release(double t, {required bool shown, double velocity = 0}) {
    advance(t);
    if (!_held) return;
    _held = false;
    _presence.setVelocity(t, velocity);
    shown ? _presence.open(t) : _presence.leave(t);
    changed();
  }

  /// The progress at [now]: 0 hidden, 1 shown, past either on a bouncy
  /// spring.
  double get progress => _presence.progress;

  /// The opacity of the presentation: [progress] within 0 and 1.
  double get opacity => _presence.opacity;

  @override
  void backStarted(double t) => advance(t);

  @override
  void backMoved(double t, double progress) {
    advance(t);
    _presence.hold(t, 1 - progress.clamp(0.0, 1.0));
  }

  @override
  void backEnded(double t, {required bool commits, required double velocity}) {
    advance(t);
    _presence.setVelocity(t, -velocity);
    if (!commits) _presence.open(t);
  }
}
