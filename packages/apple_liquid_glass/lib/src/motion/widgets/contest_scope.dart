import 'package:apple_liquid_glass/motion/input.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// Tells the input hosts below a host whose interactions contend with the
/// controls inside it ([Interaction.contendsWithControls]) what may still take
/// a touch of theirs ([PointerDownInput.contestedAxes]), and has their drags
/// wait for a gesture around them that goes first
/// ([PointerDownInput.waitsForGestureAround]).
@internal
final class const ContestScope({
  /// The axes along which the hosts around may still take the touch of a
  /// pointer from the controls below, or null where none may.
  required final TouchContest contest,

  /// Whether an interaction around the hosts below goes before their drags
  /// now ([Interaction.goesBeforeDrags]).
  required final ValueGetter<bool> goesFirst,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// Answers for the hosts around [child].
  this;

  static ContestScope? _around(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ContestScope>();

  /// What says which axes the hosts around [context] still contend along for a
  /// touch below them, or null where no host is around.
  static TouchContest? contestAround(BuildContext context) =>
      _around(context)?.contest;

  /// What says whether an interaction around [context] goes before the drags
  /// below it, or null where no host is around.
  static ValueGetter<bool>? goesFirstAround(BuildContext context) =>
      _around(context)?.goesFirst;

  // Each is asked during a touch, never in a build.
  @override
  bool updateShouldNotify(ContestScope oldWidget) => false;
}

/// The axes along which a host, or one around it, may still take the touch of
/// [pointer] from the controls inside it: none for a hold, and null where
/// nothing contends.
///
/// A touch reaches the hosts from the inside out, so while it is [landing] the
/// ones around have not heard of it, and answer for what they would do.
@internal
typedef TouchContest = Set<Axis>? Function(
  int pointer, {
  required bool landing,
});
