import 'package:apple_liquid_glass/motion/animation.dart';
import 'package:apple_liquid_glass/motion/input.dart';
import 'package:apple_liquid_glass/src/motion/widgets/scope.dart';
import 'package:flutter/gestures.dart' show Drag;
import 'package:flutter/widgets.dart';

export 'package:apple_liquid_glass/motion/input.dart' show DragInteraction;

/// What a drag of a scroll view asks of the container around it, which it
/// moves in place of the content: a sheet that comes down once its list is at
/// the top, a player that a flick of its lyrics puts away.
///
/// A delta is positive where the finger moves toward the content's start, down
/// on a list that starts at its top.
///
/// Most containers need none of their own: [ScrollHandoffController.drag]
/// hands the drag to the `DragInteraction` that moves the container elsewhere.
///
/// UIKit: what a sheet does with the scroll view inside it.
///
/// See also:
///
///  * [ScrollHandoffController], which asks it.
abstract base class ScrollHandoff() {
  /// Creates a container that answers the drags of a scroll view.
  this;

  /// Whether a drag of the scroll view at [position] that the container
  /// does not hold yet moves the container by [delta] in place of the
  /// content; `begins` for the drag's first move.
  bool takes(ScrollPosition position, double delta, {required bool begins});

  /// Whether the container goes on holding a drag it holds as the finger
  /// moves by [delta]; once it lets go, the content scrolls by [delta].
  bool keeps(double delta);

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
  /// release can close: no finger let go of it.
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
///  * [ScrollHandoff], for a container that decides by itself which drags it
///    takes.
///  * `DragInteraction`, which moves the container where nothing scrolls.
base class ScrollHandoffController(
  /// What the drags of the scroll view ask.
  final ScrollHandoff handoff,
) extends ScrollController {
  /// Creates a controller whose scroll view asks [handoff] at every move.
  this;

  /// Creates a controller that hands drags to [drag], whose callbacks hear
  /// them as they hear a finger beside the scroll view.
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
  factory ScrollHandoffController.drag(
    DragInteraction drag, {
    bool Function()? isAway,
  }) => ScrollHandoffController(_DragHandoff(drag, isAway));

  bool _disposed = false;

  // A scroll view that goes under the finger lets the container go.
  void _dropped() {
    // After the frame: the tree is locked while it drops the scroll view, and
    // what hears of the end may rebuild it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_disposed) handoff.cancel();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _HandoffPosition(
    controller: this,
    physics:
        physics is NeverScrollableScrollPhysics || !handoff.takesShortContent
        ? physics
        : physics.applyTo(const AlwaysScrollableScrollPhysics()),
    context: context,
    oldPosition: oldPosition,
  );
}

/// A handoff to the callbacks of a [DragInteraction].
final class _DragHandoff(
  final DragInteraction drag,
  final bool Function()? isAway,
) extends ScrollHandoff {
  // The finger's travel since the pull began, toward the content's start.
  double _travel = 0;
  AxisDirection _direction = AxisDirection.down;
  late MotionClock _clock;
  bool _started = false;

  @override
  bool get takesShortContent => true;

  bool get _away => isAway?.call() ?? false;

  @override
  bool takes(ScrollPosition position, double delta, {required bool begins}) {
    if (delta == 0) return false;
    if (!_away && (delta < 0 || position.pixels > position.minScrollExtent)) {
      return false;
    }
    _direction = position.axisDirection;
    _clock = MotionClockScope.of(position.context.storageContext);
    _travel = 0;
    return true;
  }

  // A move that ends the pull brings the container back to where it began,
  // before the content scrolls.
  @override
  bool keeps(double delta) {
    if (_travel + delta > 0 || _away) return true;
    if (_travel > 0) {
      _travel = 0;
      drag.onUpdate?.call(_details());
    }
    return false;
  }

  @override
  bool dragBy(double delta) {
    if (!_started) {
      _started = true;
      drag.onStart?.call(_details());
    }
    _travel += delta;
    drag.onUpdate?.call(_details());
    return true;
  }

  @override
  void release(double velocity) {
    if (!_started) return;
    _started = false;
    drag.onEnd?.call(_details(velocity: -velocity));
  }

  @override
  void cancel() {
    final onCancel = drag.onCancel;
    if (onCancel == null) return release(0);
    if (!_started) return;
    _started = false;
    onCancel(_clock.now);
  }

  DragInteractionDetails _details({double velocity = 0}) =>
      DragInteractionDetails(
        time: _clock.now,
        translation: _alongScroll(_travel),
        velocity: _alongScroll(velocity),
        heldStill: velocity == 0,
      );

  Offset _alongScroll(double toStart) => switch (_direction) {
    AxisDirection.down => Offset(0, toStart),
    AxisDirection.up => Offset(0, -toStart),
    AxisDirection.right => Offset(toStart, 0),
    AxisDirection.left => Offset(-toStart, 0),
  };
}

class _HandoffPosition({
  required final ScrollHandoffController controller,
  required super.physics,
  required super.context,
  super.oldPosition,
}) extends ScrollPositionWithSingleContext {
  ScrollHandoff get handoff => controller.handoff;

  // Whether the container follows this position's drag.
  bool _holds = false;
  bool _begins = false;

  // A scroll view makes its position anew when its physics or its scroll
  // behavior change, and the drag goes on in the new one.
  @override
  void absorb(ScrollPosition other) {
    super.absorb(other);
    if (other is! _HandoffPosition || other.controller != controller) return;
    _holds = other._holds;
    _begins = other._begins;
    other._holds = false;
  }

  @override
  Drag drag(DragStartDetails details, VoidCallback dragCancelCallback) {
    _begins = true;
    return super.drag(details, dragCancelCallback);
  }

  @override
  void applyUserOffset(double delta) {
    final begins = _begins;
    if (delta != 0) _begins = false;
    if (_holds && !handoff.keeps(delta)) {
      _letGo(0);
      super.applyUserOffset(delta);
      return;
    }
    if (_holds || handoff.takes(this, delta, begins: begins)) {
      _holds = handoff.dragBy(delta);
      return;
    }
    super.applyUserOffset(delta);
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
      handoff.cancel();
    }
    super.beginActivity(newActivity);
  }

  void _letGo(double velocity) {
    if (!_holds) return;
    _holds = false;
    handoff.release(velocity);
  }

  @override
  void dispose() {
    if (_holds) controller._dropped();
    super.dispose();
  }
}
