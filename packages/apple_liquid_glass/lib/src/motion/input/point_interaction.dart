import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_event.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_input.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/painting.dart';

/// What a [PointInteraction] points at, at one input.
///
/// See also:
///
///  * [PointInteraction], whose callbacks hear it.
///  * `PinchInteractionDetails`, two fingers that zoom.
@immutable
final class const PointInteractionDetails({
  /// The input's motion time.
  required final double time,

  /// Where the first finger is, or the mouse, in the region's coordinates.
  required final Offset position,

  /// Where the second finger is, or null while one points alone: the two
  /// choose what lies between them.
  ///
  /// It may lie on either side of [position]. For a mouse that drags with its
  /// button held, [position] is where the button went down and this is where
  /// the pointer is.
  final Offset? other,

  /// What points: a finger, a stylus or a mouse.
  final PointerDeviceKind kind = PointerDeviceKind.touch,
}) {
  /// Describes what is pointed at, at [time].
  this;

  /// Whether two places are pointed at, and with them a span.
  bool get isSpan => other != null;
}

/// A finger that rests on a chart and reads it, and a second one that makes
/// the place a span.
///
/// UIKit: a long press beside a two-finger pan. SwiftUI: `chartXSelection`,
/// of a value and of a range. Flutter: nothing.
///
/// One finger that has rested for [duration] points: from then on it holds
/// the touch, and wherever it goes, it points there. A second finger that
/// lands makes a span of the two places, and both can move. Two that land
/// together point after the same rest. The first finger that lifts from a
/// span ends it, with the span as it was, and the one left points at nothing.
///
/// A finger that moves on within [duration] is not pointing: the scroll view
/// around takes it, or a drag beside this one. So do two that part, which a
/// `PinchInteraction` beside this one takes: a chart reads, zooms and
/// scrolls.
///
/// A mouse points wherever it rests or moves over the region, with no button
/// held, unless [hovers] is false. One that drags with its button held
/// chooses the span from where the button went down; a click is left to a
/// press beside this one.
///
/// ```dart
/// PointInteraction(
///   onStart: (at) => withSpring(Spring.bouncy, () => bubble.target = 1),
///   onUpdate: (at) => spot.target = at.position.dx,
///   onEnd: (at) => withSpring(Spring.smooth, () => bubble.target = 0),
///   onCancel: (t) => withSpring(Spring.smooth, () => bubble.target = 0),
/// )
/// ```
///
/// It has nothing for keys and screen readers: put a `CommandInteraction`
/// beside it whose `onAdjust` goes from value to value.
///
/// See also:
///
///  * [PointInteractionDetails], what its callbacks hear.
///  * `FollowInteraction.callbacks`, which says where a finger is from the
///    moment it lands and claims nothing.
///  * `LongPressInteraction`, a rest that says when and not where.
base class PointInteraction({
  super.role,

  /// How long a finger rests before it points, in seconds.
  ///
  /// NEAR, ours: not measured. Longer than a scroll view waits for a scroll
  /// (`InteractionSession.scrollDelay`).
  final double duration = 0.2,

  /// How far a finger may stray while it rests, in logical pixels.
  final double slop = InteractionSession.panHysteresis,

  /// Whether a mouse points with no button held.
  final bool hovers = true,

  /// Called when the pointing starts: after the rest, or as the mouse comes
  /// over the region.
  final ValueChanged<PointInteractionDetails>? onStart,

  /// Called when a place that is pointed at moves, and when a second one
  /// comes.
  final ValueChanged<PointInteractionDetails>? onUpdate,

  /// Called when a finger lifts, or the mouse leaves, with what was pointed at
  /// last.
  final ValueChanged<PointInteractionDetails>? onEnd,

  /// Called when the pointing ends without a release, with the time.
  ///
  /// It is called too as the region leaves the tree under the fingers, when
  /// its `BuildContext` can no longer look anything up: only send the values
  /// home.
  final void Function(double t)? onCancel,
}) extends Interaction {
  /// Creates a pointing that starts after [duration].
  this
    : assert(
        duration >= 0,
        'PointInteraction.duration is in seconds, 0 or more, not $duration.',
      );

  // The fingers that count, two at most, in the order they landed.
  final Map<int, Offset> _fingers = {};
  // Where they landed, until they point.
  final Map<int, Offset> _landed = {};
  double? _due;
  // One strayed or a third landed: no finger of this touch points.
  bool _spent = false;

  // What was pointed at last, or null while nothing is.
  PointInteractionDetails? _last;

  // Where the button of the mouse went down, and whether it has dragged.
  Offset? _pressed;
  bool _dragged = false;

  @override
  Set<InputKind> get takes => const {InputKind.pointer, InputKind.pinch};

  @override
  bool get dragged => _last != null && _fingers.isNotEmpty;

  @override
  double? get nextDue => _due;

  static void _tell(
    ValueChanged<PointInteractionDetails>? callback,
    PointInteractionDetails details,
  ) {
    if (callback != null) tellApp(() => callback(details));
  }

  void _point(
    double t,
    Offset position,
    Offset? other,
    PointerDeviceKind kind,
  ) {
    final before = _last;
    if (before != null &&
        before.position == position &&
        before.other == other) {
      return;
    }
    final now = _last = PointInteractionDetails(
      time: t,
      position: position,
      other: other,
      kind: kind,
    );
    _tell(before == null ? onStart : onUpdate, now);
  }

  void _pointFingers(double t) => _point(
    t,
    _fingers.values.first,
    _fingers.length > 1 ? _fingers.values.last : null,
    PointerDeviceKind.touch,
  );

  void _end(double t) {
    final last = _last;
    if (last == null) return;
    _last = null;
    _tell(
      onEnd,
      PointInteractionDetails(
        time: t,
        position: last.position,
        other: last.other,
        kind: last.kind,
      ),
    );
  }

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerHoverInput(:final time, :final position):
        // A press of the mouse tells its own place.
        if (!hovers || _pressed != null) return InteractionUpdate.none;
        if (input.inside) {
          _point(time, position, null, PointerDeviceKind.mouse);
        } else if (_last?.kind == PointerDeviceKind.mouse) {
          _end(time);
        }
        return InteractionUpdate.none;
      case PointerDownInput() when accepts(input):
        return input.kind == PointerDeviceKind.mouse
            ? _press(input)
            : _land(input);
      case PointerMoveInput(:final pointer, :final time, :final position)
          when _fingers.containsKey(pointer):
        if (_pressed case final pressed?) {
          final drags = !_dragged && (position - pressed).distance > slop;
          _dragged |= drags;
          _fingers[pointer] = position;
          _point(
            time,
            _dragged ? pressed : position,
            _dragged ? position : null,
            PointerDeviceKind.mouse,
          );
          return InteractionUpdate(verdict: drags ? .recognized : .none);
        }
        _fingers[pointer] = position;
        if (_last != null) {
          _pointFingers(time);
          return InteractionUpdate.none;
        }
        if (_spent || (position - _landed[pointer]!).distance <= slop) {
          return InteractionUpdate.none;
        }
        _spend();
        return const InteractionUpdate(fails: true);
      case PointerUpInput(:final pointer, :final time)
          when _fingers.containsKey(pointer):
        return _lift(pointer, time);
      case PointerCancelInput(:final pointer, :final time)
          when _fingers.containsKey(pointer):
        final pointed = _last != null;
        _clear();
        if (pointed) {
          _last = null;
          tellApp(() => onCancel?.call(time));
        }
        return const InteractionUpdate(fails: true);
      default:
        return InteractionUpdate.none;
    }
  }

  InteractionUpdate _press(PointerDownInput down) {
    if (_fingers.isNotEmpty) return InteractionUpdate.none;
    _fingers[down.pointer] = _pressed = down.position;
    _dragged = false;
    _point(down.time, down.position, null, PointerDeviceKind.mouse);
    return InteractionUpdate.none;
  }

  InteractionUpdate _land(PointerDownInput down) {
    // A mouse that still rests over the region makes way for the finger.
    if (_fingers.isEmpty) _end(down.time);
    if (_spent) return InteractionUpdate.none;
    if (_fingers.length > 1) {
      if (_last != null) return InteractionUpdate.none;
      _spend();
      return const InteractionUpdate(fails: true);
    }
    _fingers[down.pointer] = _landed[down.pointer] = down.position;
    if (_last != null) {
      _pointFingers(down.time);
      return const InteractionUpdate(verdict: .recognized);
    }
    _due = down.contactTime + duration;
    return advance(down.time);
  }

  InteractionUpdate _lift(int pointer, double time) {
    if (_pressed != null) {
      _pressed = null;
      _fingers.clear();
      // A click leaves the mouse where it points.
      if (_dragged || !hovers) _end(time);
      return InteractionUpdate(fails: !_dragged);
    }
    if (_last != null) {
      _end(time);
      // The finger left points at nothing.
      _spend();
      _fingers.remove(pointer);
      if (_fingers.isEmpty) _clear();
      return InteractionUpdate.none;
    }
    _fingers.remove(pointer);
    if (_fingers.isNotEmpty) {
      _spend();
      return InteractionUpdate.none;
    }
    _clear();
    return const InteractionUpdate(fails: true);
  }

  void _spend() {
    _spent = true;
    _due = null;
  }

  void _clear() {
    _fingers.clear();
    _landed.clear();
    _pressed = null;
    _due = null;
    _spent = false;
  }

  @override
  InteractionUpdate advance(double time) {
    final due = _due;
    if (due == null || time < due) return InteractionUpdate.none;
    _due = null;
    _pointFingers(due);
    return const InteractionUpdate(verdict: .recognized);
  }
}
