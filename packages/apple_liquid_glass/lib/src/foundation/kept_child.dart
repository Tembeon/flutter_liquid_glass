import 'package:flutter/widgets.dart';
import 'package:meta/meta.dart';

/// Builds what a widget puts around its [child] with [around], keeping the
/// child's state when other widgets come around it, for a widget that has no
/// state of its own to hold the child by.
@internal
class const KeptChild({
  required final Widget child,

  /// Builds the widgets around the child it is given.
  required final Widget Function(Widget child) around,
  super.key,
}) extends StatefulWidget {
  /// Keeps the state of [child] in whatever [around] builds.
  this;

  @override
  State<KeptChild> createState() => _KeptChildState();
}

class _KeptChildState() extends State<KeptChild> {
  final _child = GlobalKey();

  @override
  Widget build(BuildContext context) =>
      widget.around(KeyedSubtree(key: _child, child: widget.child));
}
