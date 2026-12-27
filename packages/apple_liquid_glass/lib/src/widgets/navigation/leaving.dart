import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// A part of a bar or a page that is still drawn as it goes away: while
/// [leaving] it takes no new touch, holds no focus and reads to no screen
/// reader. A touch that was down on it goes on to its end.
///
/// [child] keeps its state as it goes and as it is given back on its way.
@internal
class const Leaving({
  /// Whether [child] is on its way out.
  required final bool leaving,

  /// What goes, or null for nothing.
  required final Widget? child,
  super.key,
}) extends StatelessWidget {
  /// Shows [child], which only fades while [leaving].
  this;

  @override
  Widget build(BuildContext context) => ExcludeFocus(
    excluding: leaving,
    child: ExcludeSemantics(
      excluding: leaving,
      child: IgnorePointer(ignoring: leaving, child: child),
    ),
  );
}
