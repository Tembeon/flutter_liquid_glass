import 'package:apple_liquid_glass/motion/input.dart';
import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// Marks the input hosts below a host whose interactions contend with the
/// controls inside it ([Interaction.contendsWithControls]): their touches
/// start [PointerDownInput.contested], and their drags wait for a gesture
/// around them that goes first ([PointerDownInput.waitsForGestureAround]).
@internal
final class const ContestScope({
  /// Whether a host around contends with the controls below.
  required final bool contested,

  /// Whether an interaction around the hosts below goes before their drags
  /// now ([Interaction.goesBeforeDrags]).
  required final ValueGetter<bool> goesFirst,
  required super.child,
  super.key,
}) extends InheritedWidget {
  /// Marks [child] as [contested] or not.
  this;

  /// Whether a host around [context] contends with the controls below it;
  /// [listen] makes [context] depend on it.
  static bool of(BuildContext context, {bool listen = true}) =>
      (listen
              ? context.dependOnInheritedWidgetOfExactType<ContestScope>()
              : context.getInheritedWidgetOfExactType<ContestScope>())
          ?.contested ??
      false;

  /// What says whether an interaction around [context] goes before the drags
  /// below it, or null where no host is around.
  static ValueGetter<bool>? goesFirstAround(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ContestScope>()?.goesFirst;

  @override
  bool updateShouldNotify(ContestScope oldWidget) =>
      contested != oldWidget.contested;
}
