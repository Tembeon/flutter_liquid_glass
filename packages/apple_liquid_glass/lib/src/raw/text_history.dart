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

  // The history gives back the very values the field had. On Android it keeps
  // copies of them, which the controller of an undo button announces.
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
