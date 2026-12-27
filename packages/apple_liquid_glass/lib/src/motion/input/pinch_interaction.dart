import 'dart:math' as math;

import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_event.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_input.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_session.dart';
import 'package:apple_liquid_glass/src/motion/input/pan_velocity.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/painting.dart';

/// Details of a pinch at one input.
///
/// See also:
///
///  * [PinchInteraction], whose callbacks hear them.
///  * `DragInteractionDetails`, those of one finger.
@immutable
final class const PinchInteractionDetails({
  /// The input's motion time.
  required final double time,

  /// The middle of the fingers, in the coordinates the pinch measures in: the
  /// region's, or global ones ([PinchInteraction.global]).
  ///
  /// It is elsewhere at once when a finger joins or leaves. [focalDelta] and
  /// [carry] leave that out.
  required final Offset focalPoint,

  /// How far the fingers moved together since the last call.
  final Offset focalDelta = Offset.zero,

  /// How many times as far apart the fingers stand as when the pinch
  /// started. It stays as it is when a finger joins or leaves, and with one
  /// finger alone.
  final double scale = 1,

  /// How far the fingers have turned since the pinch started, in radians,
  /// clockwise when positive; past a whole turn too.
  final double rotation = 0,

  /// The velocity of the fingers together at the release, in logical pixels
  /// per second; zero before it.
  final Offset velocity = Offset.zero,

  /// How fast [scale] changed at the release, per second; zero before it, and
  /// when one finger went on alone for a while.
  final double scaleVelocity = 0,

  /// How fast [rotation] changed at the release, in radians per second; zero
  /// where [scaleVelocity] is.
  final double rotationVelocity = 0,

  /// Whether the fingers stayed still before the release, as
  /// `DragInteractionDetails.heldStill`; false before it.
  final bool heldStill = false,

  /// What pinches: fingers on the screen, on a trackpad, or a wheel, which
  /// scales in steps ([PointerDeviceKind.mouse]).
  final PointerDeviceKind kind = PointerDeviceKind.touch,
}) {
  /// Describes a pinch at [time].
  this;

  /// Where [point], drawn there until now, goes with the fingers if what they
  /// hold grows [scaledBy] times and turns by [turnedBy] radians in this call.
  ///
  /// What lies between the fingers stays between them. Say what is drawn, not
  /// what the fingers ask for: a photo that resists past its largest size
  /// grows less than [scale] says, and one that never turns turns by nothing.
  ///
  /// ```dart
  /// void update(PinchInteractionDetails pinch) {
  ///   final to = (from * pinch.scale).clamp(1.0, 4.0);
  ///   center.target = pinch.carry(center.value, scaledBy: to / scale.value);
  ///   scale.target = to;
  /// }
  /// ```
  Offset carry(Offset point, {double scaledBy = 1, double turnedBy = 0}) {
    final arm = (point - (focalPoint - focalDelta)) * scaledBy;
    if (turnedBy == 0) return focalPoint + arm;
    final (sin, cos) = (math.sin(turnedBy), math.cos(turnedBy));
    return focalPoint +
        Offset(arm.dx * cos - arm.dy * sin, arm.dx * sin + arm.dy * cos);
  }
}

