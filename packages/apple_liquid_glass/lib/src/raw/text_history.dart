import 'dart:async';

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

  UndoHistoryController? _controller;
  bool _restores = false;

  /// Hears the undo of the system, iOS's shake or three fingers, while [field]
  /// has the focus: it goes to the history alone.
  void hearSystem(FocusNode field) {
    if (defaultTargetPlatform != TargetPlatform.iOS) return;
    // The history takes the system's undo as it hears of the focus, after this.
    scheduleMicrotask(() {
      if (UndoManager.client
          case State<UndoHistory<TextEditingValue>>(:final widget) &&
              final UndoManagerClient history
          when identical(widget.focusNode, field)) {
        UndoManager.client = _SystemUndo(history, _restore);
      }
    });
  }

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
        back = _restores ? now : null;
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

/// Announces an undo or a redo of the system to the field and leaves it to the
/// field's [_history].
@immutable
final class _SystemUndo(
  final UndoManagerClient _history,
  final VoidCallback _announce,
) with UndoManagerClient {
  @override
  void handlePlatformUndo(UndoDirection direction) {
    _announce();
    _history.handlePlatformUndo(direction);
  }

  @override
  void undo() => _history.undo();

  @override
  void redo() => _history.redo();

  @override
  bool get canUndo => _history.canUndo;

  @override
  bool get canRedo => _history.canRedo;

  // The history asks whether it is still the system's client, to tell what can
  // be undone and to let go as the focus leaves.
  @override
  bool operator ==(Object other) =>
      other is _SystemUndo &&
          identical(other._history, _history) &&
          other._announce == _announce ||
      identical(other, _history);

  @override
  int get hashCode => identityHashCode(_history);
}
