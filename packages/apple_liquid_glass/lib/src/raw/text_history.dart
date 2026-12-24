import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Keeps a field's formatters from what an undo or a redo brings back.
///
/// Flutter's text takes a value out of its history as it takes a key: through
/// the formatters, which know of no history. One that moves the caret or
/// adds to what it is given, as a mask of a phone number does, changes the
/// value again, and Flutter asserts that it is the one it brought back.
@internal
final class TextHistory() {
  /// The history of one field's text.
  this;

  // The keys and the controller of an undo button say themselves that one
  // comes. The system's undo on iOS goes to the history alone, which gives back
  // the very values the field had; a field of one line takes a copy, Flutter's
  // own formatter having gone before these.
  final _had = Expando<bool>();
  UndoHistoryController? _controller;
  bool _restores = false;

  /// Hears that the field has [value].
  void has(TextEditingValue value) => _had[value] = true;

  /// [formatters], between two that give back as it came what comes back;
  /// [controller] is the one the field's history is given in the same build, or
  /// null.
  List<TextInputFormatter> around(
    List<TextInputFormatter> formatters, {
    required UndoHistoryController? controller,
  }) {
    if (!identical(controller, _controller)) {
      dispose();
      // Before the history hears it.
      _controller = controller
        ?..onUndo.addListener(_restore)
        ..onRedo.addListener(_restore);
    }
    TextEditingValue? back;
    return [
      TextInputFormatter.withFunction((was, now) {
        back = _restores || (_had[now] ?? false) ? now : null;
        return now;
      }),
      ...formatters,
      TextInputFormatter.withFunction((was, now) => back ?? now),
    ];
  }

  /// The actions of the keys around [text], which go on to its history.
  Widget heard({required Widget text}) => Builder(
    builder: (context) => Actions(
      actions: {
        UndoTextIntent: Action<UndoTextIntent>.overridable(
          context: context,
          defaultAction: _Announced(_restore),
        ),
        RedoTextIntent: Action<RedoTextIntent>.overridable(
          context: context,
          defaultAction: _Announced(_restore),
        ),
      },
      child: text,
    ),
  );

  // The history answers within the call.
  void _restore() {
    _restores = true;
    Future.microtask(() => _restores = false).ignore();
  }

  /// Lets go of the controller.
  void dispose() {
    _controller
      ?..onUndo.removeListener(_restore)
      ..onRedo.removeListener(_restore);
    _controller = null;
  }
}

/// Announces an undo or a redo and leaves it to the action it stands in for.
final class _Announced<T extends Intent>(final VoidCallback _announce)
    extends Action<T> {
  @override
  bool isEnabled(T intent) => callingAction?.isEnabled(intent) ?? false;

  @override
  Object? invoke(T intent) {
    _announce();
    return callingAction?.invoke(intent);
  }
}
