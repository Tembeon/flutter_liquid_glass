import 'dart:math' as math;

import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion/widgets/scope.dart';
import 'package:apple_liquid_glass/src/motion/widgets/scroll.dart';
import 'package:flutter/gestures.dart' show Drag;
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

export 'package:apple_liquid_glass/motion/input.dart' show DragInteraction;

/// What a drag of a scroll view asks of the container around it, which it
/// moves in place of the content: a sheet that comes down once its list is at
/// the top, a player that a flick of its lyrics puts away.
///
/// A delta is positive where the finger moves toward the content's start, down
/// on a list that starts at its top. A move that brings the content to its
/// start, or the container to where the content goes on, is shared between
/// them: the container answers with its part of the move, and the content
/// scrolls by the rest.
///
/// Most containers need none of their own: [ScrollHandoff.drag] hands the drag
/// to the `DragInteraction` that moves the container elsewhere.
///
/// UIKit: what a sheet does with the scroll view inside it.
///
/// See also:
///
///  * `ScrollHandoffRegion`, which asks it for every scroll view inside.
///  * [ScrollHandoffController], which asks it for its own.
abstract base class ScrollHandoff() {
  /// Creates a container that answers the drags of a scroll view.
  this;

  /// Hands drags to [drag], whose callbacks hear them as they hear a finger
  /// beside the scroll view.
  ///
  /// The content goes first. A finger that moves toward the content's start
  /// once the content stands there pulls [drag] instead, until it has come
  /// back to where the pull began; then the content scrolls again. While
  /// [isAway] answers true, the container is away from its place, still flying
  /// there for one, and a drag moves it wherever the content stands.
  ///
  /// The details hold the time of the frame, the translation since the pull
  /// began, and on release the velocity, both along the scroll's axis. Their
  /// positions stay zero. A pull that the scroll view takes back ends in
  /// [DragInteraction.onEnd] with no velocity; one that ends without a release,
  /// as the app scrolls the scroll view or takes it away under the finger, in
  /// [DragInteraction.onCancel], or in [DragInteraction.onEnd] too where [drag]
  /// has none.
  factory ScrollHandoff.drag(
    DragInteraction drag, {
    bool Function()? isAway,
  }) => _DragHandoff(drag, isAway);

  /// Hands on nothing: every drag scrolls the content.
  static final ScrollHandoff none = _NoHandoff();

  /// How much of [delta] the container takes from a drag of the scroll view at
  /// [position] that it does not hold yet: 0 to leave the drag to the content,
  /// [delta] to move by all of it, or a part, once the content has scrolled by
  /// the rest. `begins` for the drag's first move.
  double takes(ScrollPosition position, double delta, {required bool begins});

  /// How much of [delta] the container takes from a drag that it holds: all of
  /// it to go on holding the drag. With less it moves by that much and lets go,
  /// and the content scrolls by the rest.
  double keeps(double delta);

  /// Moves the container by [delta] of a drag it holds; false once the
  /// container no longer follows the drag.
  bool dragBy(double delta);

  /// The drag the container held ended at [velocity], the scroll's, in
  /// pixels a second, negative where a delta is positive: 0 when it was
  /// cancelled or handed back to the content.
  void release(double velocity);

  /// The drag the container held is gone while its finger may still be down:
  /// the app scrolled the scroll view under it, or took it away.
  ///
  /// It is a [release] at no speed unless overridden, as by a container that a
  /// release can close: no finger let go of it. Where the container goes with
  /// the scroll view, it hears so once it has gone.
  void cancel() => release(0);

  /// Whether a scroll view whose content fits still takes drags, to hand
  /// them on.
  bool get takesShortContent;
}

