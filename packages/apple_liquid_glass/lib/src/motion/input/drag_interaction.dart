import 'dart:math' as math;

import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_event.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_input.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Details of a drag at one input.
///
/// See also:
///
///  * [DragInteraction], whose callbacks hear them.
///  * `PanVelocityTracker`, which measures the velocity of a release.
@immutable
final class const DragInteractionDetails({
  /// The input's motion time.
  required final double time,

  /// The travel since the slop, along the drag's axis when it has one.
  required final Offset translation,

  /// The finger's velocity at the release, in logical pixels per second;
  /// zero before it.
  ///
  /// It is the speed of the finger's last moves also when the finger rested
  /// before it lifted, as UIKit's pan reports it. Where a rest means "leave it
  /// here", take zero while [heldStill].
  required final Offset velocity,

  /// Whether the finger stayed still before the release
  /// ([PointerUpInput.heldStill]); false before it.
  final bool heldStill = false,

  /// Where the finger touched, before the slop, in the coordinates the drag
  /// measures in: the region's, or global ones ([DragInteraction.global]),
  /// mirrored where the travel is ([DragInteraction.followsTextDirection]).
  final Offset startPosition = Offset.zero,

  /// Where the finger is, in the coordinates of [startPosition]: off the
  /// drag's axis too.
  final Offset position = Offset.zero,
}) {
  /// Describes a drag at [time].
  this;
}

