import 'package:apple_liquid_glass/src/motion/animation/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Whether the keyboard is what the person uses now: a key went down since
/// the last pointer did.
///
/// A focused control shows its focus by it, and a presentation hands its
/// focus to its first control by it, so a click that focuses lights no ring
/// and a menu opened by the mouse lights no row.
/// `FocusManager.highlightMode` cannot say this on a desktop: there it is
/// traditional until a finger touches the screen, mouse or not.
///
/// A shortcut ([isShortcut]) is not use of the keyboard to move around: it
/// and a modifier on its own change nothing.
///
/// An app that sets `FocusManager.highlightStrategy` decides instead: always
/// traditional means always in use, always touch never.
abstract final class KeyboardUse() {
  static final _KeyboardUse _tracker = _KeyboardUse();

  /// Whether the keyboard is in use.
  ///
  /// A reader that is no input region or zone host listens to [changes] for
  /// as long as it reads.
  static bool get inUse => switch (FocusManager.instance.highlightStrategy) {
    .alwaysTraditional => true,
    .alwaysTouch => false,
    .automatic =>
      _tracker.keyCameLast &&
          FocusManager.instance.highlightMode == FocusHighlightMode.traditional,
  };

  /// Whether the key that came last is held down and comes again.
  ///
  /// The shortcuts of a `WidgetsApp` bind Space, Enter and Escape with their
  /// repeats, thirty a second. What is pressed or closed once a press does
  /// nothing while this is true, as the library's controls and presentations
  /// do; what steps, as arrows do, goes on.
  ///
  /// It is told before the focus hears the key, and followed as [inUse] is.
  static bool get keyRepeats => _tracker.keyRepeats;

  /// Tells its listeners when [inUse] may have changed: a key or a pointer
  /// changed it, or `FocusManager.highlightMode` changed.
  ///
  /// Keys, pointers and the highlight mode are followed while it has a
  /// listener, which every input region and zone host is; with none, the
  /// keyboard is not in use.
  static Listenable get changes => _tracker;

  /// Whether a key pressed now, with what [keyboard] holds, is a shortcut:
  /// Control, Alt or Meta is held, but not AltGr, with which many layouts type
  /// letters and which comes as Control and Alt together.
  static bool isShortcut(HardwareKeyboard keyboard) =>
      !isAltGraph(keyboard) &&
      (keyboard.isControlPressed ||
          keyboard.isAltPressed ||
          keyboard.isMetaPressed);

  /// Whether a click now adds to a selection of several things, or takes out of
  /// it, as one in a list does: Command is held on iOS and macOS, Control
  /// elsewhere.
  static bool get togglesSelection => switch (defaultTargetPlatform) {
    TargetPlatform.iOS ||
    TargetPlatform.macOS => HardwareKeyboard.instance.isMetaPressed,
    _ => HardwareKeyboard.instance.isControlPressed,
  };

  /// Whether a click now selects all from the thing clicked last to this one:
  /// Shift is held.
  static bool get extendsSelection => HardwareKeyboard.instance.isShiftPressed;
}

final class _KeyboardUse() implements Listenable {
  // By hash: every control of an app listens, and a page that leaves takes
  // all of its own out at once.
  final _listeners = HashedObserverList<VoidCallback>();

  @override
  void addListener(VoidCallback listener) {
    if (_listeners.isEmpty) {
      HardwareKeyboard.instance.addHandler(_key);
      GestureBinding.instance.pointerRouter.addGlobalRoute(_pointer);
      FocusManager.instance.addHighlightModeListener(_mode);
    }
    _listeners.add(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    if (!_listeners.remove(listener) || _listeners.isNotEmpty) return;
    HardwareKeyboard.instance.removeHandler(_key);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_pointer);
    FocusManager.instance.removeHighlightModeListener(_mode);
    keyCameLast = false;
    keyRepeats = false;
  }

  static final _aloneSaysNothing = {
    LogicalKeyboardKey.shiftLeft,
    LogicalKeyboardKey.shiftRight,
    LogicalKeyboardKey.capsLock,
    LogicalKeyboardKey.fn,
  };

  bool keyCameLast = false;

  /// Whether the last event of the keys was of one that is held.
  bool keyRepeats = false;

  bool _key(KeyEvent event) {
    keyRepeats = event is KeyRepeatEvent;
    if (event is KeyDownEvent &&
        !KeyboardUse.isShortcut(HardwareKeyboard.instance) &&
        !_aloneSaysNothing.contains(event.logicalKey)) {
      _set(true);
    }
    return false;
  }

  void _pointer(PointerEvent event) {
    if (event is PointerDownEvent) _set(false);
  }

  void _mode(FocusHighlightMode mode) => _notify();

  void _set(bool value) {
    if (keyCameLast == value) return;
    keyCameLast = value;
    _notify();
  }

  // One that another takes out as it is told is not told.
  void _notify() => notifyGuarded([
    for (final listener in _listeners)
      () {
        if (_listeners.contains(listener)) listener();
      },
  ], 'while telling whether the keyboard is in use');
}

/// Whether AltGr is held, with which many layouts type letters: it comes as
/// Control and Alt together outside of Apple's platforms, where Option alone
/// does that.
@internal
bool isAltGraph(HardwareKeyboard keyboard) =>
    keyboard.isControlPressed &&
    keyboard.isAltPressed &&
    !keyboard.isMetaPressed &&
    switch (defaultTargetPlatform) {
      TargetPlatform.iOS || TargetPlatform.macOS => false,
      _ => true,
    };

/// Tells [onType] the printable character [event] types with the focus at
/// [context], on [clock].
///
/// It hears no shortcut ([KeyboardUse.isShortcut]) and no key a `Shortcuts`
/// above [context] binds, whose intent goes first; but a space that goes on
/// with what is typed ([takesSpace]) is a character whatever binds it.
@internal
KeyEventResult hearTyped(
  BuildContext context,
  KeyEvent event, {
  required MotionClock clock,
  required bool Function(String character, double time) onType,
  required bool Function(double time)? takesSpace,
}) {
  final time = clock.stamp(event.timeStamp);
  final spaces =
      event is KeyDownEvent &&
      event.logicalKey == LogicalKeyboardKey.space &&
      !KeyboardUse.isShortcut(HardwareKeyboard.instance) &&
      (takesSpace?.call(time) ?? false);
  final character = spaces ? ' ' : _typedCharacter(context, event);
  if (character == null) return KeyEventResult.ignored;
  var handled = false;
  clock.input(time, () => handled = onType(character, time));
  return handled ? KeyEventResult.handled : KeyEventResult.ignored;
}

String? _typedCharacter(BuildContext context, KeyEvent event) {
  if (event is! KeyDownEvent && event is! KeyRepeatEvent) return null;
  final character = event.character;
  final keyboard = HardwareKeyboard.instance;
  if (character == null ||
      character.trim().isEmpty ||
      KeyboardUse.isShortcut(keyboard)) {
    return null;
  }
  var bound = false;
  context.visitAncestorElements((element) {
    final widget = element.widget;
    if (widget is Shortcuts &&
        widget.shortcuts.keys.any(
          (activator) => activator.accepts(event, keyboard),
        )) {
      bound = true;
    }
    return !bound;
  });
  return bound ? null : character;
}
