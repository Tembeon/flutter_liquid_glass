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
    // With them it makes one node of all that [child] shows.
    includeSemantics: false,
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
/// is disabled, or that no shortcut here binds, goes on to them. Of several in
/// one scope the one nearest to the focus answers first, as the bar of the
/// column of a split view that has it, and of those as near the one laid last.
/// One in a part that takes no focus ([ExcludeFocus]), as what is hidden does
/// not, answers nothing.
///
/// While a text field holds the focus it keeps what it types and edits with:
/// a key alone, with Shift or with Option, a key that its editing binds, such
/// as Command-A and Command-Z (Control outside of Apple's platforms), and on
/// macOS Control with a key, which moves the caret there. The rest are the
/// commands' ([answersInText]): Command-K (Control-K) opens a palette from a
/// search field, and F5 reloads.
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

  /// Whether the commands answer the keys a focused text field has no use for;
  /// false leaves it every key, for a command that would take a person away
  /// from what they are typing.
  final bool answersInText = true,
  super.key,
}) extends StatefulWidget {
  /// Creates the commands of the scope around [child].
  this;

  @override
  State<ScopeCommands> createState() => _ScopeCommandsState();

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(
      FlagProperty(
        'answersInText',
        value: answersInText,
        ifFalse: 'leaves a text field every key',
      ),
    );
  }
}

class _ScopeCommandsState() extends State<ScopeCommands> {
  _ScopeHook? _hook;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _attach();
  }

  @override
  void didUpdateWidget(ScopeCommands oldWidget) {
    super.didUpdateWidget(oldWidget);
    _attach();
  }

  @override
  void dispose() {
    _hook?.remove(this);
    _hook = null;
    super.dispose();
  }

  void _attach() {
    final node = Focus.maybeOf(
      context,
      scopeOk: true,
      createDependency: false,
    );
    final scope = node is FocusScopeNode ? node : node?.enclosingScope;
    final hook = _hook;
    if (hook != null && identical(hook.scope, scope)) {
      hook.install();
      return;
    }
    hook?.remove(this);
    _hook = scope == null ? null : (_ScopeHook.of(scope)..add(this));
  }

  // Whether the focus may be where these are: nothing up to [scope] keeps it
  // out.
  bool _mayFocus(FocusScopeNode scope) {
    final node = Focus.maybeOf(context, scopeOk: true, createDependency: false);
    for (final around in [?node, ...?node?.ancestors]) {
      if (!around.descendantsAreFocusable) return false;
      if (identical(around, scope)) break;
    }
    return true;
  }

  KeyEventResult _key(KeyEvent event) {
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

// The one handler of a focus scope's node that every [ScopeCommands] in the
// scope answers through, the one laid last first, after the handler the node
// had. A `FocusScope` with a handler of its own sets it on the node again
// as it rebuilds, so the commands set theirs back as they rebuild with it.
class _ScopeHook._(final FocusScopeNode scope) {
  factory _ScopeHook.of(FocusScopeNode scope) =>
      _hooks[scope] ??= _ScopeHook._(scope);

  static final _hooks = Expando<_ScopeHook>();

  final _commands = <_ScopeCommandsState>[];
  FocusOnKeyEventCallback? _chained;
  late final FocusOnKeyEventCallback _handle = _key;

  void add(_ScopeCommandsState commands) {
    _commands.add(commands);
    install();
  }

  void install() {
    if (identical(scope.onKeyEvent, _handle)) return;
    _chained = scope.onKeyEvent;
    scope.onKeyEvent = _handle;
  }

  void remove(_ScopeCommandsState commands) {
    _commands.remove(commands);
    if (_commands.isNotEmpty) return;
    if (identical(scope.onKeyEvent, _handle)) scope.onKeyEvent = _chained;
    _chained = null;
    _hooks[scope] = null;
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final chained = _chained?.call(node, event) ?? KeyEventResult.ignored;
    if (chained != KeyEventResult.ignored) return chained;
    final focus = FocusManager.instance.primaryFocus?.context;
    final text = focus?.findAncestorStateOfType<EditableTextState>();
    final inText = text != null;
    if (inText && _isText(focus!, text.context, event)) {
      return KeyEventResult.ignored;
    }
    for (final commands in _nearest(focus)) {
      if (inText && !commands.widget.answersInText) continue;
      if (!commands._mayFocus(scope)) continue;
      final answer = commands._key(event);
      if (answer != KeyEventResult.ignored) return answer;
    }
    return KeyEventResult.ignored;
  }

  // The commands from the nearest to the [focus] out: the deeper what holds
  // both, the nearer; of those as near the last laid first.
  List<_ScopeCommandsState> _nearest(BuildContext? focus) {
    final commands = _commands.reversed.toList();
    if (focus is! Element || commands.length < 2) return commands;
    final around = {focus};
    focus.visitAncestorElements(around.add);
    int depthOf(_ScopeCommandsState commands) {
      var depth = -1;
      commands.context.visitAncestorElements((element) {
        if (!around.contains(element)) return true;
        depth = element.depth;
        return false;
      });
      return depth;
    }

    final depths = {for (final one in commands) one: depthOf(one)};
    mergeSort(commands, compare: (a, b) => depths[b]! - depths[a]!);
    return commands;
  }

  // Whether the text field at [field], the focus at [focus] in it, types or
  // edits with [event]: all but a shortcut and a function key are its own, and
  // so is a shortcut bound above it to something it does itself, not what is
  // around it, as a list it is in.
  static bool _isText(BuildContext focus, BuildContext field, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    final shortcut = switch (defaultTargetPlatform) {
      TargetPlatform.iOS || TargetPlatform.macOS => keyboard.isMetaPressed,
      // Control and Alt together are the AltGr of many layouts, which types.
      _ =>
        keyboard.isMetaPressed ||
            keyboard.isControlPressed && !keyboard.isAltPressed,
    };
    if (!shortcut) return !_functionKeys.contains(event.logicalKey);
    var edits = false;
    focus.visitAncestorElements((element) {
      if (element.widget case Shortcuts(:final shortcuts)) {
        for (final MapEntry(key: activator, value: intent)
            in shortcuts.entries) {
          if (!activator.accepts(event, keyboard)) continue;
          final action = Actions.maybeFind<Intent>(focus, intent: intent);
          if (action != null &&
              !identical(
                action,
                Actions.maybeFind<Intent>(field, intent: intent),
              )) {
            edits = true;
          }
        }
      }
      return !edits;
    });
    return edits;
  }

  static final _functionKeys = {
    LogicalKeyboardKey.f1,
    LogicalKeyboardKey.f2,
    LogicalKeyboardKey.f3,
    LogicalKeyboardKey.f4,
    LogicalKeyboardKey.f5,
    LogicalKeyboardKey.f6,
    LogicalKeyboardKey.f7,
    LogicalKeyboardKey.f8,
    LogicalKeyboardKey.f9,
    LogicalKeyboardKey.f10,
    LogicalKeyboardKey.f11,
    LogicalKeyboardKey.f12,
  };
}
