import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// What is typed to select a row by its name, in a menu and in a list alike.
///
/// A letter goes on to the next row whose name starts with it, one letter again
/// to the one after that, and more letters typed within a second of each other
/// narrow the match from the row the keys are at, as UIKit's type select does
/// (`allowsTypeSelect`).
@internal
final class TypeSelection({
  /// How many rows there are now.
  required final int Function() count,

  /// The name of the row at an index, or null for one that is not to be
  /// selected.
  required final String? Function(int index) nameOf,
}) {
  /// Nothing is typed yet.
  this;

  // How long after a character the next one still goes on with it.
  static const double _pause = 1;

  String _typed = '';
  double _typedAt = double.negativeInfinity;

  bool _names(int index, String start) =>
      nameOf(index)?.toLowerCase().startsWith(start) ?? false;

  /// The row that [character], typed at [time] in seconds with the keys at the
  /// row [from], goes to: null where none starts so, and -1 for [from] while
  /// the keys are at none.
  int? type(String character, double time, {required int from}) {
    _typed = (time - _typedAt > _pause ? '' : _typed) + character.toLowerCase();
    _typedAt = time;
    final again = _typed.length > 1 && _typed.split('').toSet().length == 1;
    final start = again ? _typed.substring(0, 1) : _typed;
    final first = _typed.length == 1 || again ? from + 1 : math.max(from, 0);
    final count = this.count();
    for (var step = 0; step < count; step++) {
      final index = (first + step) % count;
      if (_names(index, start)) return index;
    }
    return null;
  }

  /// Whether a space pressed at [time] goes on with the name that is typed, and
  /// so is a part of it before it is a key of its own.
  bool takesSpace(double time) {
    if (_typed.isEmpty || time - _typedAt > _pause) return false;
    final start = '$_typed ';
    for (var i = 0, count = this.count(); i < count; i++) {
      if (_names(i, start)) return true;
    }
    return false;
  }
}