/// The controller of a scroll view whose drags move what lies around it: one
/// finger pulls the container, and on the way back scrolls the content.
///
/// Give it to the scroll view, or to a `PrimaryScrollController` above it, and
/// dispose of it with the state that made it.
///
/// ```dart
/// late final _pull = DragInteraction(
///   axis: Axis.vertical,
///   onStart: (drag) => card.grab(drag.time),
///   onUpdate: (drag) => card.pull(drag.time, drag.translation.dy),
///   onEnd: (drag) => card.release(drag.time, drag.velocity.dy),
/// );
/// late final _scroll = ScrollHandoffController.drag(_pull);
///
/// Widget build(BuildContext context) => InputRegion(
///   interactions: [_pull],
///   child: Column(
///     children: [
///       const Header(),
///       Expanded(child: ListView(controller: _scroll, children: rows)),
///     ],
///   ),
/// );
/// ```
///
/// See also:
///
///  * `ScrollHandoffRegion`, which needs no controller and hands on the drags
///    of every scroll view inside.
///  * [ScrollHandoff], for a container that decides by itself which drags it
///    takes.
///  * `DragInteraction`, which moves the container where nothing scrolls.
base class ScrollHandoffController(
  /// What the drags of the scroll view ask.
  final ScrollHandoff handoff,
) extends ScrollController {
  /// Creates a controller whose scroll view asks [handoff] at every move.
  this;

  /// Creates a controller that hands drags to [drag], as [ScrollHandoff.drag]
  /// does.
  factory ScrollHandoffController.drag(
    DragInteraction drag, {
    bool Function()? isAway,
  }) => ScrollHandoffController(ScrollHandoff.drag(drag, isAway: isAway));

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => HandoffScrollPosition(
    controller: this,
    physics:
        physics is NeverScrollableScrollPhysics || !handoff.takesShortContent
        ? physics
        : physics.applyTo(const AlwaysScrollableScrollPhysics()),
    context: context,
    oldPosition: oldPosition,
  );
}

