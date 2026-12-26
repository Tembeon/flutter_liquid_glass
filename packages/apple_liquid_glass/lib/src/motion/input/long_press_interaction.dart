import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_event.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_input.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_values.dart';
import 'package:apple_liquid_glass/src/motion/input/press_interaction.dart';
import 'package:apple_liquid_glass/src/motion/input/travel_limit.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// A press held still long enough.
///
/// UIKit: `UILongPressGestureRecognizer`; with [armAfter], the hold of a
/// `UIContextMenuInteraction`. SwiftUI: `LongPressGesture`. Flutter:
/// `LongPressGestureRecognizer`.
///
/// The press is recognized [duration] after contact, at that time however
/// late the frame that runs it, and then holds the touch. Before that, a
/// finger that travels beyond [allowableMovement] fails it, and so does a
/// release. A press with an [armAfter] stage arms at that time: it holds
/// the touch from then on, and a release before [duration] recognizes it
/// at the release instead of failing it. Travel still fails an armed press.
///
/// A press that [contendsWithControls] takes the touch from the controls
/// inside its region once it arms or is recognized, as a context menu takes
/// it from a button under the finger. A finger that travels beyond
/// [allowableMovement] before that is the control's from then on, against what
/// lies around the press too.
///
/// The accessibility long press reaches it too ([LongPressInput]): between
/// touches it is a press recognized and released at once, [onStart] then
/// [onCommit], so a region needs no `Semantics` of its own for it.
///
/// See also:
///
///  * [PressInteraction], a press that activates on the release.
///  * `TapInteraction`, which counts taps in a row.
///  * `DwellInteraction`, a rest that never takes the touch.
base class LongPressInteraction({
  super.role,

  /// How long the press is held, from contact, in seconds.
  final double duration = 0.5,

  /// How far the finger may travel from where it touched down before the
  /// press fails.
  final TravelLimit allowableMovement = const TravelLimit.distance(10),

  /// When the press arms, in seconds from contact, or null for a press
  /// without that stage.
  final double? armAfter,

  /// Whether the press takes touches from the controls inside its region
  /// ([Interaction.contendsWithControls]): their claims wait below it, so the
  /// press holds the touch once it arms or is recognized, unless a control
  /// recognizes its gesture first, the finger drags the control, or it travels
  /// beyond [allowableMovement].
  @override final bool contendsWithControls = false,

  /// Called when the press arms, at its due time: [armAfter] after contact.
  final void Function(double t)? onArmed,

  /// Called when the press is recognized: at its due time, [duration]
  /// after contact, or at the release of an armed press.
  final void Function(double t)? onStart,

  /// Called on the release after the press was recognized, also when the
  /// release recognized it.
  final void Function(double t)? onCommit,

  /// Called when a recognized press ends without a release.
  final void Function(double t)? onCancel,

  /// Called when a press the finger started fails before it is recognized:
  /// the finger travelled or lifted too early, or the touch was cancelled
  /// or taken.
  final void Function(double t)? onFail,
}) extends Interaction {
  /// Creates a long press of [duration] seconds that fails beyond
  /// [allowableMovement] of travel; the defaults are UIKit's
  /// `UILongPressGestureRecognizer` ones.
  ///
  /// Measured.
  this
    : assert(
        armAfter == null || (armAfter >= 0 && armAfter <= duration),
        'LongPressInteraction.armAfter is in seconds, from 0 to its '
        'duration, $duration, not $armAfter.',
      );

  PointerDownInput? _down;

  /// The pointer of the touch the press follows, or null between touches.
  @protected
  int? get pointer => _down?.pointer;
  double? _armDue;
  double? _due;
  bool _armed = false;
  bool _recognized = false;

  @override
  Set<InputKind> get takes => const {InputKind.pointer, InputKind.longPress};

  @override
  double? get nextDue => _armDue ?? _due;

  @override
  Set<Axis> get contestedAxes => const {};

  bool _strays(PointerDownInput down, PointerMoveInput move) =>
      !_recognized &&
      allowableMovement.strays(
        down,
        origin: down.position,
        position: move.position,
        regionBox: move.regionBox,
      );

  @override
  bool contendsAt(PointerMoveInput move) {
    final down = _down;
    return super.contendsAt(move) && (down == null || !_strays(down, move));
  }

  @override
  InteractionUpdate handle(InteractionInput input) {
    final down = _down;
    switch (input) {
      case PointerDownInput():
        if (down != null || !accepts(input)) return InteractionUpdate.none;
        _down = input;
        _armed = false;
        _recognized = false;
        _due = input.contactTime + duration;
        _armDue = switch (armAfter) {
          final after? => input.contactTime + after,
          null => null,
        };
        return advance(input.time);
      case PointerMoveInput()
          when down != null && input.pointer == down.pointer:
        return _strays(down, input)
            ? _fail(input.time)
            : InteractionUpdate.none;
      case PointerUpInput() when input.pointer == down?.pointer:
        if (_recognized) {
          _reset();
          tellApp(() => onCommit?.call(input.time));
          return InteractionUpdate.none;
        }
        if (!_armed) return _fail(input.time);
        final recognized = _recognize(input.time);
        _reset();
        tellApp(() => onCommit?.call(input.time));
        return recognized;
      case PointerCancelInput() when input.pointer == down?.pointer:
        if (!_recognized) return _fail(input.time);
        _reset();
        tellApp(() => onCancel?.call(input.time));
        return const InteractionUpdate(fails: true);
      case LongPressInput() when down == null:
        tellApp(() => onStart?.call(input.time));
        tellApp(() => onCommit?.call(input.time));
        return InteractionUpdate(
          events: [LongPressStartEvent(time: input.time, source: input.source)],
        );
      default:
        return InteractionUpdate.none;
    }
  }

  @override
  InteractionUpdate advance(double time) {
    var update = InteractionUpdate.none;
    final armDue = _armDue;
    if (armDue != null && time >= armDue) {
      _armDue = null;
      _armed = true;
      tellApp(() => onArmed?.call(armDue));
      update = InteractionUpdate(
        verdict: .claimed,
        events: [LongPressArmEvent(time: armDue)],
      );
    }
    final due = _due;
    if (due == null || time < due || _armDue != null) return update;
    return update.then(_recognize(due));
  }

  InteractionUpdate _recognize(double t) {
    _due = null;
    _armDue = null;
    _recognized = true;
    tellApp(() => onStart?.call(t));
    return InteractionUpdate(
      verdict: .recognized,
      events: [LongPressStartEvent(time: t, source: InputSource.pointer)],
    );
  }

  InteractionUpdate _fail(double t) {
    _reset();
    tellApp(() => onFail?.call(t));
    return const InteractionUpdate(fails: true);
  }

  void _reset() {
    _down = null;
    _due = null;
    _armDue = null;
    _armed = false;
    _recognized = false;
  }
}
