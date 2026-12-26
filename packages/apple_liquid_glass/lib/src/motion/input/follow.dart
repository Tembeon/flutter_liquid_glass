import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_event.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_input.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_values.dart';
import 'package:flutter/painting.dart';

/// What follows one touch as it goes: a press body, a lens, a slider's knob, a
/// menu's card.
///
/// It decides nothing about the touch; the region's other interactions do.
/// A class of its own extends it, and a motion the finger drives mixes it in.
///
/// See also:
///
///  * [FollowInteraction], which feeds it from a region.
///  * [Interaction], for input that decides about a touch.
abstract base mixin class PointerFollower() {
  /// Creates a pointer follower.
  this;

  /// A finger touched at [input]'s position.
  void down(PointerDownInput input);

  /// The finger moved.
  void move(PointerMoveInput input);

  /// The finger lifted.
  void up(PointerUpInput input);

  /// The touch ended without a release.
  void cancel(PointerCancelInput input);

  /// The mouse moved over the region, or left it.
  void hover(PointerHoverInput input) {}
}

/// Feeds one pointer at a time to [follower], and the hover, as they come; it
/// claims nothing.
///
/// Once another interaction of the region recognizes the touch, [follower]
/// hears a cancel, unless this one's role is `InteractionRole.observer`.
///
/// A gesture by default, so it hears the touch at contact even inside a
/// scroll view, which holds back only the region's press: a glass button
/// lifts at once there, as UIKit's does.
///
/// Where only the place of the finger counts, as on a chart it reads or a grid
/// it picks from, [FollowInteraction.callbacks] needs no follower.
///
/// See also:
///
///  * [PointerFollower], what it feeds.
///  * `DragInteraction`, which claims the touch once it travels.
final class FollowInteraction(
  /// What hears the touch.
  final PointerFollower follower, {
  super.role,
}) extends Interaction {
  /// Creates an interaction that feeds [follower].
  this;

  /// Creates an interaction that says where the finger is, from the moment it
  /// lands.
  ///
  /// [onMoved] hears the place the finger touches at once, with no slop to
  /// travel, and each one it moves to, in the region's coordinates. [onLeft]
  /// hears that it lifted or that the touch was taken away, when the region's
  /// `BuildContext` may no longer look anything up.
  ///
  /// It claims nothing: a scroll view around it still takes a finger that
  /// scrolls.
  ///
  /// ```dart
  /// FollowInteraction.callbacks(
  ///   onMoved: (t, position) => spot.target = position,
  ///   onLeft: (t) => withSpring(Spring.smooth, () => spot.target = home),
  /// )
  /// ```
  FollowInteraction.callbacks({
    void Function(double t, Offset position)? onMoved,
    void Function(double t)? onLeft,
    InteractionRole role = InteractionRole.gesture,
  }) : this(_Callbacks(onMoved, onLeft), role: role);

  int? _pointer;

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerDownInput() when _pointer == null && accepts(input):
        _pointer = input.pointer;
        follower.down(input);
      case PointerMoveInput() when input.pointer == _pointer:
        follower.move(input);
      case PointerUpInput() when input.pointer == _pointer:
        _pointer = null;
        follower.up(input);
      case PointerCancelInput() when input.pointer == _pointer:
        _pointer = null;
        follower.cancel(input);
      case PointerHoverInput():
        follower.hover(input);
      default:
    }
    return InteractionUpdate.none;
  }
}

final class _Callbacks(
  final void Function(double t, Offset position)? onMoved,
  final void Function(double t)? onLeft,
) extends PointerFollower {
  this
    : assert(
        onMoved != null || onLeft != null,
        'FollowInteraction.callbacks tells onMoved, onLeft or both.',
      );

  void _moved(double t, Offset position) {
    if (onMoved case final onMoved?) {
      tellApp(() => onMoved(t, position));
    }
  }

  void _left(double t) {
    if (onLeft case final onLeft?) tellApp(() => onLeft(t));
  }

  @override
  void down(PointerDownInput input) => _moved(input.time, input.position);

  @override
  void move(PointerMoveInput input) => _moved(input.time, input.position);

  @override
  void up(PointerUpInput input) => _left(input.time);

  @override
  void cancel(PointerCancelInput input) => _left(input.time);
}