/// Where a `ScrollHandoffRegion` stands, which has the drags along [axis] of
/// the scroll views in [child].
@internal
class const ScrollHandoffScope({
  /// The region.
  required final Object region,

  /// The axis of the scroll views whose drags it has.
  required final Axis axis,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// The region that has the drags of [scrollable], the nearest around it along
  /// its axis, or null where none stands [within] it.
  static Object? around(ScrollableState scrollable, {BuildContext? within}) {
    final axis = scrollable.position.axis;
    Object? found;
    scrollable.context.visitAncestorElements((element) {
      if (identical(element, within)) return false;
      if (element.widget
          case ScrollHandoffScope(
            :final region,
            axis: final along,
          )
          when along == axis) {
        found = region;
        return false;
      }
      return true;
    });
    return found;
  }

  @override
  bool updateShouldNotify(ScrollHandoffScope oldWidget) => false;
}

/// The handoff of content that keeps its drags.
final class _NoHandoff() extends ScrollHandoff {
  @override
  bool get takesShortContent => false;

  @override
  double takes(ScrollPosition position, double delta, {required bool begins}) =>
      0;

  @override
  double keeps(double delta) => 0;

  @override
  bool dragBy(double delta) => false;

  @override
  void release(double velocity) {}
}

/// A handoff to the callbacks of a [DragInteraction].
final class _DragHandoff(
  final DragInteraction drag,
  final bool Function()? isAway,
) extends ScrollHandoff {
  // The finger's travel since the pull began, toward the content's start.
  double _travel = 0;
  // The travel at which the container is in its place, null until that is known
  // of one that was away as the pull began.
  double? _home;
  AxisDirection _direction = AxisDirection.down;
  late MotionClock _clock;
  bool _started = false;

  @override
  bool get takesShortContent => true;

  bool get _away => isAway?.call() ?? false;

  @override
  double takes(ScrollPosition position, double delta, {required bool begins}) {
    final away = _away;
    final taken = away
        ? delta
        : math.max<double>(
            0,
            delta - math.max(0, position.pixels - position.minScrollExtent),
          );
    if (taken == 0) return 0;
    _direction = position.axisDirection;
    _clock = MotionClockScope.of(position.context.storageContext);
    _travel = 0;
    _home = away ? null : 0;
    return taken;
  }

  @override
  double keeps(double delta) {
    final home = _home ??= _away ? null : _travel;
    return home == null ? delta : math.max(delta, math.min(0, home - _travel));
  }

  @override
  bool dragBy(double delta) {
    if (!_started) {
      _started = true;
      final details = _details();
      tellApp(() => drag.onStart?.call(details));
    }
    _travel += delta;
    _moved();
    return true;
  }

  void _moved() {
    final details = _details();
    tellApp(() => drag.onUpdate?.call(details));
  }

  @override
  void release(double velocity) {
    if (!_started) return;
    _started = false;
    final details = _details(velocity: -velocity);
    tellApp(() => drag.onEnd?.call(details));
  }

  @override
  void cancel() {
    final onCancel = drag.onCancel;
    if (onCancel == null) return release(0);
    if (!_started) return;
    _started = false;
    final now = _clock.now;
    tellApp(() => onCancel(now));
  }

  DragInteractionDetails _details({double velocity = 0}) =>
      DragInteractionDetails(
        time: _clock.now,
        translation: _alongScroll(_travel),
        velocity: _alongScroll(velocity),
        heldStill: velocity == 0,
      );

  Offset _alongScroll(double toStart) => offsetAlong(_direction, toStart);
}

/// Whether a drag of a scroll view that began with [details] is one of its
/// content, which a container may take.
///
/// A gesture on the content says what kind of pointer it has. A scroll bar
/// that drags the scroll view by its thumb says none: the thumb goes against
/// the content, and is no way to pull what holds it.
@internal
bool isDragOfContent(DragStartDetails details) => details.kind != null;

/// The position of a scroll view whose drags its container may take
/// ([ScrollHandoff]).
@internal
class HandoffScrollPosition({
  required final ScrollHandoffController controller,
  required super.physics,
  required super.context,
  super.oldPosition,
}) extends ScrollPositionWithSingleContext {
  ScrollHandoff get handoff => controller.handoff;

  // Whether the container follows this position's drag.
  bool _holds = false;
  bool _begins = false;
  bool _asks = false;

  // A scroll view makes its position anew when its physics or its scroll
  // behavior change, and the drag goes on in the new one.
  @override
  void absorb(ScrollPosition other) {
    super.absorb(other);
    if (other is! HandoffScrollPosition || other.controller != controller) {
      return;
    }
    _holds = other._holds;
    _begins = other._begins;
    _asks = other._asks;
    other._holds = false;
  }

  @override
  Drag drag(DragStartDetails details, VoidCallback dragCancelCallback) {
    _begins = true;
    _asks = isDragOfContent(details);
    return super.drag(details, dragCancelCallback);
  }

  @override
  void applyUserOffset(double delta) {
    final begins = _begins;
    if (delta != 0) _begins = false;
    if (_holds) {
      final kept = handoff.keeps(delta);
      if (kept != 0) _holds = handoff.dragBy(kept);
      if (kept == delta) return;
      _letGo(0);
      super.applyUserOffset(delta - kept);
      return;
    }
    final taken = _asks ? handoff.takes(this, delta, begins: begins) : 0.0;
    if (taken != delta) super.applyUserOffset(delta - taken);
    if (taken != 0) _holds = handoff.dragBy(taken);
  }

  @override
  void goBallistic(double velocity) {
    if (_holds) {
      _letGo(velocity);
      super.goBallistic(0);
      return;
    }
    super.goBallistic(velocity);
  }

  // A scroll the app starts under the finger ends the drag without
  // [goBallistic].
  @override
  void beginActivity(ScrollActivity? newActivity) {
    if (_holds) {
      _holds = false;
      tellApp(handoff.cancel);
    }
    super.beginActivity(newActivity);
  }

  void _letGo(double velocity) {
    if (!_holds) return;
    _holds = false;
    tellApp(() => handoff.release(velocity));
  }

  @override
  void dispose() {
    if (_holds) tellApp(handoff.cancel);
    super.dispose();
  }
}
