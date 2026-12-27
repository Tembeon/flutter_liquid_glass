import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// The corners of a row's piece of its section's card: the card's where the
/// row is its first or last, so the row's focus ring and fills follow them.
@internal
class const RowCorners({
  required final BorderRadius corners,
  required super.child,
  super.key,
}) extends InheritedWidget {
  static BorderRadius of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RowCorners>()?.corners ??
      BorderRadius.zero;

  @override
  bool updateShouldNotify(RowCorners oldWidget) => oldWidget.corners != corners;
}
