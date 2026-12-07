import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The commands of a part of the screen while the focus is in it, such as
/// a shell's key to show its sidebar.
///
/// UIKit: the `keyCommands` of a responder, asked from the first responder
/// up. Flutter: `Shortcuts` around `Actions`.
///
/// [shortcuts] map keys to intents and [actions] answer intents for the
/// focus inside [child]. An intent goes to the action closest to the
/// focus, so the innermost part that answers it does, and one that no
/// action here answers goes on to the commands above. An action here that
/// is disabled stops it all the same, as Flutter's do: a part that cannot
/// run a command leaves its action out. A control's own keys go through
/// `InputRegion` and `InputZones`.
///
/// See also:
///
///  * `InputRegion`, which binds the keys of a focused control.
///  * [Shortcuts], which binds keys to intents.
///  * [Actions], which answers them.
class const InputCommands({
  /// The part of the screen.
  required final Widget child,

  /// The keys and the intents they ask for.
  final Map<ShortcutActivator, Intent> shortcuts = const {},

  /// What answers each type of intent.
  final Map<Type, Action<Intent>> actions = const {},
  super.key,
}) extends StatelessWidget {
  /// Creates the commands of [child].
  this;

  @override
  Widget build(BuildContext context) => Shortcuts(
    shortcuts: shortcuts,
    child: Actions(actions: actions, child: child),
  );

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(
        DiagnosticsProperty<Map<ShortcutActivator, Intent>>(
          'shortcuts',
          shortcuts,
          defaultValue: const <ShortcutActivator, Intent>{},
        ),
      )
      ..add(
        DiagnosticsProperty<Map<Type, Action<Intent>>>(
          'actions',
          actions,
          defaultValue: const <Type, Action<Intent>>{},
        ),
      );
  }
}