/// Two or more fingers that move apart, together or around each other, and
/// carry what they hold.
///
/// UIKit: `UIPinchGestureRecognizer` and `UIRotationGestureRecognizer`
/// together. SwiftUI: `MagnifyGesture` with `RotateGesture`. Flutter:
/// `ScaleGestureRecognizer`.
///
/// It starts once the fingers have moved past [slop] against each other and
/// counts from there, so nothing jumps, and then holds every finger, one that
/// joins later too. A finger that joins or leaves changes neither the scale
/// nor the rotation. It ends as the last finger lifts: one left alone still
/// carries what the two held.
///
/// In one region the first in the list wins an input that completes two
/// gestures, so put the pinch before a `DragInteraction`: two fingers that
/// move apart pinch, two that move side by side drag. For content that one
/// finger moves while it is larger than its frame, as a photo or a map, let
/// the pinch do both ([movesWithOneFinger]): a second finger then takes the
/// drag over without a break. Around it a scroll view keeps one finger, and
/// two that pinch are the pinch's.
///
/// A pinch or a turn on a trackpad and a wheel with Control held, or Command on
/// Apple platforms, pinch too, unless [trackpadPinches] is false, and a wheel
/// with no key where [wheelZooms]. The wheel's steps are one gesture until it
/// rests for 0.2 seconds.
///
/// Two fingers are more than some people have to give, so offer the same
/// another way: a `CommandInteraction` beside it whose `onAdjust` zooms
/// answers the arrow keys and a screen reader's increase and decrease, and a
/// double tap or a button serves one finger.
///
/// ```dart
/// PinchInteraction(
///   onStart: (pinch) => from = scale.value,
///   onUpdate: (pinch) => scale.target = from * pinch.scale,
///   onEnd: (pinch) => withSpring(Spring.smooth, () => scale.target = 1),
///   onCancel: (t) => withSpring(Spring.smooth, () => scale.target = 1),
/// )
/// ```
///
/// See also:
///
///  * [PinchInteractionDetails], what its callbacks hear.
///  * `DragInteraction`, one finger past a slop.
///  * `CommandInteraction`, the way in for keys and screen readers.
base class PinchInteraction({
  super.role,

  /// How far the fingers move against each other before the pinch starts, in
  /// logical pixels: apart, together or around.
  ///
  /// NEAR, ours: not measured.
  final double slop = InteractionSession.panHysteresis,

  /// Asked once a finger alone has travelled [slop], or two have side by
  /// side: whether they move what is held, as a drag does. Never, when null.
  ///
  /// ```dart
  /// movesWithOneFinger: () => scale.target > 1,
  /// ```
  final ValueGetter<bool>? movesWithOneFinger,

  /// Whether the pinch takes touches from the controls inside its region
  /// ([Interaction.contendsWithControls]).
  @override final bool contendsWithControls = false,

  /// Whether the pinch measures in global coordinates instead of its
  /// region's: for a region that moves, grows or turns with the fingers,
  /// whose coordinates are others when the second finger lands.
  final bool global = false,

  /// Whether a trackpad's pinch and turn, and a wheel that zooms, pinch too.
  final bool trackpadPinches = true,

  /// Whether the wheel zooms with no key held too, as over a map: the region
  /// then keeps it from the scroll views around it, so leave this out for
  /// content in a page that scrolls.
  final bool wheelZooms = false,

  /// Called when the pinch starts, with a scale of 1.
  final ValueChanged<PinchInteractionDetails>? onStart,

  /// Called on every move of a finger of a started pinch.
  final ValueChanged<PinchInteractionDetails>? onUpdate,

  /// Called as the last finger of a started pinch lifts.
  final ValueChanged<PinchInteractionDetails>? onEnd,

  /// Called when a started pinch ends without a release, with the time.
  ///
  /// It is called too as the region leaves the tree under the fingers, when
  /// its `BuildContext` can no longer look anything up: only send the values
  /// home.
  final void Function(double t)? onCancel,
}) extends Interaction {
  /// Creates a pinch that starts past [slop].
  this;

  /// How long a wheel rests, in seconds, before the pinch its steps make
  /// ends.
  ///
  /// NEAR, ours: not measured.
  static const double _wheelRest = 0.2;

  // How far a trackpad's fingers turn before the turn starts a pinch, in
  // radians.
  //
  // NEAR, ours: not measured.
  static const double _trackpadTurn = 0.1;

  // How long before the last finger another one may have lifted for the two
  // to have let go together, in seconds.
  //
  // NEAR, ours: not measured.
  static const double _together = 0.1;

  final Map<int, Offset> _fingers = {};
  // Where the fingers stood as the last of them joined or left, or the pinch
  // started, and where at the last input.
  Map<int, Offset> _from = const {};
  Map<int, Offset> _before = const {};
  // A trackpad's own scale and rotation then and now; null for fingers.
  ({double scale, double rotation})? _pad;
  ({double scale, double rotation}) _padFrom = _padStill;
  static const _padStill = (scale: 1.0, rotation: 0.0);

  bool _started = false;
  PointerDeviceKind _kind = PointerDeviceKind.touch;
  double _scaleFrom = 1;
  double _scale = 1;
  double _rotation = 0;
  Offset _focal = Offset.zero;
  Offset _travel = Offset.zero;
  PanVelocityTracker _moved = PanVelocityTracker();
  PanVelocityTracker _grew = PanVelocityTracker();
  // When fewer than two fingers were left; null while two are down.
  double? _aloneSince;
  double? _wheelDue;
  // The touch of a finger alone, which a gesture around may take first.
  PointerDownInput? _waits;

  @override
  late final Set<InputKind> takes = {
    InputKind.pointer,
    InputKind.pinch,
    if (trackpadPinches) InputKind.trackpadPan,
    if (wheelZooms) InputKind.wheel,
  };

  @override
  bool get dragged => _started;

  // One finger alone takes nothing from a control unless it moves what is held.
  @override
  Set<Axis> get contestedAxes => dragAxes;

  @override
  Set<Axis> get dragAxes => movesWithOneFinger == null
      ? const {}
      : const {Axis.horizontal, Axis.vertical};

  @override
  double? get nextDue => _wheelDue;

  bool get _pair => _fingers.length > 1 || _pad != null;

  static Offset _middleOf(Map<int, Offset> fingers) =>
      fingers.values.reduce((a, b) => a + b) / fingers.length.toDouble();

  static double _spreadOf(Map<int, Offset> fingers) {
    final middle = _middleOf(fingers);
    var sum = 0.0;
    for (final finger in fingers.values) {
      sum += (finger - middle).distance;
    }
    return sum / fingers.length;
  }

  // The turn that takes the fingers best from where they stood to where they
  // stand: for two, that of the line between them.
  static double _turnOf(Map<int, Offset> from, Map<int, Offset> to) {
    final (a, b) = (_middleOf(from), _middleOf(to));
    var (along, across) = (0.0, 0.0);
    for (final MapEntry(:key, :value) in to.entries) {
      final p = from[key]! - a;
      final q = value - b;
      along += p.dx * q.dx + p.dy * q.dy;
      across += p.dx * q.dy - p.dy * q.dx;
    }
    return along == 0 && across == 0 ? 0 : math.atan2(across, along);
  }

  // Counts from where the fingers stand now.
  void _rebase() {
    _from = Map.of(_fingers);
    _before = _from;
    _scaleFrom = _scale;
    _padFrom = _pad ?? _padStill;
    if (_fingers.isNotEmpty) _focal = _middleOf(_fingers);
  }

  // Whether the fingers have gone far enough to start.
  bool get _passes {
    if (_pad case (:final scale, :final rotation)) {
      final grown = scale / _padFrom.scale;
      if (math.max(grown, 1 / grown) > 1.05 ||
          (rotation - _padFrom.rotation).abs() > _trackpadTurn) {
        return true;
      }
    }
    final (from, to) = (_middleOf(_from), _middleOf(_fingers));
    for (final MapEntry(:key, :value) in _fingers.entries) {
      // For two fingers, how far one has moved as the other sees it.
      if (((value - to) - (_from[key]! - from)).distance * 2 > slop) {
        return true;
      }
    }
    return (to - from).distance > slop && (movesWithOneFinger?.call() ?? false);
  }

  PinchInteractionDetails _details(
    double time, {
    Offset focalDelta = Offset.zero,
  }) => PinchInteractionDetails(
    time: time,
    focalPoint: _focal,
    focalDelta: focalDelta,
    scale: _scale,
    rotation: _rotation,
    kind: _kind,
  );

  static void _tell<T>(ValueChanged<T>? callback, T value) {
    if (callback != null) tellApp(() => callback(value));
  }

  void _track(double time) {
    _moved.addPosition(time, _travel);
    if (_pair) _grew.addPosition(time, Offset(_scale, _rotation));
  }

  void _start(double time) {
    _started = true;
    _scale = 1;
    _rotation = 0;
    _travel = Offset.zero;
    _moved = PanVelocityTracker();
    _grew = PanVelocityTracker();
    _aloneSince = _pair ? null : double.negativeInfinity;
    _rebase();
    _track(time);
    _tell(onStart, _details(time));
  }

  void _update(double time) {
    if (_pad case (:final scale, :final rotation)) {
      _scale = _scaleFrom * scale / _padFrom.scale;
      _rotation += rotation - _padFrom.rotation;
      _padFrom = (scale: _padFrom.scale, rotation: rotation);
    } else if (_fingers.length > 1) {
      final spread = _spreadOf(_from);
      // Fingers on one spot have no distance to compare with.
      if (spread < 0.5) {
        _rebase();
      } else {
        _scale = _scaleFrom * _spreadOf(_fingers) / spread;
      }
      _rotation += _turnOf(_before, _fingers);
    }
    _before = Map.of(_fingers);
    _movedTo(time, _middleOf(_fingers));
  }

  void _movedTo(double time, Offset focal) {
    final delta = focal - _focal;
    _focal = focal;
    _travel += delta;
    _track(time);
    _tell(onUpdate, _details(time, focalDelta: delta));
  }

  void _end(double time) {
    _started = false;
    final alone = _aloneSince;
    final grew = alone == null || time - alone <= _together
        ? _grew.velocity
        : Offset.zero;
    _tell(
      onEnd,
      PinchInteractionDetails(
        time: time,
        focalPoint: _focal,
        scale: _scale,
        rotation: _rotation,
        velocity: _moved.velocity,
        scaleVelocity: grew.dx,
        rotationVelocity: grew.dy,
        heldStill: _moved.heldStillAt(time),
        kind: _kind,
      ),
    );
  }

  // A step of the wheel, the first of which starts the pinch they all make.
  void _turnWheel(
    double time,
    Offset focal,
    double scale,
    PointerDeviceKind kind,
  ) {
    if (_wheelDue == null) {
      _kind = kind;
      _focal = focal;
      _start(time);
    }
    _wheelDue = time + _wheelRest;
    _scale *= scale;
    // The pointer moved with nothing held: the content did not go along.
    _focal = focal;
    _movedTo(time, focal);
  }

  void _endWheel(double time) {
    _wheelDue = null;
    _started = false;
    _tell(
      onEnd,
      PinchInteractionDetails(
        time: time,
        focalPoint: _focal,
        scale: _scale,
        heldStill: true,
        kind: _kind,
      ),
    );
  }

  Offset _at(Offset local, Offset globalPosition) =>
      global ? globalPosition : local;

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerDownInput():
        if (!accepts(input) || _fingers.containsKey(input.pointer)) {
          return InteractionUpdate.none;
        }
        if (_wheelDue != null) _endWheel(input.time);
        if (!_started) _kind = input.kind;
        _waits = role == .gesture ? input : null;
        _fingers[input.pointer] = _at(input.position, input.globalPosition);
        _pad = input.isTrackpadPan ? _padStill : null;
        _rebase();
        if (!_started) return InteractionUpdate.none;
        if (_pair) _aloneSince = null;
        // A started pinch takes a finger that joins it.
        return const InteractionUpdate(verdict: .recognized);
      case PointerMoveInput(:final pointer) when _fingers.containsKey(pointer):
        _fingers[pointer] = _at(input.position, input.globalPosition);
        if (_pad != null) {
          _pad = (scale: input.scale, rotation: input.rotation);
        }
        if (_started) {
          _update(input.time);
          return InteractionUpdate.none;
        }
        if (!_passes) return InteractionUpdate.none;
        if (!_pair && (_waits?.waitsForGestureAround ?? false)) {
          return InteractionUpdate.none;
        }
        _start(input.time);
        return const InteractionUpdate(verdict: .recognized);
      case PointerUpInput(:final pointer) when _fingers.containsKey(pointer):
        final wasPair = _pair;
        _fingers.remove(pointer);
        _pad = null;
        if (_started && wasPair && !_pair && _fingers.isNotEmpty) {
          _aloneSince = input.time;
        }
        if (_fingers.isNotEmpty) {
          _rebase();
          return InteractionUpdate.none;
        }
        if (!_started) return const InteractionUpdate(fails: true);
        _end(input.time);
        return InteractionUpdate.none;
      case PointerCancelInput(:final pointer)
          when _fingers.containsKey(pointer) ||
              pointer == wheelPointer && _wheelDue != null:
        _fingers.remove(pointer);
        _pad = null;
        _wheelDue = null;
        if (_started) {
          // The other fingers hold nothing any more.
          _fingers.clear();
          _started = false;
          _tell(onCancel, input.time);
        } else if (_fingers.isNotEmpty) {
          _rebase();
          return InteractionUpdate.none;
        }
        return const InteractionUpdate(fails: true);
      case PointerScaleInput() when trackpadPinches && _fingers.isEmpty:
        _turnWheel(
          input.time,
          _at(input.position, input.globalPosition),
          input.scale,
          input.kind,
        );
        return InteractionUpdate.none;
      case PointerScrollInput(:final scrollDelta)
          when wheelZooms && _fingers.isEmpty && scrollDelta.dy != 0:
        _turnWheel(
          input.time,
          _at(input.position, input.globalPosition),
          math.exp(-scrollDelta.dy / kDefaultMouseScrollToScaleFactor),
          input.kind,
        );
        return InteractionUpdate.none;
      default:
        return InteractionUpdate.none;
    }
  }

  @override
  InteractionUpdate advance(double time) {
    if (_wheelDue case final due? when due <= time) _endWheel(due);
    return InteractionUpdate.none;
  }
}
