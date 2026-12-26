import 'dart:math' as math;

import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_event.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_input.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_values.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// How far a finger has turned what it holds, at one input.
///
/// See also:
///
///  * [TurnInteraction], whose callbacks hear it.
///  * `DragInteractionDetails`, a finger that goes along a line.
@immutable
final class const TurnInteractionDetails({
  /// The input's motion time.
  required final double time,

  /// How far the finger has turned since it landed, in radians, clockwise
  /// when positive; past a whole turn too.
  required final double rotation,

  /// Where the finger is from the middle, as [Offset.direction] counts: 0 to
  /// the right of it, half a pi below it.
  required final double angle,

  /// Where the finger is, in the region's coordinates.
  required final Offset position,

  /// How fast the finger turned at the release, in radians per second,
  /// clockwise when positive; zero before it and for a finger that rested.
  final double velocity = 0,

  /// Whether the finger stayed still before the release
  /// (`PointerUpInput.heldStill`); false before it.
  final bool heldStill = false,
}) {
  /// Describes a turn at [time].
  this;
}

/// One finger that turns what it holds around the middle of the region: a
/// knob, a dial, a wheel seen from the front.
///
/// UIKit: a control's tracking with an angle of its own. SwiftUI: a
/// `DragGesture` with one. Flutter: nothing.
///
/// It takes the finger as it lands, as a slider's thumb does, or in a scroll
/// view once that had its chance to scroll (`InteractionRole.control`). The
/// turn counts on from there: past the point where an angle starts over, and
/// through as many whole turns as the finger goes. A finger within
/// [innerRadius] of the middle has no angle to speak of. It turns nothing
/// there, and goes on from where it comes out.
///
/// The release says how fast it turned around the middle, whatever way the
/// finger went. Give that to a value and send it to a stop with
/// `ScrollDeceleration.glide`, and the dial runs out like a wheel with a
/// weight:
///
/// ```dart
/// TurnInteraction(
///   onStart: (_) => from = angle.target = angle.value,
///   onUpdate: (turn) => angle.target = from + turn.rotation,
///   onEnd: (turn) {
///     angle.velocity = turn.velocity;
///     withAnimation(
///       ScrollDeceleration.normal.glide(pointsPerUnit: radius),
///       () => angle.target = stopNear(
///         Projection.normal.landing(angle.value, turn.velocity),
///       ),
///     );
///   },
/// )
/// ```
///
/// Keys and screen readers don't turn: put a `CommandInteraction` beside it
/// whose `onAdjust` goes a step. In a right-to-left layout it turns the same
/// way, as clocks do.
///
/// See also:
///
///  * [TurnInteractionDetails], what its callbacks hear.
///  * `PinchInteraction`, two fingers that turn something about the point
///    between them.
///  * `DragInteraction`, for a knob turned by going along a line.
base class TurnInteraction({
  super.role = InteractionRole.control,

  /// What the finger turns about, in the region's box.
  final Alignment center = Alignment.center,

  /// How near the middle a finger turns nothing, in logical pixels.
  ///
  /// NEAR, ours: not measured.
  final double innerRadius = 16,

  /// Called as the finger is taken, with a rotation of 0.
  final ValueChanged<TurnInteractionDetails>? onStart,

  /// Called on every move of the finger.
  final ValueChanged<TurnInteractionDetails>? onUpdate,

  /// Called on the release, with the speed of the turn.
  final ValueChanged<TurnInteractionDetails>? onEnd,

  /// Called when the turn ends without a release, with the time.
  ///
  /// It is called too as the region leaves the tree under the finger, when its
  /// `BuildContext` can no longer look anything up: only send the value home.
  final void Function(double t)? onCancel,
}) extends Interaction {
  /// Creates a turn about [center].
  this
    : assert(
        innerRadius >= 0,
        'TurnInteraction.innerRadius is in points, 0 or more, not '
        '$innerRadius.',
      );

  int? _pointer;
  Offset _middle = Offset.zero;
  // The angle the finger was last seen at, or null while it is too near the
  // middle to have one.
  double? _seen;
  double _angle = 0;
  double _rotation = 0;

  @override
  bool get dragged => _pointer != null;

  @override
  Set<Axis> get dragAxes => const {Axis.horizontal, Axis.vertical};

  Offset _armTo(Offset position) => position - _middle;

  void _follow(Offset position) {
    final arm = _armTo(position);
    if (arm.distance < innerRadius || arm == Offset.zero) {
      _seen = null;
      return;
    }
    final angle = arm.direction;
    if (_seen case final seen?) {
      // The short way round: from just under pi to just over minus pi is a
      // little step, not a whole turn back.
      _rotation += (angle - seen + math.pi) % (2 * math.pi) - math.pi;
    }
    _seen = _angle = angle;
  }

  double _speedOf(Offset position, Offset velocity) {
    final arm = _armTo(position);
    if (_seen == null) return 0;
    return (arm.dx * velocity.dy - arm.dy * velocity.dx) / arm.distanceSquared;
  }

  void _tell(
    ValueChanged<TurnInteractionDetails>? callback,
    double time,
    Offset position, {
    double velocity = 0,
    bool heldStill = false,
  }) {
    if (callback == null) return;
    final details = TurnInteractionDetails(
      time: time,
      rotation: _rotation,
      angle: _angle,
      position: position,
      velocity: velocity,
      heldStill: heldStill,
    );
    tellApp(() => callback(details));
  }

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerDownInput(:final position):
        if (_pointer != null || !accepts(input)) return InteractionUpdate.none;
        _pointer = input.pointer;
        _middle = center.alongSize(input.regionSize);
        _rotation = 0;
        _seen = null;
        _angle = _armTo(position).direction;
        _follow(position);
        _tell(onStart, input.time, position);
        return const InteractionUpdate(verdict: .claimed);
      case PointerMoveInput(:final position) when input.pointer == _pointer:
        _follow(position);
        _tell(onUpdate, input.time, position);
        return InteractionUpdate.none;
      case PointerUpInput(:final position, :final heldStill)
          when input.pointer == _pointer:
        _pointer = null;
        _tell(
          onEnd,
          input.time,
          position,
          velocity: heldStill ? 0 : _speedOf(position, input.velocity),
          heldStill: heldStill,
        );
        return const InteractionUpdate(verdict: .recognized);
      case PointerCancelInput() when input.pointer == _pointer:
        _pointer = null;
        tellApp(() => onCancel?.call(input.time));
        return const InteractionUpdate(fails: true);
      default:
        return InteractionUpdate.none;
    }
  }
}
