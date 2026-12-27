import 'package:apple_liquid_glass/src/motion/app_calls/app_calls.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_event.dart';
import 'package:apple_liquid_glass/src/motion/input/interaction_input.dart';
import 'package:flutter/gestures.dart';

/// A press of the secondary button: a right click, or a two-finger click
/// on a trackpad.
///
/// UIKit: `UIContextMenuInteraction` opened by a secondary click. SwiftUI:
/// `contextMenu` on iPadOS and macOS. Flutter: `onSecondaryTapDown`.
///
/// It reports the press as it happens, where a context menu opens on
/// iPadOS and macOS, and holds the touch until the button lifts. Other
/// interactions take primary presses only, so a region adds this one beside
/// its press without either hearing the other's button. Of two regions inside
/// each other the inner one has the click, and a click on text that the mouse
/// selects in the region ([PointerDownInput.selectsText]) is the text's, which
/// has a menu of its own. It also takes [InputKind.contextMenu]: the keys of
/// `ContextMenuIntent.defaultShortcuts` on the focused region report a click at
/// the region's centre.
///
/// See also:
///
///  * `LongPressInteraction`, how a finger asks for the same menu.
///  * [ContextMenuInput], how the keyboard asks for it.
base class SecondaryClickInteraction({
  super.role,

  /// Called with the time of the press, or of the key, and where it is, in
  /// the region's coordinates.
  final void Function(double t, Offset position)? onClick,
}) extends Interaction {
  /// Creates a secondary click that calls [onClick].
  this;

  int? _pointer;

  // The press, until the arena says whose it is: a region inside or a gesture
  // of Flutter's may take it.
  PointerDownInput? _press;

  @override
  Set<InputKind> get takes => const {
    InputKind.pointer,
    InputKind.contextMenu,
  };

  @override
  bool accepts(PointerDownInput down) =>
      _pointer == null &&
      down.buttons & kSecondaryButton != 0 &&
      !down.selectsText;

  @override
  InteractionUpdate handle(InteractionInput input) {
    switch (input) {
      case PointerDownInput():
        if (!accepts(input)) return InteractionUpdate.none;
        _pointer = input.pointer;
        _press = input;
        return const InteractionUpdate(verdict: .recognized);
      case PointerAcceptedInput(:final pointer) when pointer == _pointer:
        _report();
      case ContextMenuInput():
        tellApp(() => onClick?.call(input.time, input.position));
      // A touch that comes to its release was the region's.
      case PointerUpInput(:final pointer) when pointer == _pointer:
        _report();
        _pointer = null;
      case PointerCancelInput(:final pointer) when pointer == _pointer:
        _pointer = null;
        _press = null;
      default:
    }
    return InteractionUpdate.none;
  }

  void _report() {
    final press = _press;
    if (press == null) return;
    _press = null;
    tellApp(() => onClick?.call(press.time, press.position));
  }
}