/// A finger dragging past a slop.
///
/// UIKit: `UIPanGestureRecognizer`. SwiftUI: `DragGesture`. Flutter:
/// `PanGestureRecognizer`.
///
/// Travel counts from past the slop. The drag holds the touch once it
/// starts, unless a scroll view around the region scrolls along its
/// [axis]. A scroll view inside the region that scrolls along the [axis]
/// takes the touches that land on it first, and a `ScrollHandoffRegion` with
/// a `ScrollHandoff.drag` hands them back at the content's start. With
/// [followsTextDirection], a right-to-left touch is heard mirrored, so the
/// travel follows the reading direction. Feed the travel to a `RubberBand`
/// and a release to a `Projection`.
///
/// A drag that scales the box its region lies in, as a sheet does under the
/// finger, measures in [global] coordinates.
///
/// Two fingers on a trackpad drag as a finger on the screen does, from where
/// the mouse pointer is, unless [trackpadPans] is false. A mouse that drags
/// over text it selects in the region selects it and drags nothing
/// ([PointerDownInput.selectsText]).
///
/// See also:
///
///  * [DragInteractionDetails], what its callbacks hear.
///  * `FollowInteraction`, which hears a pointer without claiming it.
///  * `PanVelocityTracker`, the velocity a lift reports.
base class DragInteraction({
  super.role,

  /// The axis the drag follows, or null for any direction.
  final Axis? axis,

  /// How far the finger travels before the drag starts, once the arena
  /// gave the region the touch ([PointerAcceptedInput]).
  final double slop = InteractionSession.panHysteresis,

  /// Whether the drag takes touches from the controls inside its region
  /// ([Interaction.contendsWithControls]): while another gesture still
  /// competes for the touch, it starts past the farther of [slop] and the
  /// arena's slop.
  @override final bool contendsWithControls = false,

  /// Whether the drag measures the finger in global coordinates
  /// ([PointerDownInput.globalPosition]) instead of its region's: for a region
  /// drawn scaled, whose scale at the touch would scale the travel.
  ///
  /// A region that only moves needs none: the drag keeps the coordinates the
  /// region had when the finger touched it.
  ///
  /// Global positions are not mirrored.
  final bool global = false,

  /// Whether the travel follows the reading direction: the drag hears its
  /// touch through the touch's [PointerDownInput.readingMirror], region
  /// positions only.
  final bool followsTextDirection = false,

  /// Whether a two-finger pan of a trackpad drags too
  /// ([InputKind.trackpadPan]), as it moves a sheet or swipes a row. A
  /// thumb, a knob or a handle, which the mouse grabs, takes none.
  ///
  /// UIKit: `UIPanGestureRecognizer.allowedScrollTypesMask`. Flutter:
  /// `GestureRecognizer.supportedDevices`.
  final bool trackpadPans = true,

  /// Whether the drag starts, asked on the move that takes the finger past the
  /// [slop], with that move's details; always when null.
  ///
  /// One that does not has failed, and leaves the touch to what lies around the
  /// region, whichever way the finger goes from there: a card that is swept
  /// aside one way alone starts where `details.translation.dx` is below zero,
  /// and a page's swipe back takes the others.
  ///
  /// It only answers, and starts nothing itself: a drag that contends with the
  /// controls around it ([contendsWithControls]) asks more than once about the
  /// same move.
  ///
  /// UIKit: `UIGestureRecognizerDelegate.gestureRecognizerShouldBegin`.
  final bool Function(DragInteractionDetails details)? canStart,

  /// Called when the drag starts.
  final ValueChanged<DragInteractionDetails>? onStart,

  /// Called on every move of a started drag.
  final ValueChanged<DragInteractionDetails>? onUpdate,

  /// Called on the release of a started drag.
  final ValueChanged<DragInteractionDetails>? onEnd,

  /// Called when a started drag ends without a release, with the time.
  ///
  /// It is called too as the region leaves the tree under the finger, when its
  /// `BuildContext` can no longer look anything up: only send the value home.
  final void Function(double t)? onCancel,
}) extends Interaction {
  /// Creates a drag along [axis], or free when [axis] is null, past
  /// [InteractionSession.panHysteresis].
  this;

  int? _pointer;
  Offset _origin = Offset.zero;
  ReadingMirror _mirror = ReadingMirror.none;
  bool _started = false;
  bool _accepted = false;
  Set<Axis> _scrollAxes = const {};
  // Whether a scroll view under the finger scrolls along the axis.
  bool _yields = false;
  // The touch, while a gesture around may go before a drag of its kind.
  PointerDownInput? _waits;

  @override
  Set<InputKind> get takes => trackpadPans
      ? const {InputKind.pointer, InputKind.trackpadPan}
      : const {InputKind.pointer};

  @override
  bool get dragged => _started;

  @override
  Set<Axis> get dragAxes => switch (axis) {
    final axis? => {axis},
    null => const {Axis.horizontal, Axis.vertical},
  };

  // The slop the drag started past: winning the arena later does not
  // shorten a travel that is already under way.
  double? _startSlop;
  double _arenaSlop = 0;

  double get _slop {
    if (_startSlop case final started?) return started;
    return _accepted || !(contendsWithControls || _yields)
        ? slop
        : math.max(slop, _arenaSlop);
  }

  Offset _at(Offset local, Offset globalPosition) =>
      global ? globalPosition : local;

  Offset _along(Offset delta) => switch (axis) {
    Axis.horizontal => Offset(delta.dx, 0),
    Axis.vertical => Offset(0, delta.dy),
    null => delta,
  };

  Offset _travel(Offset at) {
    final delta = _along(at - _origin);
    final distance = delta.distance;
    if (distance <= _slop) return Offset.zero;
    return delta * ((distance - _slop) / distance);
  }

  DragInteractionDetails _detailsOf(PointerMoveInput move) {
    final local = _mirror.map(move);
    final at = _at(local.position, local.globalPosition);
    return DragInteractionDetails(
      time: move.time,
      translation: _travel(at),
      velocity: Offset.zero,
      startPosition: _origin,
      position: at,
    );
  }

  bool _mayStart(DragInteractionDetails details) =>
      askApp(() => canStart?.call(details) ?? true, otherwise: true);

  @override
  bool contendsAt(PointerMoveInput move) {
    if (!super.contendsAt(move)) return false;
    if (_started || canStart == null || move.pointer != _pointer) return true;
    final details = _detailsOf(move);
    return details.translation == Offset.zero || _mayStart(details);
  }

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerDownInput():
        if (_pointer != null || !accepts(input)) return InteractionUpdate.none;
        _pointer = input.pointer;
        _started = false;
        _accepted = false;
        _startSlop = null;
        _arenaSlop = input.arenaSlop;
        _scrollAxes = input.scrollAxes;
        _waits = role == .gesture && axis != Axis.vertical ? input : null;
        // A touch that a gesture before this one held is the region's already.
        _yields =
            input.time == input.contactTime &&
            axis != null &&
            input.innerScrollAxes.contains(axis);
        _mirror = followsTextDirection
            ? input.readingMirror
            : ReadingMirror.none;
        final local = _mirror.map(input);
        _origin = _at(local.position, local.globalPosition);
        return InteractionUpdate.none;
      case PointerAcceptedInput() when input.pointer == _pointer:
        _accepted = true;
        return InteractionUpdate.none;
      case PointerMoveInput() when input.pointer == _pointer:
        final details = _detailsOf(input);
        if (!_started) {
          if (details.translation == Offset.zero) return InteractionUpdate.none;
          if (_waits?.waitsForGestureAround ?? false) {
            // Let go later, it starts from where the finger is then.
            _startSlop = _along(details.position - _origin).distance;
            return InteractionUpdate.none;
          }
          if (!_mayStart(details)) {
            _pointer = null;
            return const InteractionUpdate(fails: true);
          }
          _started = true;
          _startSlop = _slop;
          tellApp(() => onStart?.call(details));
          final holds = axis == null || !_scrollAxes.contains(axis);
          return InteractionUpdate(verdict: holds ? .recognized : .none);
        }
        tellApp(() => onUpdate?.call(details));
        return InteractionUpdate.none;
      case PointerUpInput() when input.pointer == _pointer:
        final started = _started;
        _pointer = null;
        _started = false;
        if (!started) return const InteractionUpdate(fails: true);
        final local = _mirror.map(input);
        final at = _at(local.position, local.globalPosition);
        final details = DragInteractionDetails(
          time: input.time,
          translation: _travel(at),
          velocity: _along(global ? local.globalVelocity : local.velocity),
          heldStill: input.heldStill,
          startPosition: _origin,
          position: at,
        );
        tellApp(() => onEnd?.call(details));
        return InteractionUpdate.none;
      case PointerCancelInput() when input.pointer == _pointer:
        final started = _started;
        _pointer = null;
        _started = false;
        if (started) tellApp(() => onCancel?.call(input.time));
        return const InteractionUpdate(fails: true);
      default:
        return InteractionUpdate.none;
    }
  }
}
