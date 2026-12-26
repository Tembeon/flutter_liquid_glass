import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// A key with its modifiers, bound and written as each platform does: one
/// constant for the key an app listens to, the hint in its menu and the one in
/// its tooltip.
///
/// UIKit: `UIKeyCommand`. SwiftUI: `KeyboardShortcut`. Flutter:
/// [SingleActivator], which names Command and Control one by one.
///
/// With [command] it asks for Command on iOS and macOS and for Control
/// elsewhere. It goes wherever Flutter takes a [ShortcutActivator], such as the
/// keys of `Shortcuts` or of a page's `ScopeCommands`, and [label] is how the
/// platform writes it: ⇧⌘K, or Ctrl+Shift+K. Like a [SingleActivator] it is
/// equal to itself alone, which lets it be a key of a constant map: name each
/// once.
///
/// ```dart
/// static const palette = KeyShortcut(LogicalKeyboardKey.keyK, command: true);
///
/// Widget build(BuildContext context) => ScopeCommands(
///   shortcuts: const {palette: OpenPaletteIntent()},
///   actions: {OpenPaletteIntent: openPalette},
///   child: GlassTooltip(
///     message: 'Commands',
///     shortcut: Text(palette.label),
///     child: paletteButton,
///   ),
/// );
/// ```
///
/// See also:
///
///  * `GlassMenuItem.shortcut`, which shows one in a menu and answers it.
///  * `ScopeCommands`, the keys of a page.
@immutable
final class const KeyShortcut(
  /// The key pressed with the modifiers.
  final LogicalKeyboardKey key, {

  /// Whether the platform's own shortcut key is held: Command on iOS and
  /// macOS, Control elsewhere.
  final bool command = false,

  /// Whether Shift is held.
  final bool shift = false,

  /// Whether Option, or Alt, is held.
  final bool alt = false,

  /// Whether a key that is held on answers again.
  final bool includeRepeats = false,
}) implements ShortcutActivator {
  /// Creates the shortcut of [key].
  this;

  static bool get _apple => switch (defaultTargetPlatform) {
    TargetPlatform.iOS || TargetPlatform.macOS => true,
    _ => false,
  };

  /// The same keys as Flutter names them on this platform.
  SingleActivator get activator => SingleActivator(
    key,
    control: command && !_apple,
    meta: command && _apple,
    shift: shift,
    alt: alt,
    includeRepeats: includeRepeats,
  );

  @override
  Iterable<LogicalKeyboardKey> get triggers => [key];

  @override
  bool accepts(KeyEvent event, HardwareKeyboard state) =>
      activator.accepts(event, state);

  /// The keys as menus write them on this platform: ⌥⇧⌘K on iOS and macOS,
  /// Ctrl+Alt+Shift+K elsewhere.
  ///
  /// The names of keys such as Enter are in English, as they stand on most
  /// keyboards.
  String get label {
    final name = (_apple ? _appleNames : _names)[key] ?? key.keyLabel;
    return _apple
        ? '${alt ? '⌥' : ''}${shift ? '⇧' : ''}${command ? '⌘' : ''}$name'
        : [
            if (command) 'Ctrl',
            if (alt) 'Alt',
            if (shift) 'Shift',
            name,
          ].join('+');
  }

  static final _appleNames = {
    LogicalKeyboardKey.backspace: '⌫',
    LogicalKeyboardKey.delete: '⌦',
    LogicalKeyboardKey.enter: '↩',
    LogicalKeyboardKey.escape: '⎋',
    LogicalKeyboardKey.tab: '⇥',
    LogicalKeyboardKey.home: '↖',
    LogicalKeyboardKey.end: '↘',
    LogicalKeyboardKey.pageUp: '⇞',
    LogicalKeyboardKey.pageDown: '⇟',
    LogicalKeyboardKey.space: 'Space',
    ..._arrows,
  };

  static final _names = {
    LogicalKeyboardKey.delete: 'Del',
    LogicalKeyboardKey.escape: 'Esc',
    LogicalKeyboardKey.pageUp: 'PgUp',
    LogicalKeyboardKey.pageDown: 'PgDn',
    LogicalKeyboardKey.space: 'Space',
    ..._arrows,
  };

  static final _arrows = {
    LogicalKeyboardKey.arrowLeft: '←',
    LogicalKeyboardKey.arrowUp: '↑',
    LogicalKeyboardKey.arrowRight: '→',
    LogicalKeyboardKey.arrowDown: '↓',
  };

  @override
  String debugDescribeKeys() => label;

  @override
  String toString() => 'KeyShortcut($label)';
}
