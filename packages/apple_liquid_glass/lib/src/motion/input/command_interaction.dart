import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_event.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_input.dart';
import 'package:flutter/foundation.dart';

/// An interaction that the keyboard and accessibility reach and no touch
/// does: Space, Enter and the accessibility tap call [onActivate], the
/// value keys and the accessibility increase and decrease call [onAdjust],
/// the accessibility dismiss calls [onDismiss], and Shift+F10 and the context
/// menu key call [onContextMenu].
///
/// UIKit: an accessibility element's `accessibilityActivate`,
/// `accessibilityIncrement` and `accessibilityPerformEscape`. Flutter: the
/// actions of a `Shortcuts` and `Actions` pair.
///
/// It takes no [InputKind.pointer]: a region that holds only such
/// interactions is not hit, so a touch reaches what lies under it, and a
/// zone's touches stay with what holds the zone. An activation answers
/// with an [ActivationEvent], as a press does.
///
/// See also:
///
///  * `PressInteraction`, which answers touches as well as keys.
///  * `SecondaryClickInteraction`, which asks for a context menu with the
///    pointer too.
///  * [ActivateInput], the command that reaches its activation.
///  * [AdjustInput], the command that reaches its value steps.
final class CommandInteraction({
  super.role,

  /// Called with each activation.
  final ValueChanged<ActivateInput>? onActivate,

  /// Called with each value command.
  final ValueChanged<AdjustInput>? onAdjust,

  /// Called with each dismissal: what a toast or a banner that a swipe
  /// dismisses offers instead of the swipe.
  final ValueChanged<DismissInput>? onDismiss,

  /// Called with each context menu the keys ask for: what a zone whose menu a
  /// pointer opens elsewhere opens it with.
  final ValueChanged<ContextMenuInput>? onContextMenu,
}) extends Interaction {
  /// Creates an interaction for [onActivate], [onAdjust], [onDismiss],
  /// [onContextMenu] or any of them together.
  this
    : assert(
        onActivate != null ||
            onAdjust != null ||
            onDismiss != null ||
            onContextMenu != null,
        'A CommandInteraction needs onActivate, onAdjust, onDismiss or '
        'onContextMenu: with none of them it answers nothing.',
      ),
      takes = {
        if (onActivate != null) InputKind.activation,
        if (onAdjust != null) InputKind.adjustment,
        if (onDismiss != null) InputKind.dismiss,
        if (onContextMenu != null) InputKind.contextMenu,
      };

  @override
  final Set<InputKind> takes;

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case ActivateInput() when onActivate != null:
        tellApp(() => onActivate!(input));
        return InteractionUpdate.activated(input);
      case AdjustInput() when onAdjust != null:
        tellApp(() => onAdjust!(input));
      case DismissInput() when onDismiss != null:
        tellApp(() => onDismiss!(input));
      case ContextMenuInput() when onContextMenu != null:
        tellApp(() => onContextMenu!(input));
      default:
    }
    return InteractionUpdate.none;
  }
}
