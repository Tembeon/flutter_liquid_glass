import 'package:flutter/foundation.dart';

/// Something an interaction did at a modelled time, which a control may
/// answer with a haptic.
///
/// See also:
///
///  * [InteractionUpdate], which carries the events of one input.
///  * `MotionHaptic`, a haptic a control may answer an event with.
@immutable
sealed class InteractionEvent {
  /// Creates an event at [time].
  const InteractionEvent({required this.time});

  /// The motion time of the event.
  final double time;
}

/// The region was activated: a tap, a click or an activation input.
///
/// See also:
///
///  * `PressInteraction`, which raises one on a release inside.
///  * `CommandInteraction`, which raises one for a key or an assistive action.
final class ActivationEvent extends InteractionEvent {
  /// Creates an activation event.
  const ActivationEvent({required super.time});
}

/// A long press with an arming stage armed: a release from now on
/// recognizes it (`LongPressInteraction.armAfter`).
///
/// See also:
///
///  * `LongPressInteraction.armAfter`, the stage it reports.
///  * [LongPressStartEvent], the recognition.
final class LongPressArmEvent extends InteractionEvent {
  /// Creates an arming event.
  const LongPressArmEvent({required super.time});
}

/// A long press was recognized.
///
/// See also:
///
///  * `LongPressInteraction`, which raises it.
///  * [LongPressArmEvent], the arming before it.
final class LongPressStartEvent extends InteractionEvent {
  /// Creates a long press event.
  const LongPressStartEvent({required super.time});
}

/// A finger that slides across the targets of a control moved onto
/// another one: what `InputZones(slides:)` reports to its feedback for each
/// zone the finger slides onto, never for the one it lands on.
///
/// See also:
///
///  * `InputZones.slides`, where a finger slides across zones.
///  * [InteractionEvent], the family it belongs to.
final class ScrubChangeEvent extends InteractionEvent {
  /// Creates the event.
  const ScrubChangeEvent({required super.time});
}

/// How far an interaction has taken a touch, each one holding what the
/// one before it holds.
enum InteractionVerdict {
  /// It has not taken the touch.
  none,

  /// It holds the touch against other gestures, as a tap waiting for its
  /// second tap does.
  claimed,

  /// It recognized its gesture: it holds the touch, and the others in its
  /// region stop hearing it.
  recognized,
}

/// What an interaction made of an input.
///
/// See also:
///
///  * [InteractionEvent], the events it carries.
///  * `SessionOutput`, what a session makes of the updates.
@immutable
final class InteractionUpdate {
  /// Describes an update.
  const InteractionUpdate({
    this.verdict = InteractionVerdict.none,
    this.fails = false,
    this.events = const [],
  });

  /// Nothing happened.
  static const InteractionUpdate none = InteractionUpdate();

  /// How far the interaction has taken the touch.
  final InteractionVerdict verdict;

  /// Whether the interaction holds the touch against other gestures.
  bool get claims => verdict != InteractionVerdict.none;

  /// Whether the interaction recognized its gesture.
  bool get recognizes => verdict == InteractionVerdict.recognized;

  /// Whether the interaction gave up the touch.
  final bool fails;

  /// What it did, for haptics.
  final List<InteractionEvent> events;
}
