import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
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

/// Commands that answer keys while the focus is anywhere in the focus scope
/// around them, the scope's own node included, such as a page's key to go
/// back.
///
/// UIKit: the `keyCommands` of a view controller, asked while its view holds
/// the first responder or nothing in it does. Flutter: none; [Shortcuts] hear
/// a key only from a focused node below them, so under a route nothing in
/// its page hears one while the route's own scope holds the focus, as it does
/// until something in the page takes it.
///
/// The commands read keys on the enclosing scope's node, after a handler the
/// node already had, before the scope's ancestors. A key whose action here
/// is disabled, or that no shortcut here binds, goes on to them, and so
/// does every key while a text field holds the focus, whose editing keys
/// are bound above. Give each scope one of them.
///
/// See also:
///
///  * [InputCommands], the commands of a part of the screen while the focus
///    is in it.
class const ScopeCommands({
  /// The part of the screen in the scope.
  required final Widget child,

  /// The keys and the intents they ask for.
  final Map<ShortcutActivator, Intent> shortcuts = const {},

  /// What answers each type of intent.
  final Map<Type, Action<Intent>> actions = const {},
  super.key,
}) extends StatefulWidget {
  /// Creates the commands of the scope around [child].
  this;

  @override
  State<ScopeCommands> createState() => _ScopeCommandsState();
}

class _ScopeCommandsState() extends State<ScopeCommands> {
  FocusScopeNode? _scope;
  FocusOnKeyEventCallback? _chained;
  late final FocusOnKeyEventCallback _keys = _key;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final node = Focus.maybeOf(
      context,
      scopeOk: true,
      createDependency: false,
    );
    final scope = node is FocusScopeNode ? node : node?.enclosingScope;
    if (identical(scope, _scope)) return;
    _release();
    if (scope == null) return;
    _scope = scope;
    _chained = scope.onKeyEvent;
    scope.onKeyEvent = _keys;
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  void _release() {
    final scope = _scope;
    if (scope != null && identical(scope.onKeyEvent, _keys)) {
      scope.onKeyEvent = _chained;
    }
    _scope = null;
    _chained = null;
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final chained = _chained?.call(node, event) ?? KeyEventResult.ignored;
    if (chained != KeyEventResult.ignored) return chained;
    final focus = FocusManager.instance.primaryFocus?.context;
    if (focus?.findAncestorStateOfType<EditableTextState>() != null) {
      return KeyEventResult.ignored;
    }
    for (final MapEntry(key: activator, value: intent)
        in widget.shortcuts.entries) {
      if (!activator.accepts(event, HardwareKeyboard.instance)) continue;
      final action = widget.actions[intent.runtimeType];
      if (action == null) return KeyEventResult.ignored;
      final (enabled, _) = const ActionDispatcher().invokeActionIfEnabled(
        action,
        intent,
        context,
      );
      if (!enabled) return KeyEventResult.ignored;
      return action.consumesKey(intent)
          ? KeyEventResult.handled
          : KeyEventResult.skipRemainingHandlers;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
