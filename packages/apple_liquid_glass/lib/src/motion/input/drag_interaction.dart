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
  /// drag's axis too. The middle of them where several drag
  /// ([DragInteraction.severalFingers]).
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
/// It follows the finger that lands first, and with [severalFingers] every
/// finger on the region, by the middle between them.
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

  /// Whether every finger on the region drags ([InputKind.fingers]): the travel
  /// is that of the middle between them, and the drag ends as the last lifts.
  ///
  /// A finger that lands beside others moves nothing. One that lifts from a
  /// drag under way takes the travel along as far as the middle goes, to those
  /// that stay. A drag that several share holds each of them.
  ///
  /// Measured on the iOS 27.3 simulator, on the swipe of a table's row. NEAR:
  /// of two fingers the first was lifted there, not the second.
  ///
  /// UIKit: `UIPanGestureRecognizer.maximumNumberOfTouches`.
  final bool severalFingers = false,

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

  // The fingers that drag and where each is, in the order they landed.
  final Map<int, Offset> _fingers = {};
  // How far the travel's end lies from the middle of the fingers.
  Offset _apart = Offset.zero;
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
  Set<InputKind> get takes => {
    InputKind.pointer,
    if (trackpadPans) InputKind.trackpadPan,
    if (severalFingers) InputKind.fingers,
  };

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

  static Offset _middleOf(Map<int, Offset> fingers) =>
      fingers.values.fold(Offset.zero, (sum, at) => sum + at) /
      fingers.length.toDouble();

  // Lands or lifts a finger with the travel as it is.
  void _keepTravel(VoidCallback change) {
    final end = _middleOf(_fingers) + _apart;
    change();
    _apart = end - _middleOf(_fingers);
  }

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

  DragInteractionDetails _detailsAt(
    double time, {
    required Map<int, Offset> fingers,
    Offset velocity = Offset.zero,
    bool heldStill = false,
  }) {
    final middle = _middleOf(fingers);
    return DragInteractionDetails(
      time: time,
      translation: _travel(middle + _apart),
      velocity: velocity,
      heldStill: heldStill,
      startPosition: _origin,
      position: middle,
    );
  }

  // Where each finger is once [input] was heard.
  Map<int, Offset> _movedBy(PointerMoveInput input) {
    final local = _mirror.map(input);
    return {
      ..._fingers,
      input.pointer: _at(local.position, local.globalPosition),
    };
  }

  bool _mayStart(DragInteractionDetails details) =>
      askApp(() => canStart?.call(details) ?? true, otherwise: true);

  @override
  bool contendsAt(PointerMoveInput move) {
    if (!super.contendsAt(move)) return false;
    if (_started || canStart == null || !_fingers.containsKey(move.pointer)) {
      return true;
    }
    final details = _detailsAt(move.time, fingers: _movedBy(move));
    return details.translation == Offset.zero || _mayStart(details);
  }

  // Whether no scroll view around may still take the touch along the axis.
  bool get _holds => axis == null || !_scrollAxes.contains(axis);

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerDownInput():
        if (!accepts(input)) return InteractionUpdate.none;
        return _fingers.isEmpty ? _land(input) : _join(input);
      case PointerAcceptedInput() when _fingers.containsKey(input.pointer):
        _accepted = true;
        return InteractionUpdate.none;
      case PointerMoveInput() when _fingers.containsKey(input.pointer):
        _fingers.addAll(_movedBy(input));
        return _go(input.time);
      case PointerUpInput() when _fingers.containsKey(input.pointer):
        return _lift(input);
      case PointerCancelInput() when _fingers.containsKey(input.pointer):
        if (_fingers.length > 1) {
          _keepTravel(() => _fingers.remove(input.pointer));
          return InteractionUpdate.none;
        }
        final started = _started;
        _letGo();
        if (started) tellApp(() => onCancel?.call(input.time));
        return const InteractionUpdate(fails: true);
      default:
        return InteractionUpdate.none;
    }
  }

  InteractionUpdate _land(PointerDownInput down) {
    _started = false;
    _accepted = false;
    _startSlop = null;
    _arenaSlop = down.arenaSlop;
    _scrollAxes = down.scrollAxes;
    _waits = role == .gesture && axis != Axis.vertical ? down : null;
    // A touch that a gesture before this one held is the region's already.
    _yields =
        down.time == down.contactTime &&
        axis != null &&
        down.innerScrollAxes.contains(axis);
    _mirror = followsTextDirection ? down.readingMirror : ReadingMirror.none;
    final local = _mirror.map(down);
    _origin = _at(local.position, local.globalPosition);
    _apart = Offset.zero;
    _fingers[down.pointer] = _origin;
    return InteractionUpdate.none;
  }

  InteractionUpdate _join(PointerDownInput down) {
    if (!severalFingers) return InteractionUpdate.none;
    final local = _mirror.map(down);
    _keepTravel(
      () => _fingers[down.pointer] = _at(local.position, local.globalPosition),
    );
    return InteractionUpdate(
      verdict: _started && _holds ? .recognized : .none,
    );
  }

  // The drag goes on to where the fingers are at [time], or starts there.
  InteractionUpdate _go(double time) {
    final details = _detailsAt(time, fingers: _fingers);
    if (_started) {
      tellApp(() => onUpdate?.call(details));
      return InteractionUpdate.none;
    }
    if (details.translation == Offset.zero) return InteractionUpdate.none;
    if (_waits?.waitsForGestureAround ?? false) {
      // Let go later, it starts from where the finger is then.
      _startSlop = _along(details.position + _apart - _origin).distance;
      return InteractionUpdate.none;
    }
    if (!_mayStart(details)) {
      _letGo();
      return const InteractionUpdate(fails: true);
    }
    _started = true;
    _startSlop = _slop;
    tellApp(() => onStart?.call(details));
    return InteractionUpdate(verdict: _holds ? .recognized : .none);
  }

  InteractionUpdate _lift(PointerUpInput up) {
    if (_fingers.length > 1) {
      if (_started) {
        _fingers.remove(up.pointer);
        return _go(up.time);
      }
      _keepTravel(() => _fingers.remove(up.pointer));
      return InteractionUpdate.none;
    }
    final started = _started;
    final local = _mirror.map(up);
    final details = _detailsAt(
      up.time,
      fingers: {up.pointer: _at(local.position, local.globalPosition)},
      velocity: _along(global ? local.globalVelocity : local.velocity),
      heldStill: up.heldStill,
    );
    _letGo();
    if (!started) return const InteractionUpdate(fails: true);
    tellApp(() => onEnd?.call(details));
    return InteractionUpdate.none;
  }

  void _letGo() {
    _fingers.clear();
    _started = false;
  }
}
