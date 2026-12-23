import 'package:apple_liquid_glass/src/motion/widgets/keyboard_use.dart';
import 'package:apple_liquid_glass/src/motion/widgets/scope.dart';
import 'package:flutter/widgets.dart';

/// The focus of a control that selects by typing, for as long as none of its
/// parts has it: a menu a finger opened, before the keys enter it.
///
/// A focused zone's letters go to `InputZones.onType`; those typed while
/// [focusNode] itself has the focus come to [onType] by the same rule: no
/// Control, Command or Option held, and no `Shortcuts` above binding the key.
///
/// See also:
///
///  * `InputZones.onType`, the letters typed on a part.
class const TypeSelectFocus({
  /// The control's own focus.
  required final FocusNode focusNode,

  /// Called with a printable `character` and the key's time in seconds on the
  /// motion clock; true when the control handled it.
  required final bool Function(String character, double time) onType,

  /// The control.
  required final Widget child,
  super.key,
}) extends StatelessWidget {
  /// Creates the focus of [child].
  this;

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: focusNode,
    includeSemantics: false,
    onKeyEvent: (node, event) {
      if (!node.hasPrimaryFocus) return KeyEventResult.ignored;
      final character = typedCharacter(context, event);
      if (character == null) return KeyEventResult.ignored;
      final clock = MotionClockScope.of(context);
      final time = clock.stamp(event.timeStamp);
      var handled = false;
      clock.input(time, () => handled = onType(character, time));
      return handled ? KeyEventResult.handled : KeyEventResult.ignored;
    },
    child: child,
  );
}
