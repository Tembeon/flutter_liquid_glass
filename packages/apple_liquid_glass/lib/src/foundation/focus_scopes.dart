import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Whether every scope from [held] up to [upTo], or to the root without one,
/// still goes on from what leads to [held].
///
/// A navigator asks for the focus for each page it adds. What gives the focus
/// back to [held] asks this first: a page that asked for it by itself in the
/// same frame, which the scopes know before the focus moves, keeps it.
@internal
bool scopesLeadTo(FocusNode held, {FocusScopeNode? upTo}) {
  var node = held;
  while (!identical(node, upTo)) {
    final scope = node.enclosingScope;
    if (scope == null) break;
    if (!identical(scope.focusedChild, node)) return false;
    node = scope;
  }
  return true;
}
